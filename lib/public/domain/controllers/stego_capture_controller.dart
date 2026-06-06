import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:screenshot/screenshot.dart';

import '../../../internal/data/gallery/gallery_repository.dart';
import '../../../internal/data/permissions/platform_permissions_repository.dart';
import '../../../internal/data/screenshot/programmatic_screenshot_repository.dart';
import '../../../internal/data/screenshot/system_screenshot_repository.dart';
import '../../../internal/domain/managers/system_screenshot_pipeline_manager.dart';
import '../../../internal/domain/models/gallery_asset.dart';
import '../models/capture_mode.dart';
import '../models/output_target.dart';
import '../models/screenshot_context.dart';

/// **Controller** — orchestrates screenshot capture, user processing, and gallery write.
class StegoCaptureController {
  /// How system and programmatic screenshot flows are enabled.
  StegoCaptureMode mode;

  /// Where processed bytes are written after [ScreenshotCallback] completes.
  StegoOutputTarget outputTarget;

  /// Called when processing finishes and bytes are ready (all output targets).
  ValueChanged<Uint8List>? onImageSaved;

  /// Called when capture, load, processing, or gallery write fails.
  void Function(Object error, StackTrace stackTrace)? onFailure;

  /// Optional log hook for pipeline diagnostics.
  ValueChanged<String>? onDiagnostic;

  /// Controller passed to [StegoCaptureWidget] for programmatic capture.
  final ScreenshotController screenshotController;

  final ScreenshotCallback _screenshot;
  final GalleryRepository _galleryWriter;
  final ProgrammaticScreenshotRepository _programmaticScreenshot;
  final SystemScreenshotPipelineManager _systemScreenshotPipelineManager;

  bool _busy = false;

  factory StegoCaptureController({
    required ScreenshotCallback screenshot,
    StegoCaptureMode mode = StegoCaptureMode.systemListener,
    StegoOutputTarget outputTarget = StegoOutputTarget.galleryOverwriteInPlace,
    ValueChanged<Uint8List>? onImageSaved,
    void Function(Object error, StackTrace stackTrace)? onFailure,
    ValueChanged<String>? onDiagnostic,
  }) {
    final screenshotController = ScreenshotController();
    final screenshotLoader = SystemScreenshotRepository();
    final programmaticScreenshot =
        ProgrammaticScreenshotRepository(screenshotController);
    final galleryWriter = GalleryRepository(
      permissions: PlatformPermissionsRepository(),
      onDiagnostic: onDiagnostic,
    );
    StegoCaptureController? self;
    final pipelineManager = SystemScreenshotPipelineManager(
      screenshotLoader: screenshotLoader,
      processAndSave: ({
        required screenshotBytes,
        replaceAsset,
        context,
      }) =>
          self!._processAndSave(
        screenshotBytes: screenshotBytes,
        replaceAsset: replaceAsset,
        context: context,
      ),
      onDiagnostic: onDiagnostic,
      report: (error, stackTrace) => self!._report(error, stackTrace),
    );
    self = StegoCaptureController._(
      screenshot: screenshot,
      mode: mode,
      outputTarget: outputTarget,
      onImageSaved: onImageSaved,
      onFailure: onFailure,
      onDiagnostic: onDiagnostic,
      screenshotController: screenshotController,
      programmaticScreenshot: programmaticScreenshot,
      galleryWriter: galleryWriter,
      systemScreenshotPipelineManager: pipelineManager,
    );
    return self;
  }

  StegoCaptureController._({
    required ScreenshotCallback screenshot,
    required this.mode,
    required this.outputTarget,
    this.onImageSaved,
    this.onFailure,
    this.onDiagnostic,
    required this.screenshotController,
    required ProgrammaticScreenshotRepository programmaticScreenshot,
    required GalleryRepository galleryWriter,
    required SystemScreenshotPipelineManager systemScreenshotPipelineManager,
  })  : _screenshot = screenshot,
        _programmaticScreenshot = programmaticScreenshot,
        _galleryWriter = galleryWriter,
        _systemScreenshotPipelineManager = systemScreenshotPipelineManager;

  /// Forwards a debounced OS screenshot event through the processing pipeline.
  Future<void> handleSystemScreenshot(ScreenshotContext event) =>
      _systemScreenshotPipelineManager.handle(event);

  /// Captures the wrapped widget as PNG, runs [screenshot], then saves.
  Future<Uint8List?> captureProgrammaticScreenshot() async {
    try {
      onDiagnostic?.call('Programmatic capture starting…');
      final shot = await _programmaticScreenshot.capture();
      if (shot == null) {
        throw StateError('Programmatic capture returned null');
      }
      return await _processAndSave(
        screenshotBytes: shot,
        context: ScreenshotContext(
          observedAt: DateTime.now(),
          isProgrammatic: true,
        ),
      );
    } catch (e, st) {
      _report(e, st);
      return null;
    }
  }

  /// Processes screenshot bytes with user callback and writes output based on target.
  Future<Uint8List?> _processAndSave({
    required Uint8List screenshotBytes,
    GalleryAsset? replaceAsset,
    ScreenshotContext? context,
  }) async {
    if (_busy) {
      onDiagnostic?.call(
        'Skipped: previous run still in progress (wait and retry).',
      );
      return null;
    }
    _busy = true;
    try {
      onDiagnostic?.call(
        'Processing started (${screenshotBytes.length} B screenshot).',
      );
      final ctx = context ?? const ScreenshotContext();
      final processed = await _screenshot(ctx, screenshotBytes);
      if (processed == null) {
        onDiagnostic?.call('Processing returned null — gallery write skipped.');
        return null;
      }

      if (outputTarget == StegoOutputTarget.callback) {
        onImageSaved?.call(processed);
      } else {
        await _galleryWriter.write(
          image: processed,
          target: outputTarget,
          replaceAsset: replaceAsset,
        );
        onImageSaved?.call(processed);
      }

      onDiagnostic?.call('Processing finished (${processed.length} B output).');
      return processed;
    } finally {
      _busy = false;
    }
  }

  /// Reports pipeline errors to [onFailure] or Flutter error handler.
  void _report(Object e, [StackTrace? st]) {
    final trace = st ?? StackTrace.current;
    if (onFailure != null) {
      onFailure!(e, trace);
    } else {
      FlutterError.reportError(
        FlutterErrorDetails(exception: e, stack: trace),
      );
    }
  }
}
