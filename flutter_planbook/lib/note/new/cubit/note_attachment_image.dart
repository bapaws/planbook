import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as image;

typedef PreparedNoteImage = ({Uint8List bytes, int width, int height});

/// 保留比例，可直接处理平台支持的照片格式，再把 JPEG 编码移到后台 isolate。
Future<PreparedNoteImage> prepareNoteAttachmentImage(String path) async {
  const maxEdge = 1600;
  final buffer = await ui.ImmutableBuffer.fromFilePath(path);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final scale = math.min(
        1,
        maxEdge / math.max(descriptor.width, descriptor.height),
      );
      final codec = await descriptor.instantiateCodec(
        targetWidth: math.max(1, (descriptor.width * scale).round()),
        targetHeight: math.max(1, (descriptor.height * scale).round()),
      );
      try {
        final frame = (await codec.getNextFrame()).image;
        try {
          final pixels = await frame.toByteData(
            format: ui.ImageByteFormat.rawStraightRgba,
          );
          if (pixels == null) throw StateError('无法读取图片像素');
          return await compute(_encodeJpeg, (
            pixels,
            frame.width,
            frame.height,
          ));
        } finally {
          frame.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

PreparedNoteImage _encodeJpeg((ByteData, int, int) source) {
  final (pixels, width, height) = source;
  final rgba = image.Image.fromBytes(
    width: width,
    height: height,
    bytes: pixels.buffer,
    bytesOffset: pixels.offsetInBytes,
    numChannels: 4,
  );
  final jpeg = image.Image(width: width, height: height);
  image.fill(jpeg, color: image.ColorRgb8(255, 255, 255));
  image.compositeImage(jpeg, rgba);
  return (
    bytes: image.encodeJpg(jpeg, quality: 85),
    width: width,
    height: height,
  );
}
