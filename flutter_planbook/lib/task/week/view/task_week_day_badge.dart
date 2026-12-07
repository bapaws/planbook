import 'package:flutter/material.dart';
import 'package:jiffy/jiffy.dart';

/// 周列表和时间块共用的星期、日期标签。
class TaskWeekDayBadge extends StatelessWidget {
  const TaskWeekDayBadge({
    required this.day,
    required this.colorScheme,
    required this.isToday,
    this.isHighlighted = false,
    this.padding = const EdgeInsets.all(8),
    super.key,
  });

  final Jiffy day;
  final ColorScheme colorScheme;
  final bool isToday;
  final bool isHighlighted;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = isHighlighted
        ? theme.colorScheme.primary
        : colorScheme.primaryContainer;
    final highlightText = theme.colorScheme.onPrimary;
    return Semantics(
      label: MaterialLocalizations.of(context).formatFullDate(day.dateTime),
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: Durations.short2,
        padding: padding,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isToday && !isHighlighted ? colorScheme.primary : background,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                day.E,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: isHighlighted ? highlightText : colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              day.date.toString(),
              style: theme.textTheme.labelSmall?.copyWith(
                color: isHighlighted ? highlightText : colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
