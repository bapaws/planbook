import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_planbook/root/task/view/task_view_share_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('系统收到任务视图 PNG 和 iPad 分享锚点', (tester) async {
    final cache = Directory.systemTemp.createTempSync('planbook-task-share-');
    addTearDown(() => cache.deleteSync(recursive: true));
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    final messenger = tester.binding.defaultBinaryMessenger;
    MethodCall? shared;
    messenger
      ..setMockMethodCallHandler(paths, (_) async => cache.path)
      ..setMockMethodCallHandler(share, (call) async {
        shared = call;
        return 'selected';
      });
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(paths, null)
        ..setMockMethodCallHandler(share, null);
    });

    const contentColor = Color(0xFF20A090);
    const viewKey = ValueKey('task-view');
    await tester.pumpWidget(
      const Center(
        child: RepaintBoundary(
          key: viewKey,
          child: SizedBox(
            width: 200,
            height: 100,
            child: ColoredBox(color: contentColor),
          ),
        ),
      ),
    );
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(viewKey),
    );
    final theme = ThemeData.dark();
    const filename = 'planbook-day-2026-11-06.png';
    const origin = Rect.fromLTWH(740, 20, 48, 48);
    await tester.runAsync(() async {
      final png = await renderTaskViewShareCard(
        boundary: boundary,
        title: 'Friday, November 6, 2026',
        theme: theme,
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      );
      await shareTaskViewCard(
        png: png,
        name: filename,
        title: '',
        origin: origin,
      );
      expect(shared?.method, 'share');
      final arguments = shared!.arguments as Map<Object?, Object?>;
      expect(arguments['mimeTypes'], ['image/png']);
      expect(arguments['originX'], origin.left);
      expect(arguments['originY'], origin.top);
      expect(arguments['originWidth'], origin.width);
      expect(arguments['originHeight'], origin.height);
      final file = File(
        (arguments['paths']! as List<Object?>).single! as String,
      );
      expect(file.uri.pathSegments.last, filename);

      final codec = await ui.instantiateImageCodec(await file.readAsBytes());
      final image = (await codec.getNextFrame()).image;
      try {
        expect(image.width, greaterThan(400));
        expect(image.height, greaterThan(200));
        final pixels = (await image.toByteData())!;
        expect(pixels.getUint32(0) & 0xFF, 0xFF);
        final center =
            ((image.height ~/ 2) * image.width + image.width ~/ 2) * 4;
        expect(pixels.getUint32(center), 0x20A090FF);
      } finally {
        image.dispose();
        codec.dispose();
      }
    });
  });
}
