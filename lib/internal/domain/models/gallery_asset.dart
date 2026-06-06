/// **Model** — platform gallery asset (identity + optional metadata).
class GalleryAsset {
  final String id;
  final String? displayName;
  final String? relativePath;
  final String? mimeType;

  const GalleryAsset({
    required this.id,
    this.displayName,
    this.relativePath,
    this.mimeType,
  });
}
