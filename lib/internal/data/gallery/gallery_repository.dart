import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../../public/domain/models/output_target.dart';
import '../../domain/models/gallery_asset.dart';
import '../../domain/models/overwrite_outcome.dart';
import '../permissions/platform_permissions_repository.dart';
import 'platform_gallery_overwrite_repository.dart';

typedef DiagnosticCallback = void Function(String message);

/// **Repository** — gallery read/write: new file, replace, in-place overwrite.
class GalleryRepository {
  final PlatformPermissionsRepository _permissions;
  final PlatformGalleryOverwriteRepository _platformOverwrite;
  final DiagnosticCallback? _onDiagnostic;

  GalleryRepository({
    required PlatformPermissionsRepository permissions,
    PlatformGalleryOverwriteRepository? platformOverwrite,
    DiagnosticCallback? onDiagnostic,
  })  : _permissions = permissions,
        _platformOverwrite =
            platformOverwrite ?? PlatformGalleryOverwriteRepository(),
        _onDiagnostic = onDiagnostic;

  /// Writes image bytes according to selected [StegoOutputTarget].
  Future<void> write({
    required Uint8List image,
    required StegoOutputTarget target,
    GalleryAsset? replaceAsset,
  }) async {
    switch (target) {
      case StegoOutputTarget.callback:
        return;
      case StegoOutputTarget.galleryAddNew:
        await _saveNewFile(image);
        return;
      case StegoOutputTarget.galleryDeleteOldAddNew:
        await _saveAndOptionallyDelete(
          image: image,
          replaceAsset: replaceAsset,
          deleteOriginal: replaceAsset != null,
        );
        return;
      case StegoOutputTarget.galleryOverwriteInPlace:
        await _overwriteInPlace(image: image, replaceAsset: replaceAsset);
        return;
    }
  }

  /// Saves image as a new file in gallery.
  Future<void> _saveNewFile(Uint8List image) async {
    await _permissions.ensureGalleryWriteAccess();
    try {
      await Gal.putImageBytes(image, name: _fileName(image));
    } catch (e) {
      _permissions.invalidateGalleryWriteAccess();
      rethrow;
    }
  }

  /// Saves image and optionally deletes the original asset.
  Future<void> _saveAndOptionallyDelete({
    required Uint8List image,
    required GalleryAsset? replaceAsset,
    required bool deleteOriginal,
  }) async {
    await _saveNewFile(image);
    if (deleteOriginal && replaceAsset != null) {
      await PhotoManager.editor.deleteWithIds([replaceAsset.id]);
    }
  }

  /// Fallback path for "overwrite in place": delete old, then save replacement.
  Future<void> _saveAndDeleteOriginal({
    required Uint8List image,
    required GalleryAsset replaceAsset,
  }) async {
    final info = await _platformOverwrite.getAssetInfo(replaceAsset.id);
    final displayName = info?.displayName ??
        replaceAsset.displayName ??
        _fileName(image);
    final relativePath = info?.relativePath ?? replaceAsset.relativePath;

    try {
      await PhotoManager.editor.deleteWithIds([replaceAsset.id]);
      _onDiagnostic?.call('overwriteInPlace fallback: original asset deleted.');
    } catch (e) {
      _onDiagnostic
          ?.call('overwriteInPlace fallback: could not delete original — $e');
    }

    try {
      await PhotoManager.editor.saveImage(
        image,
        filename: displayName,
        relativePath: relativePath,
      );
      _onDiagnostic?.call(
        'overwriteInPlace fallback: saved as "$displayName" '
        'in "${relativePath ?? "default"}".',
      );
    } catch (e) {
      _onDiagnostic?.call(
        'overwriteInPlace fallback: saveImage failed ($e) — using Gal.',
      );
      await _saveNewFile(image);
    }
  }

  /// Tries native in-place overwrite and falls back when unavailable.
  Future<void> _overwriteInPlace({
    required Uint8List image,
    required GalleryAsset? replaceAsset,
  }) async {
    if (replaceAsset == null) {
      _onDiagnostic?.call(
        'overwriteInPlace: no gallery asset — falling back to new gallery save.',
      );
      await _saveNewFile(image);
      return;
    }

    _onDiagnostic?.call(
      'overwriteInPlace: attempting native overwrite for asset ${replaceAsset.id}.',
    );

    final outcome = await _platformOverwrite.overwriteImage(
      assetId: replaceAsset.id,
      bytes: image,
    );

    switch (outcome) {
      case OverwriteOutcome.success:
        _onDiagnostic
            ?.call('overwriteInPlace: success — same gallery asset kept.');
        return;
      case OverwriteOutcome.needsManageStorage:
        await _permissions.requestManageStorageOnce();
        _onDiagnostic?.call(
          'overwriteInPlace: MANAGE_EXTERNAL_STORAGE not yet granted — '
          'using save+delete fallback this time.',
        );
        await _saveAndDeleteOriginal(
          image: image,
          replaceAsset: replaceAsset,
        );
        return;
      case OverwriteOutcome.fallback:
        _onDiagnostic?.call(
          'overwriteInPlace: native overwrite unavailable — using save+delete fallback.',
        );
        await _saveAndDeleteOriginal(
          image: image,
          replaceAsset: replaceAsset,
        );
        return;
    }
  }

  /// Generates default filename based on payload signature (JPEG/PNG).
  String _fileName(Uint8List image) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final looksJpeg = image.length >= 2 && image[0] == 0xff && image[1] == 0xd8;
    return looksJpeg ? 'screenshot_$ts.jpg' : 'screenshot_$ts.png';
  }
}
