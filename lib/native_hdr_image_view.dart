import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'native_hdr_image_view_platform_interface.dart';

class NativeHdrImageView extends StatefulWidget {
  const NativeHdrImageView({
    super.key,
    this.imagePath,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.errorBuilder,
    this.frameBuilder,
    this.loadingBuilder,
  }) : imageBytes = null,
       imageUrl = null,
       assert(width == null || width >= 0),
       assert(height == null || height >= 0);

  NativeHdrImageView.file(
    File file, {
    Key? key,
    double? width,
    double? height,
    BoxFit fit = BoxFit.contain,
    ImageErrorWidgetBuilder? errorBuilder,
    ImageFrameBuilder? frameBuilder,
    ImageLoadingBuilder? loadingBuilder,
  }) : this(
         key: key,
         imagePath: file.path,
         width: width,
         height: height,
         fit: fit,
         errorBuilder: errorBuilder,
         frameBuilder: frameBuilder,
         loadingBuilder: loadingBuilder,
       );

  const NativeHdrImageView.bytes(
    Uint8List bytes, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.errorBuilder,
    this.frameBuilder,
    this.loadingBuilder,
  }) : imageBytes = bytes,
       imagePath = null,
       imageUrl = null,
       assert(width == null || width >= 0),
       assert(height == null || height >= 0);

  const NativeHdrImageView.network(
    String url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.errorBuilder,
    this.frameBuilder,
    this.loadingBuilder,
  }) : imageUrl = url,
       imagePath = null,
       imageBytes = null,
       assert(width == null || width >= 0),
       assert(height == null || height >= 0);

  final String? imagePath;
  final Uint8List? imageBytes;
  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final ImageErrorWidgetBuilder? errorBuilder;
  final ImageFrameBuilder? frameBuilder;
  final ImageLoadingBuilder? loadingBuilder;

  /// Whether the current OS provides native HDR image rendering support.
  ///
  /// This does not guarantee that the current display or image supports HDR.
  static Future<bool> hasHdrSupport() {
    if (kIsWeb ||
        !<TargetPlatform>{
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        }.contains(defaultTargetPlatform)) {
      return Future<bool>.value(false);
    }
    return NativeHdrImageViewPlatform.instance.hasHdrSupport();
  }

  @override
  State<NativeHdrImageView> createState() => _NativeHdrImageViewState();
}

class _NativeHdrImageViewState extends State<NativeHdrImageView> {
  MethodChannel? _channel;
  Object? _error;
  StackTrace? _errorStack;
  Size? _imageSize;
  int _request = 0;

  Map<String, Object?> get _parameters => <String, Object?>{
    'imagePath': widget.imagePath,
    if (widget.imageBytes != null) 'imageBytes': widget.imageBytes,
    if (widget.imageUrl != null) 'imageUrl': widget.imageUrl,
    'fit': widget.fit.name,
  };

  @override
  void didUpdateWidget(covariant NativeHdrImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath ||
        oldWidget.imageBytes != widget.imageBytes ||
        oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.fit != widget.fit) {
      if (oldWidget.imagePath != widget.imagePath ||
          oldWidget.imageBytes != widget.imageBytes ||
          oldWidget.imageUrl != widget.imageUrl) {
        _imageSize = null;
      }
      _error = null;
      _errorStack = null;
      _updateView();
    }
  }

  Future<void> _updateView() async {
    final channel = _channel;
    if (channel == null) return;
    final request = ++_request;
    try {
      final dimensions = await channel.invokeMapMethod<String, dynamic>(
        'update',
        _parameters,
      );
      if (!mounted || request != _request || dimensions == null) return;
      final width = dimensions['width'];
      final height = dimensions['height'];
      if (width is! num ||
          height is! num ||
          !width.isFinite ||
          !height.isFinite ||
          width <= 0 ||
          height <= 0) {
        throw PlatformException(
          code: 'invalid_image_size',
          message: 'Native decoder returned invalid image dimensions.',
        );
      }
      setState(() {
        _imageSize = Size(width.toDouble(), height.toDouble());
      });
    } on PlatformException catch (error, stack) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = error;
        _errorStack = stack;
      });
      if (widget.errorBuilder == null) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'native_hdr_image_view',
          ),
        );
      }
    }
  }

  void _onPlatformViewCreated(int id) {
    _channel = MethodChannel('native_hdr_image_view/$id');
    _updateView();
  }

  @override
  Widget build(BuildContext context) {
    final Widget view;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        view = AndroidView(
          viewType: 'native_hdr_image_view',
          creationParams: _parameters,
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: _onPlatformViewCreated,
        );
        break;
      case TargetPlatform.iOS:
        view = UiKitView(
          viewType: 'native_hdr_image_view',
          creationParams: _parameters,
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: _onPlatformViewCreated,
        );
        break;
      case TargetPlatform.macOS:
        view = AppKitView(
          viewType: 'native_hdr_image_view',
          creationParams: _parameters,
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: _onPlatformViewCreated,
        );
        break;
      default:
        throw UnsupportedError(
          'NativeHdrImageView is only supported on Android, iOS, and macOS.',
        );
    }
    final errorBuilder = widget.errorBuilder;
    final showError = _error != null && errorBuilder != null;
    final frameBuilder = widget.frameBuilder;
    final loadingBuilder = widget.loadingBuilder;
    final hasSource =
        widget.imagePath != null ||
        widget.imageBytes != null ||
        widget.imageUrl != null;
    final isLoading = hasSource && _imageSize == null && _error == null;
    return LayoutBuilder(
      builder: (context, parentConstraints) {
        final constraints = parentConstraints.tighten(
          width: widget.width,
          height: widget.height,
        );
        // A non-empty bootstrap view lets the native decoder start even when
        // the parent supplies unbounded constraints.
        final size = _imageSize == null
            ? constraints.constrain(
                Size(
                  parentConstraints.hasBoundedWidth
                      ? parentConstraints.maxWidth
                      : 1,
                  parentConstraints.hasBoundedHeight
                      ? parentConstraints.maxHeight
                      : 1,
                ),
              )
            : constraints.constrainSizeAndAttemptToPreserveAspectRatio(
                _imageSize!,
              );
        // Keep the platform view mounted while builders render their overlays.
        Widget image = const SizedBox.expand();
        if (_error == null && frameBuilder != null) {
          image = frameBuilder(
            context,
            image,
            _imageSize == null ? null : 0,
            false,
          );
        }
        if (isLoading && loadingBuilder != null) {
          image = loadingBuilder(context, image, null);
        }
        final child = Stack(fit: StackFit.expand, children: [view, image]);
        return SizedBox(
          width: size.width,
          height: size.height,
          child: IndexedStack(
            index: showError ? 1 : 0,
            sizing: StackFit.passthrough,
            children: [
              child,
              if (showError) errorBuilder(context, _error!, _errorStack),
            ],
          ),
        );
      },
    );
  }
}
