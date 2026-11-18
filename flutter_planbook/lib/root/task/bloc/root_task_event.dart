part of 'root_task_bloc.dart';

sealed class RootTaskEvent extends Equatable {
  const RootTaskEvent();

  @override
  List<Object?> get props => [];
}

/// 切换单个标签的选中状态（多选）
final class RootTaskTagToggled extends RootTaskEvent {
  const RootTaskTagToggled({required this.tagId});

  final String tagId;

  @override
  List<Object?> get props => [tagId];
}

/// 清除所有标签筛选（显示全部数据）
final class RootTaskTagsClearedAll extends RootTaskEvent {
  const RootTaskTagsClearedAll();
}

final class RootTaskCountRequested extends RootTaskEvent {
  const RootTaskCountRequested();
}

final class RootTaskTaskCountRequested extends RootTaskEvent {
  const RootTaskTaskCountRequested({required this.mode});

  final TaskListMode mode;

  @override
  List<Object?> get props => [mode];
}

final class RootTaskDayViewTypeChanged extends RootTaskEvent {
  const RootTaskDayViewTypeChanged({this.dayViewType});

  final RootTaskViewType? dayViewType;

  @override
  List<Object?> get props => [dayViewType];
}

final class RootTaskWeekViewModeChanged extends RootTaskEvent {
  const RootTaskWeekViewModeChanged({this.weekViewMode});

  final TaskWeekViewMode? weekViewMode;

  @override
  List<Object?> get props => [weekViewMode];
}

final class RootTaskColorChanged extends RootTaskEvent {
  const RootTaskColorChanged({required this.useTagColors});

  final bool useTagColors;

  @override
  List<Object?> get props => [useTagColors];
}

final class RootTaskShowCompletedChanged extends RootTaskEvent {
  const RootTaskShowCompletedChanged({this.showCompleted});

  final bool? showCompleted;

  @override
  List<Object?> get props => [showCompleted];
}

final class RootTaskWeekGridCellKindChanged extends RootTaskEvent {
  const RootTaskWeekGridCellKindChanged({
    required this.kind,
    this.noteType,
  });

  final TaskWeekGridCellKind kind;
  final NoteType? noteType;

  @override
  List<Object?> get props => [kind, noteType];
}

final class RootTaskSourcePanelVisibilityChanged extends RootTaskEvent {
  const RootTaskSourcePanelVisibilityChanged({this.showSourcePanel});

  final bool? showSourcePanel;

  @override
  List<Object?> get props => [showSourcePanel];
}

final class RootTaskPriorityStyleRequested extends RootTaskEvent {
  const RootTaskPriorityStyleRequested();
}

final class RootTaskDailyTaskCountRequested extends RootTaskEvent {
  const RootTaskDailyTaskCountRequested({required this.date});

  final Jiffy date;

  @override
  List<Object?> get props => [date];
}

final class RootTaskTabFocusNoteTypeChanged extends RootTaskEvent {
  const RootTaskTabFocusNoteTypeChanged({required this.tab, this.noteType});

  final RootTaskTab tab;
  final NoteType? noteType;

  @override
  List<Object?> get props => [tab, noteType];
}

final class RootTaskRefreshRequested extends RootTaskEvent {
  const RootTaskRefreshRequested();
}
