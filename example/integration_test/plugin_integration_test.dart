// This is a basic Flutter integration test.
//
// Since integration tests run in a full Flutter application, they can interact
// with the host side of a plugin implementation, unlike Dart unit tests.
//
// For more information about Flutter integration tests, please see
// https://flutter.dev/to/integration-testing

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:native_hdr_image_view/native_hdr_image_view.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('hasHdrSupport reports a native capability', (
    WidgetTester tester,
  ) async {
    expect(await NativeHdrImageView.hasHdrSupport(), isA<bool>());
  });

  testWidgets('native sources decode, cancel, and report errors', (
    tester,
  ) async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFF33AA66), ui.BlendMode.src);
    final picture = recorder.endRecording();
    final image = await picture.toImage(2, 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = data!.buffer.asUint8List();
    image.dispose();
    picture.dispose();

    final directory = await Directory.systemTemp.createTemp(
      'native_hdr_sources',
    );
    final file = await File('${directory.path}/image.png').writeAsBytes(bytes);
    addTearDown(() => directory.delete(recursive: true));

    final id = platformViewsRegistry.getNextPlatformViewId();
    final parameters = <String, Object?>{'imagePath': null, 'fit': 'contain'};
    final controller = Platform.isIOS
        ? await PlatformViewsService.initUiKitView(
            id: id,
            viewType: 'native_hdr_image_view',
            layoutDirection: ui.TextDirection.ltr,
            creationParams: parameters,
            creationParamsCodec: const StandardMessageCodec(),
          )
        : await PlatformViewsService.initAppKitView(
            id: id,
            viewType: 'native_hdr_image_view',
            layoutDirection: ui.TextDirection.ltr,
            creationParams: parameters,
            creationParamsCodec: const StandardMessageCodec(),
          );
    addTearDown(controller.dispose);
    final channel = MethodChannel('native_hdr_image_view/$id');

    await channel.invokeMethod<void>('update', <String, Object?>{
      'imagePath': file.path,
      'fit': 'cover',
    });
    await channel.invokeMethod<void>('update', <String, Object?>{
      'imageBytes': bytes,
      'fit': 'contain',
    });

    final superseded = channel.invokeMethod<void>('update', <String, Object?>{
      'imagePath': file.path,
      'fit': 'fitWidth',
    });
    await channel.invokeMethod<void>('update', <String, Object?>{
      'imageBytes': bytes,
      'fit': 'cover',
    });
    await superseded;

    for (final source in <Map<String, Object?>>[
      <String, Object?>{
        'imageBytes': Uint8List.fromList(<int>[1, 2, 3]),
      },
      <String, Object?>{'imagePath': '${directory.path}/missing.png'},
    ]) {
      await expectLater(
        channel.invokeMethod<void>('update', <String, Object?>{
          ...source,
          'fit': 'contain',
        }),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'invalid_image',
          ),
        ),
      );
    }
    await channel.invokeMethod<void>('update', parameters);
  });
}
