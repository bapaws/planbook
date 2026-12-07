import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_planbook/app/view/app_network_image.dart';
import 'package:flutter_planbook/app/view/gallery_photo_view_wrapper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_view/photo_view.dart';

void main() {
  testWidgets('缩略图按设备像素解码并保留比例', (tester) async {
    final directory = Directory.systemTemp.createTempSync('note_thumbnail_');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/photo.png');
    final dimensions = await tester.runAsync(() async {
      final source = await createTestImage(width: 1600, height: 800);
      try {
        final bytes = (await source.toByteData(
          format: ui.ImageByteFormat.png,
        ))!;
        await file.writeAsBytes(bytes.buffer.asUint8List());
      } finally {
        source.dispose();
      }
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 2),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: AppNetworkImage(
                url: file.path,
                width: 120,
                height: 120,
                thumbnail: true,
              ),
            ),
          ),
        ),
      );

      final imageWidget = tester.widget<Image>(find.byType(Image));
      final stream = imageWidget.image.resolve(ImageConfiguration.empty);
      final decoded = Completer<Size>();
      final listener = ImageStreamListener(
        (info, _) {
          decoded.complete(
            Size(
              info.image.width.toDouble(),
              info.image.height.toDouble(),
            ),
          );
          info.dispose();
        },
        onError: decoded.completeError,
      );
      stream.addListener(listener);
      try {
        return await decoded.future.timeout(const Duration(seconds: 5));
      } finally {
        stream.removeListener(listener);
      }
    });
    expect(dimensions, const Size(256, 128));
    await tester.pump();
    expect(tester.getSize(find.byType(Image)), const Size(120, 120));

    await tester.pumpWidget(
      MaterialApp(home: GalleryPhotoViewWrapper(galleryItems: [file.path])),
    );
    final preview = tester.widget<PhotoView>(find.byType(PhotoView));
    expect(preview.imageProvider, FileImage(file));
  });
}
