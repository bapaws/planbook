import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<Uint8List> renderTaskViewShareCard({
  required RenderRepaintBoundary boundary,
  required String title,
  required ThemeData theme,
  required TextDirection textDirection,
  required TextScaler textScaler,
}) async {
  const padding = 12.0;
  final colors = theme.colorScheme;
  final titlePainter = TextPainter(
    text: TextSpan(
      text: title,
      style: theme.textTheme.titleMedium?.copyWith(color: colors.onSurface),
    ),
    textDirection: textDirection,
    textScaler: textScaler,
    maxLines: 2,
    ellipsis: '…',
  );
  try {
    final size = boundary.size;
    titlePainter.layout(maxWidth: size.width);
    final headerHeight = titlePainter.height + padding * 2;
    final width = size.width + padding * 2;
    final height = size.height + headerHeight + padding * 2;
    final pixelRatio = math.min<double>(2, 4096 / math.max(width, height));

    // 只捕获任务区域，日期标题和不透明背景在导出时合成。
    final viewImage = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)
        ..scale(pixelRatio)
        ..drawColor(colors.surfaceContainerLow, BlendMode.src)
        ..drawRect(
          Offset(padding, headerHeight + padding) & size,
          Paint()..color = colors.surface,
        )
        ..drawImageRect(
          viewImage,
          Rect.fromLTWH(
            0,
            0,
            viewImage.width.toDouble(),
            viewImage.height.toDouble(),
          ),
          Offset(padding, headerHeight + padding) & size,
          Paint()..filterQuality = FilterQuality.low,
        );
      titlePainter.paint(
        canvas,
        Offset(
          textDirection == TextDirection.ltr
              ? padding
              : width - padding - titlePainter.width,
          padding * 1.5,
        ),
      );

      final picture = recorder.endRecording();
      try {
        final card = await picture.toImage(
          (width * pixelRatio).ceil(),
          (height * pixelRatio).ceil(),
        );
        try {
          final png = await card.toByteData(format: ui.ImageByteFormat.png);
          if (png == null) throw StateError('无法生成任务视图图片');
          return Uint8List.sublistView(png);
        } finally {
          card.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      viewImage.dispose();
    }
  } finally {
    titlePainter.dispose();
  }
}

Future<void> shareTaskViewCard({
  required Uint8List png,
  required String name,
  required String title,
  required Rect origin,
}) async {
  if (!kIsWeb && Platform.operatingSystem == 'ohos') {
    final cache = await getTemporaryDirectory();
    final directory = await cache.createTemp('task-share-');
    final file = await File('${directory.path}/$name').writeAsBytes(png);
    const channel = MethodChannel('com.bapaws.planbook/task_view_share');
    await channel.invokeMethod<void>('sharePng', {'path': file.path});
    return;
  }

  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(png, mimeType: 'image/png')],
      fileNameOverrides: [name],
      subject: title,
      sharePositionOrigin: origin,
    ),
  );
}
