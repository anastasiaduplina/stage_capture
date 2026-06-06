import 'dart:typed_data';

import 'gallery_asset.dart';

/// **Model** — screenshot bytes loaded from gallery or filesystem.
typedef LoadedScreenshot = ({Uint8List bytes, GalleryAsset? asset});
