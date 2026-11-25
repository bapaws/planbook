import 'package:flutter/material.dart';
import 'package:flutter_planbook/task/time_block/model/task_time_block_metrics.dart';

/// 时间网格背景线
class TaskTimeBlockGrid extends StatelessWidget {
  const TaskTimeBlockGrid({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: TaskTimeBlockMetrics.gridHeight,
      child: CustomPaint(
        painter: _HourLines(
          Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
      ),
    );
  }
}

class _HourLines extends CustomPainter {
  const _HourLines(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var hour = 0; hour < TaskTimeBlockMetrics.hourLabels.length; hour++) {
      canvas.drawRect(
        Rect.fromLTWH(
          0,
          hour * TaskTimeBlockMetrics.hourHeight,
          size.width,
          hour == 0 ? 1 : 0.5,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_HourLines oldDelegate) => color != oldDelegate.color;
}
