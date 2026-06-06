import 'dart:io';

import 'package:gal/gal.dart';
import 'package:permission_handler/permission_handler.dart';

/// **Repository** — gallery write and storage permissions.
class PlatformPermissionsRepository {
  bool _galWriteAccessReady = false;
  bool _manageStorageRequested = false;

  /// Requests and caches gallery write permission.
  Future<void> ensureGalleryWriteAccess() async {
    if (_galWriteAccessReady) return;
    final allowed = await Gal.requestAccess(toAlbum: true);
    if (!allowed) {
      throw StateError('Gallery write permission denied');
    }
    _galWriteAccessReady = true;
  }

  /// Drops cached gallery write permission state after failed write.
  void invalidateGalleryWriteAccess() {
    _galWriteAccessReady = false;
  }

  /// Requests Android MANAGE_EXTERNAL_STORAGE once per controller lifecycle.
  Future<void> requestManageStorageOnce() async {
    if (_manageStorageRequested || !Platform.isAndroid) return;
    _manageStorageRequested = true;
    try {
      await Permission.manageExternalStorage.request();
    } catch (_) {}
  }
}
