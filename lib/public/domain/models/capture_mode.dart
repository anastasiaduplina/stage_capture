/// **Model** — whether to react to OS screenshots, capture a widget, or both.
enum StegoCaptureMode {
  /// Listen for OS screenshot events only.
  systemListener,

  /// Capture the wrapped widget programmatically only.
  programmatic,

  /// Support both OS listener and programmatic capture.
  both,
}
