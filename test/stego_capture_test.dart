import 'package:flutter_test/flutter_test.dart';
import 'package:stego_capture/stego_capture.dart';

void main() {
  test('public API is exported', () {
    expect(StegoCaptureMode.values, isNotEmpty);
    expect(StegoOutputTarget.values, isNotEmpty);
    expect(const ScreenshotContext().isProgrammatic, isFalse);
  });
}
