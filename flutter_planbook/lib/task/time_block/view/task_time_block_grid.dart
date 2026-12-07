import 'package:flutter/material.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/task/new/view/task_quick_add.dart';
import 'package:flutter_planbook/task/time_block/model/task_time_block_metrics.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_selection.dart';
import 'package:jiffy/jiffy.dart';

/// 放在任务块后方，点击网格空白处时按落点预填开始时间。
class TaskTimeBlockAddArea extends StatelessWidget {
  const TaskTimeBlockAddArea({
    required this.dayStart,
    required this.isDemo,
    this.child = const SizedBox.expand(),
    super.key,
  });

  final Jiffy dayStart;
  final bool isDemo;
  final Widget child;

  void _openEditor(BuildContext context, int minutes) {
    if (isDemo) {
      context.router.push(const AppPurchasesRoute());
      return;
    }
    if (TaskTimeBlockSelection.of(context).clear()) return;
    openTaskQuickAdd(
      context,
      dueAt: dayStart.add(minutes: minutes),
      isAllDay: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.add,
      button: true,
      onTap: () => _openEditor(context, 9 * 60),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp: (details) => _openEditor(
          context,
          TaskTimeBlockMetrics.snapMinutesFromLocalDy(details.localPosition.dy),
        ),
        child: child,
      ),
    );
  }
}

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
