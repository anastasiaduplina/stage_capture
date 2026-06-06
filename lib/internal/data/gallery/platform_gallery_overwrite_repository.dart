import 'dart:io';

import 'package:flutter/services.dart';

import '../../domain/models/gallery_asset.dart';
import '../../domain/models/overwrite_outcome.dart';

/// **Repository** — in-place gallery overwrite via native MethodChannel.
class PlatformGalleryOverwriteRepository {
  static const _channel = MethodChannel('stego_capture');

  /// Requests native in-place overwrite for an existing gallery asset id.
  Future<OverwriteOutcome> overwriteImage({
    required String assetId,
    required Uint8List bytes,
  }) async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return OverwriteOutcome.fallback;
    }
    try {
      final outcome = await _channel.invokeMethod<String>(
        'overwriteImage',
        {'assetId': assetId, 'bytes': bytes},
      );
      return _parseOutcome(outcome);
    } on PlatformException {
      return OverwriteOutcome.fallback;
    }
  }

  /// Returns whether platform currently has broad storage management access.
  Future<bool> canManageStorage() async {
    if (Platform.isIOS) return true;
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('canManageStorage') ?? false;
    } on PlatformException {
      return false;
    }
  }

  /// Reads gallery metadata for an asset id from the native side.
  Future<GalleryAsset?> getAssetInfo(String assetId) async {
    if (!Platform.isAndroid && !Platform.isIOS) return null;
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'getAssetInfo',
        {'assetId': assetId},
      );
      if (raw == null) return null;
      return GalleryAsset(
        id: assetId,
        displayName: raw['displayName'] as String?,
        relativePath: raw['relativePath'] as String?,
        mimeType: raw['mimeType'] as String?,
      );
    } on PlatformException {
      return null;
    }
  }

  /// Maps native string result into strongly typed [OverwriteOutcome].
  OverwriteOutcome _parseOutcome(String? raw) => switch (raw) {
        'success' => OverwriteOutcome.success,
        'needs_manage_storage' => OverwriteOutcome.needsManageStorage,
        _ => OverwriteOutcome.fallback,
      };
}
