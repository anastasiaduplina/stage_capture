import 'dart:typed_data';

import 'package:screenshot/screenshot.dart';

/// **Repository** — programmatic widget capture via screenshot package.
class ProgrammaticScreenshotRepository {
  final ScreenshotController _controller;

  ProgrammaticScreenshotRepository(this._controller);

  /// Captures widget tree as image bytes with optional delay.
  Future<Uint8List?> capture({
    Duration delay = const Duration(milliseconds: 40),
  }) =>
      _controller.capture(delay: delay);
}
