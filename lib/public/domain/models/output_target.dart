/// **Model** — where to write the image after [ScreenshotCallback] completes.
enum StegoOutputTarget {
  /// Do not write to gallery; invoke [StegoCaptureController.onImageSaved] only.
  callback,

  /// Save processed bytes as a new gallery file.
  galleryAddNew,

  /// Save a new file and delete the original gallery asset when known.
  galleryDeleteOldAddNew,

  /// Replace bytes of the original gallery asset in place when possible.
  galleryOverwriteInPlace,
}
