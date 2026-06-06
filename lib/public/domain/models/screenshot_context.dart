import 'dart:typed_data';

/// **Model** — metadata for a detected or programmatically captured screenshot.
class ScreenshotContext {
  /// When the screenshot was observed (OS event time or capture time).
  final DateTime? observedAt;

  /// File or content URI path reported by the OS detector, when available.
  final String? path;

  /// Whether the screenshot was captured programmatically from a widget.
  final bool isProgrammatic;

  /// How the OS reported the screenshot (system listener only).
  final String? method;

  const ScreenshotContext({
    this.observedAt,
    this.path,
    this.isProgrammatic = false,
    this.method,
  });
}

/// User callback that transforms screenshot bytes before gallery write.
///
/// Return processed bytes to continue the pipeline, or `null` to skip saving.
typedef ScreenshotCallback = Future<Uint8List?> Function(
  /// Metadata for the current screenshot event.
  ScreenshotContext context,

  /// Raw screenshot bytes from the OS or programmatic capture.
  Uint8List screenshotBytes,
);
