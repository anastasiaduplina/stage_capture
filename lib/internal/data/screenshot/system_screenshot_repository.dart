import 'dart:io';

import 'package:flutter_screenshot_detect/flutter_screenshot_detect.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../../public/domain/models/screenshot_context.dart';
import '../../domain/models/gallery_asset.dart';
import '../../domain/models/loaded_screenshot.dart';

/// **Repository** — OS screenshot detection and gallery loading.
class SystemScreenshotRepository {
  final FlutterScreenshotDetect _detector = FlutterScreenshotDetect();

  /// Stream of OS screenshot events mapped into [ScreenshotContext].
  Stream<ScreenshotContext> get onScreenshot =>
      _detector.onScreenshot.map(
        (e) => ScreenshotContext(
          method: e.method,
          observedAt: e.timestamp,
          path: e.path,
        ),
      );

  void dispose() => _detector.dispose();

  /// Ensures the app can read images from the gallery.
  Future<void> ensureReadAccess() async {
    var state =
        await PhotoManager.getPermissionState(requestOption: _kPhotoPermOpt);
    if (state.hasAccess) {
      return;
    }

    if (Platform.isAndroid) {
      var ok = await Permission.photos.isGranted;
      if (!ok) {
        ok = (await Permission.photos.request()).isGranted;
      }
      if (!ok) {
        ok = (await Permission.storage.request()).isGranted;
      }
      if (!ok) {
        throw StateError(
          'Photos/storage permission denied — allow access in system settings.',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    state = await PhotoManager.requestPermissionExtend(
      requestOption: _kPhotoPermOpt,
    );
    if (!state.hasAccess) {
      throw StateError(
        'Photo library permission denied — cannot load images '
        '(authorized or limited access required).',
      );
    }
  }

  /// Loads screenshot bytes from the provided event path or by gallery fallback lookup.
  Future<LoadedScreenshot> load({
    String? path,
    DateTime? observedAt,
    Duration fallbackDelay = const Duration(milliseconds: 450),
  }) async {
    if (path != null && path.isNotEmpty) {
      final contentId = path.startsWith('content://')
          ? _mediaStoreIdFromContentUri(path)
          : _mediaStoreIdFromObserverPath(path);
      if (contentId != null) {
        await ensureReadAccess();
        for (var i = 0; i < 8; i++) {
          final entity = await AssetEntity.fromId(contentId);
          if (entity != null) {
            final file = await entity.originFile;
            if (file != null && await _matchesObservedTime(file, observedAt)) {
              final bytes = await file.readAsBytes();
              return (bytes: bytes, asset: _assetFromEntity(entity));
            }
          }
          await Future<void>.delayed(const Duration(milliseconds: 220));
        }
        throw StateError(
          'Screenshot asset $contentId is not ready/matching observed timestamp yet.',
        );
      } else if (!path.startsWith('content://')) {
        final f = File(path);
        if (await f.exists() && await _matchesObservedTime(f, observedAt)) {
          final bytes = await f.readAsBytes();
          return (bytes: bytes, asset: null);
        }
      }
    }

    await Future<void>.delayed(fallbackDelay);
    await ensureReadAccess();

    final filter = FilterOptionGroup(
      orders: const [
        OrderOption(type: OrderOptionType.createDate, asc: false),
      ],
    );

    final assets = await PhotoManager.getAssetListPaged(
      page: 0,
      pageCount: 30,
      filterOption: filter,
      type: RequestType.image,
    );
    if (assets.isEmpty) {
      throw StateError('No images in the photo library.');
    }

    for (final entity in assets) {
      final file = await entity.originFile;
      if (file == null) {
        continue;
      }
      if (await _matchesObservedTime(file, observedAt)) {
        final bytes = await file.readAsBytes();
        return (bytes: bytes, asset: _assetFromEntity(entity));
      }
    }

    final fallbackEntity = assets.first;
    final fallbackFile = await fallbackEntity.originFile;
    if (fallbackFile == null) {
      throw StateError(
        'Could not open gallery file for asset ${fallbackEntity.id}.',
      );
    }
    final fallbackBytes = await fallbackFile.readAsBytes();
    return (
      bytes: fallbackBytes,
      asset: _assetFromEntity(fallbackEntity),
    );
  }

  /// Converts a [AssetEntity] into internal [GalleryAsset] metadata.
  GalleryAsset _assetFromEntity(AssetEntity entity) => GalleryAsset(
        id: entity.id,
        displayName: entity.title,
        relativePath: entity.relativePath,
      );
}

const _kPhotoPermOpt = PermissionRequestOption(
  androidPermission: AndroidPermission(
    type: RequestType.image,
    mediaLocation: false,
  ),
);

/// Extracts MediaStore id from `content://` URI path tail.
String? _mediaStoreIdFromContentUri(String uriString) {
  final uri = Uri.tryParse(uriString);
  if (uri == null || uri.scheme != 'content') {
    return null;
  }
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.isEmpty) {
    return null;
  }
  final last = segments.last;
  return RegExp(r'^\d+$').hasMatch(last) ? last : null;
}

/// Extracts MediaStore id from detector path (e.g. `/internal/images/media/123`).
String? _mediaStoreIdFromObserverPath(String path) {
  final match = RegExp(r'/internal/images/media/(\d+)$').firstMatch(path);
  return match?.group(1);
}

/// Checks that file modification time is close to observed screenshot time.
Future<bool> _matchesObservedTime(File file, DateTime? observedAt) async {
  if (observedAt == null) {
    return true;
  }
  final modifiedAt = await file.lastModified();
  final tooOld = modifiedAt.isBefore(
    observedAt.subtract(const Duration(seconds: 25)),
  );
  final tooFuture = modifiedAt.isAfter(
    observedAt.add(const Duration(seconds: 10)),
  );
  return !tooOld && !tooFuture;
}
