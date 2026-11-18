import 'package:flutter/material.dart';
import 'package:planbook_api/database/color_scheme_converter.dart' as stored;
import 'package:planbook_api/entity/task_entity.dart';
import 'package:planbook_core/plus/hex_color.dart';

extension TaskEntityX on TaskEntity {
  stored.ColorScheme? firstTagColorScheme(Brightness brightness) {
    final tag = tags.firstOrNull;
    final scheme = brightness == Brightness.dark ? tag?.dark : tag?.light;
    if (scheme != null) return scheme;

    // 兼容只存了颜色值的旧标签。
    final color = tag?.color;
    if (color == null || color.isEmpty) return null;
    return stored.ColorScheme.fromColorScheme(
      ColorScheme.fromSeed(seedColor: color.toColor, brightness: brightness),
    );
  }
}
