import 'package:flutter/foundation.dart';

import '../../../public/domain/models/screenshot_context.dart';
import '../../data/screenshot/system_screenshot_repository.dart';
import '../../domain/models/gallery_asset.dart';

typedef ProcessScreenshotPipeline = Future<Uint8List?> Function({
  required Uint8List screenshotBytes,
  GalleryAsset? replaceAsset,
  ScreenshotContext? context,
});

/// **Manager** — loads a system screenshot and forwards it to the controller pipeline.
class SystemScreenshotPipelineManager {
  final SystemScreenshotRepository _screenshotLoader;
  final ProcessScreenshotPipeline _processAndSave;
  final ValueChanged<String>? _onDiagnostic;
  final void Function(Object error, StackTrace stackTrace) _report;

  SystemScreenshotPipelineManager({
    required SystemScreenshotRepository screenshotLoader,
    required ProcessScreenshotPipeline processAndSave,
    required ValueChanged<String>? onDiagnostic,
    required void Function(Object error, StackTrace stackTrace) report,
  })  : _screenshotLoader = screenshotLoader,
        _processAndSave = processAndSave,
        _onDiagnostic = onDiagnostic,
        _report = report;

  /// Loads bytes for a system event and delegates to controller processing pipeline.
  Future<void> handle(ScreenshotContext event) async {
    _onDiagnostic?.call(
      'System screenshot (debounced): method=${event.method ?? "(null)"} '
      'path=${event.path ?? "(null)"}',
    );
    try {
      final loaded = await _screenshotLoader.load(
        path: event.path,
        observedAt: event.observedAt,
      );
      _onDiagnostic?.call(
        'Screenshot loaded: ${loaded.bytes.length} B'
        '${loaded.asset != null ? " (gallery asset)" : " (file path)"}.',
      );
      await _processAndSave(
        screenshotBytes: loaded.bytes,
        replaceAsset: loaded.asset,
        context: event,
      );
    } catch (e, st) {
      _report(e, st);
    }
  }
}
