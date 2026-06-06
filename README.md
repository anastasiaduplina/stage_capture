# stego_capture

Author: Anastasia Duplina (`anastasiaduplina@yandex.ru`)

Flutter plugin for **system screenshot detection**, **programmatic widget capture**,
and **gallery write** (including in-place overwrite) on Android and iOS.

Your app supplies a `ScreenshotCallback`. When it returns image bytes,
`stego_capture` writes them according to the selected output target.

## Features

- Listen for OS screenshot events and load bytes from the gallery
- Capture a wrapped widget programmatically
- Process bytes in a user callback before saving
- Save to gallery: new file, replace asset, or native in-place overwrite

## Installation

Add to `pubspec.yaml`:

```yaml
dependencies:
  stego_capture: ^0.0.1
```

Or from GitHub before pub.dev publish:

```yaml
dependencies:
  stego_capture:
    git:
      url: https://github.com/anastasiaduplina/stage_capture.git
      ref: main
```

## Usage

```dart
import 'package:stego_capture/stego_capture.dart';

final controller = StegoCaptureController(
  screenshot: (context, screenshotBytes) async {
    return screenshotBytes; // transform bytes if needed
  },
  mode: StegoCaptureMode.systemListener,
  outputTarget: StegoOutputTarget.galleryOverwriteInPlace,
  onImageSaved: (bytes) => debugPrint('saved ${bytes.length} B'),
);

return StegoCaptureWidget(
  controller: controller,
  child: YourScreen(),
);
```

Programmatic capture:

```dart
await controller.captureProgrammaticScreenshot();
```

## Public API

| Symbol | Description |
|---|---|
| `StegoCaptureController` | Orchestrates capture, processing, and gallery write |
| `StegoCaptureWidget` | Wraps UI and wires OS screenshot listener |
| `StegoCaptureMode` | `systemListener`, `programmatic`, or `both` |
| `StegoOutputTarget` | Where to write processed bytes |
| `ScreenshotContext` | Metadata for a detected or programmatic screenshot |
| `ScreenshotCallback` | User callback that transforms screenshot bytes |

## Project layout

```
lib/
├── stego_capture.dart          # public exports
├── public/                     # app-facing API
└── internal/                   # implementation details
```

## Permissions

- **Android**: gallery read/write (`photo_manager`, `gal`); optional `MANAGE_EXTERNAL_STORAGE` for silent in-place overwrite on API 30+
- **iOS**: photo library usage/add descriptions in `Info.plist`

See `example/` for platform setup.

## Example

Run the bundled demo:

```bash
cd example
flutter run
```

## Limitations

- The OS writes the plain screenshot first; processing runs after the event
- Replacing system screenshots on Android 10+ may show a system confirmation dialog

## License

MIT. See [LICENSE](LICENSE).
