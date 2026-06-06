/// Screenshot detection, programmatic widget capture, and gallery overwrite.
///
/// Main entry points: [StegoCaptureController] and [StegoCaptureWidget].
library;

export 'public/domain/controllers/stego_capture_controller.dart';
export 'public/domain/models/capture_mode.dart' show StegoCaptureMode;
export 'public/domain/models/output_target.dart' show StegoOutputTarget;
export 'public/domain/models/screenshot_context.dart'
    show ScreenshotContext, ScreenshotCallback;
export 'public/presentation/widgets/stego_capture_widget.dart';
