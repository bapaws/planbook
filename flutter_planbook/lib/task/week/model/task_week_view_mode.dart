enum TaskWeekViewMode {
  grid,
  list,
  timeBlock;

  TaskWeekViewMode get next => values[(index + 1) % values.length];
}

/// 八宫格第一格：周重点/总结，或侧栏数据源
enum TaskWeekGridCellKind { note, source }
