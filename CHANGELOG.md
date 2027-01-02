## 0.3.0

- **Breaking:** Remove `NativeHdrImageView.network` and the Android `INTERNET`
  permission. Use `NativeHdrImageView.file` or `NativeHdrImageView.bytes`.
- Load images asynchronously on iOS and macOS.

## 0.2.0

- Replace `onLoad` with Flutter-compatible `frameBuilder` and `loadingBuilder`
  callbacks on all constructors.

## 0.1.0

- Size path, bytes, and network views from the normal native decode when explicit
  dimensions are omitted, including in unbounded pan/zoom layouts.

## 0.0.1

- Initial release.
