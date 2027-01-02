# native_hdr_image_view

[![pub package](https://img.shields.io/pub/v/native_hdr_image_view.svg)](https://pub.dev/packages/native_hdr_image_view)

Native HDR image views for Flutter.

| Platform | Min OS version | Min OS version (HDR support) | Native view   |
| -------- | -------------- | ---------------------------- | ------------- |
| Android  | 7.0 (API 24)   | 14 (API 34)                  | `ImageView`   |
| iOS      | 16.0           | 17.0                         | `UIImageView` |
| macOS    | 12.0           | 14.0                         | `NSImageView` |

**Call `NativeHdrImageView.hasHdrSupport()` to check if the device supports HDR rendering**.

## Usage

```dart
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:native_hdr_image_view/native_hdr_image_view.dart';

NativeHdrImageView.file(
	File('/absolute/path/to/image.heic'),
	width: 200,
	height: 150,
	fit: BoxFit.contain,
)

NativeHdrImageView.bytes(
	encodedImageBytes, // Uint8List containing the original encoded image.
	width: 200,
	height: 150,
	fit: BoxFit.cover,
)
```

All constructors accept Flutter's `ImageErrorWidgetBuilder` as `errorBuilder`:

```dart
NativeHdrImageView.file(
	File('/absolute/path/to/image.heic'),
	errorBuilder: (context, error, stackTrace) => const Text('Cannot load image'),
)
```

- `imagePath`: Local file path used by `NativeHdrImageView.file`. The file must
  be readable by the application.
- `imageBytes`: Original encoded image data (`Uint8List`) used by
  `NativeHdrImageView.bytes`.
- `width` and `height`: Optional widget dimensions.
- `fit`: How the image is fitted within the widget; defaults to `BoxFit.contain`.
- `errorBuilder`: Replaces the widget when loading fails, instead of reporting
  the failure to `FlutterError.onError`. Changing the source clears the error;
  failures from replaced sources or disposed widgets are ignored.
- `frameBuilder`: Uses Flutter's `ImageFrameBuilder` callback signature. The
  first frame is reported as frame `0` after the native image loads, and
  `wasSynchronouslyLoaded` is always `false`.
- `loadingBuilder`: Uses Flutter's `ImageLoadingBuilder` callback signature.
  While loading, it receives a null progress event; native loading progress is
  not available.

The native view stays mounted beneath `frameBuilder` and `loadingBuilder`
output, so placeholders do not interrupt native decoding. The builder's `child`
is an overlay slot; it is not the native view itself.

### File Access

Only local files and in-memory bytes are supported. To show a remote image,
download it in your app, then pass the file or bytes.

Files must be readable by the application. For files chosen with a native macOS
picker, enable `com.apple.security.files.user-selected.read-only` in both
entitlement files. A path or file constructor does not grant sandbox access.
Flutter asset keys are not filesystem paths: load assets as encoded bytes, or
copy them to a local file first.
