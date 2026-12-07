import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/app/bloc/app_bloc.dart';
import 'package:flutter_planbook/app/model/app_color_schemes.dart';
import 'package:flutter_planbook/app/model/app_seed_colors.dart';
import 'package:flutter_planbook/app/purchases/bloc/app_purchases_bloc.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/note/type/cubit/note_type_new_cubit.dart';
import 'package:flutter_planbook/note/type/view/note_new_type_textfield.dart';
import 'package:flutter_planbook/root/home/bloc/root_home_bloc.dart';
import 'package:flutter_planbook/root/task/bloc/root_task_bloc.dart';
import 'package:flutter_planbook/root/task/model/root_task_tab.dart';
import 'package:flutter_planbook/root/task/view/root_task_page.dart';
import 'package:flutter_planbook/tag/detail/view/tag_detail_page.dart';
import 'package:flutter_planbook/task/inbox/view/task_inbox_page.dart';
import 'package:flutter_planbook/task/list/bloc/task_list_bloc.dart';
import 'package:flutter_planbook/task/list/view/task_drag_target.dart';
import 'package:flutter_planbook/task/month/bloc/task_month_bloc.dart';
import 'package:flutter_planbook/task/month/view/task_month_calendar_view.dart';
import 'package:flutter_planbook/task/month/view/task_month_cell.dart';
import 'package:flutter_planbook/task/month/view/task_month_list_tile.dart';
import 'package:flutter_planbook/task/month/view/task_month_page.dart';
import 'package:flutter_planbook/task/new/cubit/task_new_cubit.dart';
import 'package:flutter_planbook/task/new/view/task_quick_add.dart';
import 'package:flutter_planbook/task/priority/view/task_priority_page.dart';
import 'package:flutter_planbook/task/service/task_action_service.dart';
import 'package:flutter_planbook/task/source/bloc/task_source_bloc.dart';
import 'package:flutter_planbook/task/source/model/task_source_panel_type.dart';
import 'package:flutter_planbook/task/source/view/task_source_panel.dart';
import 'package:flutter_planbook/task/time_block/model/task_all_day_span.dart';
import 'package:flutter_planbook/task/time_block/model/task_time_block_layout_item.dart';
import 'package:flutter_planbook/task/time_block/model/task_time_block_metrics.dart';
import 'package:flutter_planbook/task/time_block/view/task_all_day_task_strip.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_current_time_line.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_demo_banner.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_drag_indicator.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_grid.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_item.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_page.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_selection.dart';
import 'package:flutter_planbook/task/today/bloc/task_today_bloc.dart';
import 'package:flutter_planbook/task/today/view/task_focus_view.dart';
import 'package:flutter_planbook/task/today/view/task_today_page.dart';
import 'package:flutter_planbook/task/week/bloc/task_week_bloc.dart';
import 'package:flutter_planbook/task/week/model/task_week_view_mode.dart';
import 'package:flutter_planbook/task/week/view/task_week_calendar_view.dart';
import 'package:flutter_planbook/task/week/view/task_week_cell.dart';
import 'package:flutter_planbook/task/week/view/task_week_day_badge.dart';
import 'package:flutter_planbook/task/week/view/task_week_focus_cell.dart';
import 'package:flutter_planbook/task/week/view/task_week_list_day_group.dart';
import 'package:flutter_planbook/task/week/view/task_week_list_day_tasks.dart';
import 'package:flutter_planbook/task/week/view/task_week_page.dart';
import 'package:flutter_planbook/task/week/view/task_week_time_block_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:planbook_api/database/color_scheme_converter.dart' as stored;
import 'package:planbook_core/planbook_core.dart';
import 'package:planbook_repository/planbook_repository.dart';

class _Root extends MockBloc<RootTaskEvent, RootTaskState>
    implements RootTaskBloc {}

class _Week extends MockBloc<TaskWeekEvent, TaskWeekState>
    implements TaskWeekBloc {}

class _Month extends MockBloc<TaskMonthEvent, TaskMonthState>
    implements TaskMonthBloc {}

class _Today extends MockBloc<TaskTodayEvent, TaskTodayState>
    implements TaskTodayBloc {}

class _Home extends MockBloc<RootHomeEvent, RootHomeState>
    implements RootHomeBloc {}

class _App extends MockBloc<AppEvent, AppState> implements AppBloc {}

class _Source extends MockBloc<TaskSourcePanelEvent, TaskSourcePanelState>
    implements TaskSourcePanelBloc {}

class _Purchases extends MockBloc<AppPurchasesEvent, AppPurchasesState>
    implements AppPurchasesBloc {}

class _NonProPurchasesState extends AppPurchasesState {
  const _NonProPurchasesState();

  @override
  bool get isPremium => false;
}

class _Tasks extends Mock implements TasksRepository {}

class _Tags extends Mock implements TagsRepository {}

class _Notes extends Mock implements NotesRepository {}

class _Actions extends Mock implements TaskActionService {}

class _Storage extends Mock implements Storage {}

final _date = Jiffy.parse('2026-10-19');

Note _note(String content, {NoteType? type}) {
  final resolved =
      type ??
      (content.startsWith('月')
          ? (content.contains('总结')
                ? NoteType.monthlySummary
                : NoteType.monthlyFocus)
          : (content.contains('总结')
                ? NoteType.weeklySummary
                : NoteType.weeklyFocus));
  return Note(
    id: content,
    title: content,
    content: content,
    images: const [],
    type: resolved,
    focusAt: PeriodNoteTarget(date: _date, type: resolved).focusAt,
    createdAt: _date,
  );
}

/// 用真实页面和任务列表 Bloc 验证局部重建，任务流只替换数据来源。
class _Harness {
  _Harness({TaskWeekViewMode weekMode = TaskWeekViewMode.grid}) {
    whenListen(
      root,
      rootStates.stream,
      initialState: RootTaskState(
        showSourcePanel: false,
        weekViewMode: weekMode,
      ),
    );
    when(() => root.isCompleted).thenAnswer((_) => root.state.isCompleted);
    whenListen(
      week,
      weekStates.stream,
      initialState: TaskWeekState(
        date: _date,
        focusNote: _note('周重点一'),
        isFocusNoteReady: true,
        isSummaryNoteReady: true,
      ),
    );
    whenListen(
      month,
      monthStates.stream,
      initialState: TaskMonthState(
        date: _date,
        weeks: _weeks(_date),
        focusNote: _note('月重点一'),
        isFocusNoteReady: true,
        isSummaryNoteReady: true,
      ),
    );
    whenListen(
      today,
      const Stream<TaskTodayState>.empty(),
      initialState: TaskTodayState(date: _date),
    );
    whenListen(
      purchases,
      const Stream<AppPurchasesState>.empty(),
      initialState: const AppPurchasesState(),
    );
    whenListen(
      home,
      const Stream<RootHomeState>.empty(),
      initialState: const RootHomeState(),
    );
    whenListen(
      app,
      const Stream<AppState>.empty(),
      initialState: const AppState(
        darkMode: DarkMode.light,
        seedColor: AppSeedColors.yellow,
      ),
    );
    when(
      () => tasks.getAllTodayTaskEntities(
        mode: any(named: 'mode'),
        day: any(named: 'day'),
        tagId: any(named: 'tagId'),
        priority: any(named: 'priority'),
        isCompleted: any(named: 'isCompleted'),
      ),
    ).thenAnswer((invocation) {
      final day = invocation.namedArguments[#day] as Jiffy?;
      if (day != null) {
        taskRequests++;
        final stream = taskStreamForDay?.call(day);
        if (stream != null) return stream;
      }
      return Stream.value(taskData);
    });
    when(
      () => notes.getNoteByFocusAt(any(), type: any(named: 'type')),
    ).thenAnswer(
      (call) => Stream.value(
        _note('路由笔记', type: call.namedArguments[#type] as NoteType?),
      ),
    );
  }

  final root = _Root();
  final week = _Week();
  final month = _Month();
  final today = _Today();
  final purchases = _Purchases();
  final home = _Home();
  final app = _App();
  final tasks = _Tasks();
  final notes = _Notes();
  final actions = _Actions();
  final rootStates = StreamController<RootTaskState>.broadcast();
  final weekStates = StreamController<TaskWeekState>.broadcast();
  final monthStates = StreamController<TaskMonthState>.broadcast();
  int taskRequests = 0;
  List<TaskEntity> taskData = const [];
  Stream<List<TaskEntity>> Function(Jiffy day)? taskStreamForDay;

  Widget wrap(Widget child, {RootStackRouter? router}) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<TasksRepository>.value(value: tasks),
        RepositoryProvider<TagsRepository>.value(value: _Tags()),
        RepositoryProvider<NotesRepository>.value(value: notes),
        RepositoryProvider<TaskActionService>.value(value: actions),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<RootTaskBloc>.value(value: root),
          BlocProvider<TaskWeekBloc>.value(value: week),
          BlocProvider<TaskMonthBloc>.value(value: month),
          BlocProvider<TaskTodayBloc>.value(value: today),
          BlocProvider<AppPurchasesBloc>.value(value: purchases),
          BlocProvider<RootHomeBloc>.value(value: home),
          BlocProvider<AppBloc>.value(value: app),
        ],
        child: router == null
            ? MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: EasyLoading.init(),
                home: Scaffold(body: child),
              )
            : MaterialApp.router(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: EasyLoading.init(),
                routerConfig: router.config(),
              ),
      ),
    );
  }

  Future<void> close() async {
    await rootStates.close();
    await weekStates.close();
    await monthStates.close();
  }
}

List<List<Jiffy?>> _weeks(Jiffy date) {
  final days = List<Jiffy?>.generate(
    date.daysInMonth,
    (i) => date.startOf(Unit.month).add(days: i),
  );
  final offset = date.startOf(Unit.month).dateTime.weekday - 1;
  days.insertAll(0, List<Jiffy?>.filled(offset, null));
  while (days.length % 7 != 0) {
    days.add(null);
  }
  return [
    for (var i = 0; i < days.length; i += 7) days.sublist(i, i + 7),
  ];
}

List<TaskListBloc> _taskBlocs(WidgetTester tester) {
  return tester.allElements
      .where(
        (element) =>
            element.widget is TaskMonthCell ||
            element.widget is TaskWeekCell ||
            element.widget is TaskWeekListDayTasksSliver,
      )
      .map((element) => element.read<TaskListBloc>())
      .toList();
}

TaskEntity _task(String id, {bool tagged = false}) => TaskEntity(
  task: Task(
    id: id,
    title: id,
    layer: 0,
    childCount: 0,
    order: 0,
    isAllDay: true,
    alarms: const [],
    createdAt: _date,
  ),
  tags: [
    if (tagged)
      TagEntity(
        tag: Tag(
          id: 'work',
          name: '工作',
          order: 0,
          level: 0,
          createdAt: _date,
        ),
      ),
  ],
);

class _DayFeed {
  _DayFeed(this.day);

  final Jiffy day;
  bool cancelled = false;
  late final controller = StreamController<List<TaskEntity>>(
    onCancel: () => cancelled = true,
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  // 抽屉等组件包含循环动画，只推进数据交付和本轮切换动画的有限帧。
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

Finder _weekDayBadge(Jiffy day, {bool? isHighlighted}) =>
    find.byWidgetPredicate(
      (widget) =>
          widget is TaskWeekDayBadge &&
          widget.day == day &&
          (isHighlighted == null || widget.isHighlighted == isHighlighted),
    );

RootStackRouter _quickAddRouter(
  Widget home,
  List<TaskNewRouteArgs> openedTasks, {
  List<NamedRouteDef> extraRoutes = const [],
}) {
  return RootStackRouter.build(
    routes: [
      NamedRouteDef(name: 'QuickAddHome', path: '/', builder: (_, _) => home),
      NamedRouteDef(
        name: TaskNewRoute.name,
        builder: (_, data) {
          openedTasks.add(data.argsAs<TaskNewRouteArgs>());
          return const Scaffold(body: Text('任务编辑器'));
        },
      ),
      ...extraRoutes,
    ],
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(_date);
    registerFallbackValue(TaskListMode.today);
    registerFallbackValue(TaskPriority.high);
    registerFallbackValue(_task('fallback').task);
    registerFallbackValue(_task('fallback'));
    registerFallbackValue(NoteType.weeklyFocus);
    registerFallbackValue(
      PeriodNoteTarget(date: _date, type: NoteType.monthlyFocus),
    );
  });

  test('入口指定的优先级、标签和时段优先于旧草稿', () {
    final tag = _task('预填标签', tagged: true).tags.single;
    final storage = _Storage();
    when(() => storage.read(any())).thenReturn({
      'title': '旧草稿',
      'priority': TaskPriority.none.value,
      'isAllDay': true,
      'tags': <Map<String, dynamic>>[],
    });
    when(() => storage.write(any(), any<dynamic>())).thenAnswer((_) async {});
    HydratedBloc.storage = storage;
    final start = _date.add(hours: 14, minutes: 30);
    final cubit = TaskNewCubit(
      tasksRepository: _Tasks(),
      taskActionService: _Actions(),
      dueAt: start,
      isAllDay: false,
      priority: TaskPriority.high,
      initialTags: [tag],
    );
    addTearDown(cubit.close);
    expect(cubit.state.title, '旧草稿');
    expect(cubit.state.priority, TaskPriority.high);
    expect(cubit.state.tags, [tag]);
    expect(cubit.state.startAt, start);
    expect(cubit.state.endAt, start.add(hours: 1));
    expect(cubit.state.isAllDay, isFalse);
  });

  testWidgets('标签详情任务页的加号预填当前标签，笔记页不显示任务加号', (tester) async {
    final h = _Harness();
    addTearDown(h.close);
    final task = _task('带标签的任务', tagged: true);
    final tag = task.tags.single;
    when(
      () => h.tasks.getTaskEntities(
        date: any(named: 'date'),
        mode: TaskListMode.tag,
        tagId: tag.id,
      ),
    ).thenAnswer((_) => Stream.value([task]));
    when(() => h.notes.getNoteEntitiesByTagId(tag.id)).thenAnswer(
      (_) => Stream.value(const <NoteEntity>[]),
    );
    final opened = <TaskNewRouteArgs>[];
    final router = _quickAddRouter(
      const Scaffold(),
      opened,
      extraRoutes: [
        NamedRouteDef(
          name: TagDetailRoute.name,
          builder: (_, data) => TagDetailPage(
            tag: data.argsAs<TagDetailRouteArgs>().tag,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(h.wrap(const SizedBox(), router: router));
    await _settle(tester);
    unawaited(router.push(TagDetailRoute(tag: tag)));
    await _settle(tester);

    final addButton = find.byType(TaskQuickAddButton);
    await tester.tap(addButton);
    await _settle(tester);
    expect(opened.single.initialTags, [tag]);

    router.pop();
    await _settle(tester);
    await tester.tap(find.byType(Tab).last);
    await _settle(tester);
    expect(addButton, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('收集箱选中的空标签分组仍可新建带标签的任务', (tester) async {
    final h = _Harness();
    addTearDown(h.close);
    final tag = _task('收集箱标签', tagged: true).tags.single;
    whenListen(
      h.home,
      const Stream<RootHomeState>.empty(),
      initialState: RootHomeState(tags: [tag]),
    );
    when(() => h.tasks.getTaskCount(mode: TaskListMode.inbox)).thenAnswer(
      (_) => Stream.value(0),
    );
    when(
      () => h.tasks.getTaskEntities(
        date: any(named: 'date'),
        mode: TaskListMode.inbox,
        tagId: tag.id,
      ),
    ).thenAnswer((_) => Stream.value(const <TaskEntity>[]));
    final opened = <TaskNewRouteArgs>[];
    final router = _quickAddRouter(
      const Scaffold(body: TaskInboxPage()),
      opened,
    );
    addTearDown(router.dispose);
    whenListen(
      h.root,
      h.rootStates.stream,
      initialState: h.root.state.copyWith(selectedTagIds: {tag.id}),
    );
    await tester.pumpWidget(h.wrap(const SizedBox(), router: router));
    await _settle(tester);
    await tester.tap(find.byType(TaskQuickAddButton));
    await _settle(tester);
    expect(opened.single.initialTags, [tag]);
    expect(opened.single.dueAt, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('空白四象限预填对应优先级和所选日期', (tester) async {
    final h = _Harness();
    addTearDown(h.close);
    final opened = <TaskNewRouteArgs>[];
    final router = _quickAddRouter(
      Scaffold(
        body: TaskPriorityPage(
          mode: TaskListMode.today,
          style: TaskPriorityStyle.solidColorBackground,
          date: _date,
        ),
      ),
      opened,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(h.wrap(const SizedBox(), router: router));
    await _settle(tester);
    final quadrant = find.byKey(const ValueKey('medium'));
    expect(quadrant, findsOneWidget);
    await tester.tap(
      find.descendant(
        of: quadrant,
        matching: find.byType(TaskQuickAddArea),
      ),
    );
    await _settle(tester);
    expect(opened.single.priority, TaskPriority.medium);
    expect(opened.single.dueAt, _date);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('侧栏空白区新建任务沿用当前标签或日期来源', (tester) async {
    final h = _Harness();
    addTearDown(h.close);
    final source = _Source();
    final states = StreamController<TaskSourcePanelState>.broadcast();
    addTearDown(states.close);
    final tag = _task('侧栏标签', tagged: true).tags.single;
    whenListen(
      source,
      states.stream,
      initialState: TaskSourcePanelState(sourceType: TaskSourcePanelTag([tag])),
    );
    final opened = <TaskNewRouteArgs>[];
    final router = _quickAddRouter(
      Scaffold(
        body: BlocProvider<TaskSourcePanelBloc>.value(
          value: source,
          child: const TaskSourcePanel(),
        ),
      ),
      opened,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(h.wrap(const SizedBox(), router: router));
    await _settle(tester);
    expect(find.byType(TaskQuickAddButton), findsNothing);
    final blank = find.byType(TaskQuickAddArea);
    await tester.tap(blank);
    await _settle(tester);
    expect(opened.single.initialTags, [tag]);

    router.pop();
    states.add(
      TaskSourcePanelState(
        sourceType: TaskSourcePanelDate(
          _date,
          filter: TaskSourcePanelDateFilter.notAllDay,
        ),
        tasks: [_task('已有任务')],
      ),
    );
    await _settle(tester);
    expect(find.text('已有任务'), findsOneWidget);
    expect(
      tester.getTopLeft(blank).dy,
      greaterThan(tester.getBottomLeft(find.text('已有任务')).dy),
    );
    await tester.tap(blank);
    await _settle(tester);
    expect(opened.last.dueAt, _date.add(hours: 9));
    expect(opened.last.isAllDay, isFalse);

    router.pop();
    states.add(
      TaskSourcePanelState(
        tasks: List.generate(20, (index) => _task('收集箱任务 $index')),
      ),
    );
    await _settle(tester);
    final footer = blank.hitTestable();
    expect(footer, findsNothing);
    await tester.scrollUntilVisible(footer, 300);
    await tester.tap(footer);
    await _settle(tester);
    expect(opened, hasLength(3));
    expect(opened.last.dueAt, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('周时间块空白处预填点击的日期和时刻', (tester) async {
    final h = _Harness(weekMode: TaskWeekViewMode.timeBlock);
    addTearDown(h.close);
    final opened = <TaskNewRouteArgs>[];
    final router = _quickAddRouter(
      const Scaffold(body: TaskWeekPage()),
      opened,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(h.wrap(const SizedBox(), router: router));
    await _settle(tester);

    final grid = find.byType(TaskTimeBlockAddArea).at(1);
    await tester.tapAt(
      tester.getTopLeft(grid) + const Offset(20, 9 * 60 + 32),
    );
    await _settle(tester);
    final args = opened.single;
    final start = _date.startOf(Unit.week).add(days: 1, hours: 9, minutes: 30);
    final state = TaskNewState.fromData(
      dueAt: args.dueAt,
      isAllDay: args.isAllDay,
    );
    expect(state.startAt, start);
    expect(state.endAt, start.add(hours: 1));
    expect(state.isAllDay, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  for (final (mode, cellType) in [
    (TaskWeekViewMode.grid, TaskWeekCell),
    (TaskWeekViewMode.list, TaskWeekListDayGroup),
    (null, TaskMonthCell),
  ]) {
    testWidgets('${mode?.name ?? 'month'} 空日期格预填格子日期', (tester) async {
      final h = _Harness(weekMode: mode ?? TaskWeekViewMode.grid);
      addTearDown(h.close);
      final opened = <TaskNewRouteArgs>[];
      final router = _quickAddRouter(
        Scaffold(
          body: mode == null ? const TaskMonthPage() : const TaskWeekPage(),
        ),
        opened,
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(h.wrap(const SizedBox(), router: router));
      await _settle(tester);

      final cell = find.byType(cellType).first;
      final day = switch (tester.widget(cell)) {
        TaskWeekCell(:final day) => day,
        TaskWeekListDayGroup(:final day) => day,
        TaskMonthCell(:final day) => day,
        _ => throw StateError('未找到日期格'),
      };
      await tester.tap(
        find.descendant(of: cell, matching: find.byType(TaskQuickAddArea)),
      );
      await _settle(tester);
      expect(opened.single.dueAt, day);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('月视图和时间块共用配色，取第一个标签且不重查任务', (
    tester,
  ) async {
    final h = _Harness();
    addTearDown(h.close);
    final firstScheme = ColorScheme.fromSeed(seedColor: Colors.purple);
    final selection = ValueNotifier<TaskTimeBlockSelectionId?>(null);
    addTearDown(selection.dispose);
    final secondScheme = ColorScheme.fromSeed(seedColor: Colors.orange);
    final tasks = [
      _task('多个标签').copyWith(
        tags: [
          for (final (id, scheme) in [
            ('first', firstScheme),
            ('second', secondScheme),
          ])
            TagEntity(
              tag: Tag(
                id: id,
                name: id,
                order: 0,
                level: 0,
                createdAt: _date,
                lightColorScheme: stored.ColorScheme.fromColorScheme(scheme),
              ),
            ),
        ],
      ),
      _task('无标签'),
    ];
    h.taskStreamForDay = (day) =>
        Stream.value(day.isSame(_date, unit: Unit.day) ? tasks : const []);
    await tester.pumpWidget(
      h.wrap(
        Row(
          children: [
            const Expanded(child: TaskMonthPage()),
            SizedBox(
              width: 180,
              height: 120,
              child: TaskTimeBlockSelection(
                selection: selection,
                child: Stack(
                  children: [
                    for (final (index, task) in tasks.indexed)
                      TaskTimeBlockItem(
                        item: TaskTimeBlockLayoutItem(
                          task: task,
                          top: index * 60.0,
                          height: 60,
                          startAt: _date.add(hours: index),
                          endAt: _date.add(hours: index + 1),
                          timeRangeLabel: '09:00 - 10:00',
                        ),
                        dayStart: _date,
                        parentWidth: 180,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await _settle(tester);

    Finder taskTile(Type tileType, String title) => find.ancestor(
      of: find.text(title),
      matching: find.byType(tileType),
    );

    Color? backgroundOf(Type tileType, String title) {
      final container = tester.widget<Container>(
        find
            .descendant(
              of: taskTile(tileType, title),
              matching: find.byType(Container),
            )
            .first,
      );
      return (container.decoration! as BoxDecoration).color;
    }

    final quadrantColor = AppColorSchemes.lightGreenLight.primaryContainer;
    const tileTypes = [TaskMonthListTile, TaskTimeBlockItem];
    final requests = h.taskRequests;
    for (final tileType in tileTypes) {
      expect(backgroundOf(tileType, '多个标签'), quadrantColor);
    }
    h.rootStates.add(h.root.state.copyWith(useTagColors: true));
    await _settle(tester);
    for (final tileType in tileTypes) {
      expect(backgroundOf(tileType, '多个标签'), firstScheme.primaryContainer);
      expect(backgroundOf(tileType, '无标签'), quadrantColor);
    }
    final drag = tester.widget<LongPressDraggable<TaskEntity>>(
      find.descendant(
        of: taskTile(TaskTimeBlockItem, '多个标签'),
        matching: find.byType(LongPressDraggable<TaskEntity>),
      ),
    );
    final feedback = (drag.feedback as Material).child! as Container;
    expect(
      (feedback.decoration! as BoxDecoration).color,
      firstScheme.primaryContainer,
    );
    h.rootStates.add(h.root.state.copyWith(useTagColors: false));
    await _settle(tester);
    for (final tileType in tileTypes) {
      expect(backgroundOf(tileType, '多个标签'), quadrantColor);
    }
    expect(h.taskRequests, requests);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('手机周时间块同屏展示七天，打开侧栏后支持横滑和跨天拖动', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final h = _Harness(weekMode: TaskWeekViewMode.list);
    addTearDown(h.close);
    final monday = _date.startOf(Unit.week);
    final tuesday = monday.add(days: 1);
    final start = monday.add(hours: 9);
    final mondayTask = _task('周一任务');
    final scheduled = mondayTask.copyWith(
      task: mondayTask.task.copyWith(
        isAllDay: false,
        startAt: Value(start),
        endAt: Value(start.add(hours: 1)),
        dueAt: Value(tuesday),
      ),
    );
    h.taskStreamForDay = (day) => Stream.value([
      if (day.isSame(monday, unit: Unit.day) ||
          day.isSame(tuesday, unit: Unit.day))
        scheduled,
    ]);
    when(
      () => h.tasks.update(
        task: any(named: 'task'),
        tags: any(named: 'tags'),
      ),
    ).thenAnswer((_) async {});

    await tester.pumpWidget(h.wrap(const TaskWeekPage()));
    await _settle(tester);
    expect(find.byType(TaskWeekListDayGroup), findsWidgets);
    h.rootStates.add(
      h.root.state.copyWith(weekViewMode: TaskWeekViewMode.timeBlock),
    );
    await _settle(tester);
    expect(find.byType(TaskWeekListDayGroup), findsNothing);
    final timeline = find.byType(TaskWeekTimeBlockView);
    expect(timeline, findsOneWidget);
    final grid = find.byType(TaskTimeBlockGrid);
    final dayColumns = find.byType(TaskTimeBlockDayScope);
    expect(grid, findsOneWidget);
    expect(dayColumns, findsNWidgets(7));
    final header = _weekDayBadge(tuesday);
    final fullWidthHeaderX = tester.getCenter(header).dx;
    expect(tester.getTopRight(dayColumns.last).dx, closeTo(390, 0.001));
    await tester.dragFrom(const Offset(300, 420), const Offset(-140, 0));
    await _settle(tester);
    expect(tester.getCenter(header).dx, fullWidthHeaderX);

    final block = find.byType(TaskTimeBlockItem);
    // 截止时间在周二，实际只占用周一的时间。
    expect(block, findsOneWidget);
    expect(tester.widget<TaskTimeBlockItem>(block).isCompact, isTrue);
    expect(
      tester.getTopLeft(block).dy,
      tester.getTopLeft(dayColumns.first).dy +
          9 * TaskTimeBlockMetrics.hourHeight,
    );

    final requests = h.taskRequests;
    h.rootStates.add(h.root.state.copyWith(showSourcePanel: true));
    await _settle(tester);
    expect(find.byKey(const ValueKey('week_source_panel')), findsOneWidget);
    expect(
      tester.getTopRight(dayColumns.last).dx,
      greaterThan(tester.getTopRight(timeline).dx),
    );

    const anchor = Offset(12, 24);
    final gesture = await tester.startGesture(
      tester.getTopLeft(block) + anchor,
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(
      tester.getTopLeft(dayColumns.first) +
          const Offset(0, 10 * 60 + 5) +
          anchor,
    );
    await tester.pump();
    final preview = find.byType(TaskTimeBlockDragIndicator);
    expect(tester.widget<TaskTimeBlockDragIndicator>(preview).label, '10:05');

    await gesture.moveTo(
      tester.getTopLeft(dayColumns.at(1)) +
          const Offset(0, 10 * 60 + 25) +
          anchor,
    );
    await tester.pump();
    expect(preview, findsOneWidget);
    final label = find.descendant(of: preview, matching: find.text('10:25'));
    expect(
      tester.getCenter(label).dx,
      lessThan(tester.getTopLeft(dayColumns.first).dx),
    );
    final previewRect = tester.getRect(preview);
    final timelineRect = tester.getRect(timeline);
    expect(previewRect.left, timelineRect.left);
    expect(previewRect.right, timelineRect.right);
    expect(
      previewRect.center.dy,
      closeTo(
        tester.getTopLeft(dayColumns.at(1)).dy +
            TaskTimeBlockMetrics.topFromMinutes(10 * 60 + 25),
        0.001,
      ),
    );
    await gesture.up();
    await _settle(tester);
    expect(preview, findsNothing);

    final updated =
        verify(
              () => h.tasks.update(
                task: captureAny(named: 'task'),
                tags: any(named: 'tags'),
              ),
            ).captured.single
            as Task;
    expect(updated.startAt, tuesday.add(hours: 10, minutes: 25));
    expect(updated.endAt, tuesday.add(hours: 11, minutes: 25));

    final before = tester.getCenter(header).dx;
    final left = tester.getTopLeft(dayColumns.at(1)).dx;
    final gridLeft = tester.getTopLeft(grid).dx;
    await tester.dragFrom(const Offset(200, 420), const Offset(-120, 0));
    await _settle(tester);
    expect(tester.getCenter(header).dx, lessThan(before));
    expect(
      before - tester.getCenter(header).dx,
      closeTo(left - tester.getTopLeft(dayColumns.at(1)).dx, 0.001),
    );
    expect(tester.getTopLeft(grid).dx, gridLeft);
    h.rootStates.add(h.root.state.copyWith(showSourcePanel: false));
    await _settle(tester);
    expect(tester.getCenter(header).dx, closeTo(fullWidthHeaderX, 0.001));
    expect(tester.getTopRight(dayColumns.last).dx, closeTo(390, 0.001));

    final gridTop = tester.getTopLeft(grid).dy;
    final headerBeforeScroll = tester.getRect(header);
    final taskBeforeScroll = tester.widget<TaskTimeBlockItem>(block);
    await tester.dragFrom(const Offset(300, 420), const Offset(0, -120));
    await _settle(tester);
    expect(tester.getTopLeft(grid).dy, lessThan(gridTop));
    expect(tester.getRect(header), headerBeforeScroll);
    expect(tester.widget<TaskTimeBlockItem>(block), same(taskBeforeScroll));
    expect(h.taskRequests, requests);

    tester.view.physicalSize = const Size(320, 844);
    final nextWeek = monday.add(weeks: 1);
    h.weekStates.add(h.week.state.copyWith(date: nextWeek));
    await _settle(tester);
    expect(block, findsNothing);
    expect(_weekDayBadge(nextWeek), findsOneWidget);
    expect(tester.getTopRight(dayColumns.last).dx, closeTo(320, 0.001));
    expect(h.taskRequests, requests + 7);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('顶部只显示全天任务，定时跨天任务在小时网格按日分段', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final h = _Harness(weekMode: TaskWeekViewMode.timeBlock);
    addTearDown(h.close);
    final monday = _date.startOf(Unit.week);
    TaskEntity scheduled(
      String title,
      Jiffy start,
      Jiffy end, {
      bool allDay = false,
    }) {
      final source = _task(title);
      return source.copyWith(
        task: source.task.copyWith(
          startAt: Value(start),
          endAt: Value(end),
          isAllDay: allDay,
        ),
      );
    }

    final tasks = [
      scheduled(
        '上周延续',
        monday.subtract(days: 1),
        monday.add(days: 3),
        allDay: true,
      ),
      scheduled('跨天工作', monday.add(hours: 22), monday.add(days: 1, hours: 10)),
      scheduled('全天培训', monday.add(days: 1), monday.add(days: 4), allDay: true),
      scheduled('全天整理', monday.add(days: 4), monday.add(days: 5), allDay: true),
      scheduled('当天结束', monday.add(hours: 20), monday.add(days: 1)),
    ];
    h.taskStreamForDay = (_) => Stream.value(tasks);

    await tester.pumpWidget(h.wrap(const TaskWeekPage()));
    await _settle(tester);
    final strip = find.byType(TaskAllDayTaskStrip);
    final stripLabel = find.text('All Day');
    Finder bar(String title) =>
        find.descendant(of: strip, matching: find.text(title));
    expect(stripLabel, findsOneWidget);
    expect(bar('上周延续'), findsOneWidget);
    expect(bar('跨天工作'), findsNothing);
    expect(bar('全天培训'), findsOneWidget);
    expect(bar('全天整理'), findsOneWidget);
    expect(bar('当天结束'), findsNothing);
    final blocks = tester
        .widgetList<TaskTimeBlockItem>(find.byType(TaskTimeBlockItem))
        .map((widget) => widget.item)
        .toList();
    expect(blocks.map((item) => item.task.title), [
      '当天结束',
      '跨天工作',
      '跨天工作',
    ]);
    expect(blocks[1].startAt, monday.add(hours: 22));
    expect(blocks[1].endAt, monday.endOf(Unit.day));
    expect(blocks[2].startAt, monday.add(days: 1));
    expect(blocks[2].endAt, monday.add(days: 1, hours: 10));
    expect(
      tester.getCenter(bar('全天培训')).dy,
      isNot(tester.getCenter(bar('上周延续')).dy),
    );

    final columns = find.byType(TaskTimeBlockDayScope);
    expect(
      tester.getTopLeft(bar('上周延续')).dx,
      inInclusiveRange(
        tester.getTopLeft(columns.first).dx,
        tester.getTopRight(columns.first).dx,
      ),
    );
    h.rootStates.add(h.root.state.copyWith(showSourcePanel: true));
    await _settle(tester);
    final labelPosition = tester.getCenter(stripLabel);
    final barLeft = tester.getTopLeft(bar('全天培训')).dx;
    final tuesdayLeft = tester.getTopLeft(columns.at(1)).dx;
    await tester.dragFrom(const Offset(200, 430), const Offset(-110, 0));
    await _settle(tester);
    expect(tester.getCenter(stripLabel), labelPosition);
    expect(tester.getTopLeft(bar('全天培训')).dx, lessThan(barLeft));
    expect(
      barLeft - tester.getTopLeft(bar('全天培训')).dx,
      closeTo(
        tuesdayLeft - tester.getTopLeft(columns.at(1)).dx,
        0.001,
      ),
    );

    h.weekStates.add(h.week.state.copyWith(date: monday.add(weeks: 1)));
    await _settle(tester);
    expect(stripLabel, findsOneWidget);
    expect(bar('上周延续'), findsNothing);
    expect(bar('全天培训'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('日全天胶囊同排等宽，每行填满且省略长标题', (tester) async {
    final h = _Harness();
    addTearDown(h.close);
    final selection = ValueNotifier<TaskTimeBlockSelectionId?>(null);
    addTearDown(selection.dispose);
    final day = _date.startOf(Unit.day);
    const titles = [
      'A 报表',
      'B 核对主页与商店的多语言更新内容和所有需要上传的宣传截图',
      'C 准备发布材料',
    ];
    await tester.pumpWidget(
      h.wrap(
        Align(
          alignment: Alignment.topLeft,
          child: TaskTimeBlockSelection(
            selection: selection,
            child: TaskAllDayTaskStrip(
              days: [day],
              dayWidth: 260,
              maxHeight: 84,
              wrapChips: true,
              tasks: [
                for (final task in titles.map(_task))
                  task.copyWith(
                    task: task.task.copyWith(startAt: Value(day)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    Finder chip(String title) =>
        find.byKey(ValueKey<(String, Jiffy?)>((title, null)));
    final short = tester.getRect(chip(titles[0]));
    final long = tester.getRect(chip(titles[1]));
    final single = tester.getRect(chip(titles[2]));
    expect(short.width, closeTo(long.width, 0.001));
    expect(short.top, long.top);
    expect(long.left, greaterThan(short.right));
    expect(single.top, greaterThan(short.bottom));
    expect(single.left, short.left);
    final strip = tester.getRect(find.byType(TaskAllDayTaskStrip));
    expect(long.right, closeTo(strip.right - 3, 0.001));
    expect(single.right, long.right);
    final paragraph = tester.renderObject<RenderParagraph>(
      find.text(titles[1]),
    );
    expect(paragraph.didExceedMaxLines, isTrue);
    expect(
      tester.widget<Text>(find.text(titles[1])).overflow,
      TextOverflow.ellipsis,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('日全天区支持空白投放、完成、撤销完成和选中详情', (tester) async {
    final h = _Harness();
    addTearDown(h.close);
    final completionRequests = <TaskEntity>[];
    when(h.actions.playCompletedFeedback).thenAnswer((_) async {});
    when(
      () => h.actions.completeTask(task: any(named: 'task')),
    ).thenAnswer((invocation) async {
      completionRequests.add(invocation.namedArguments[#task]! as TaskEntity);
      return [];
    });
    final day = _date.startOf(Unit.day);
    TaskEntity scheduled(
      String title,
      Jiffy start,
      Jiffy end, {
      bool allDay = true,
    }) {
      final task = _task(title);
      return task.copyWith(
        task: task.task.copyWith(
          startAt: Value(start),
          endAt: Value(end),
          isAllDay: allDay,
        ),
      );
    }

    final initial = [
      scheduled('单日全天', day, day.endOf(Unit.day)),
      scheduled('跨天全天', day.subtract(days: 1), day.add(days: 2)),
      scheduled('午夜结束', day.subtract(days: 1), day),
      scheduled('有具体时间', day.add(hours: 9), day.add(hours: 10), allDay: false),
    ];
    final inboxTask = _task('待排期');
    final changes = StreamController<TaskEntity>.broadcast();
    addTearDown(changes.close);
    h.taskStreamForDay = (_) async* {
      yield initial;
      yield* changes.stream.map((task) => [...initial, task]);
    };
    when(
      () => h.tasks.getAllTodayTaskEntities(
        mode: TaskListMode.inbox,
        isCompleted: any(named: 'isCompleted'),
      ),
    ).thenAnswer((_) async* {
      yield [inboxTask];
      yield* changes.stream.map((_) => <TaskEntity>[]);
    });
    final written = <Task>[];
    when(
      () => h.tasks.update(
        task: any(named: 'task'),
        tags: any(named: 'tags'),
      ),
    ).thenAnswer((invocation) async {
      final task = invocation.namedArguments[#task]! as Task;
      written.add(task);
      changes.add(inboxTask.copyWith(task: task));
    });

    final opened = <TaskDetailRouteArgs>[];
    final router = _quickAddRouter(
      const Scaffold(body: TaskTodayPage()),
      [],
      extraRoutes: [
        NamedRouteDef(
          name: TaskDetailRoute.name,
          builder: (_, data) {
            opened.add(data.argsAs<TaskDetailRouteArgs>());
            return const Scaffold(body: Text('全天任务详情'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(h.wrap(const SizedBox(), router: router));
    await _settle(tester);
    h.rootStates.add(
      h.root.state.copyWith(
        dayViewType: RootTaskViewType.timeBlock,
        showSourcePanel: true,
      ),
    );
    await _settle(tester);

    final strip = find.byType(TaskAllDayTaskStrip);
    Finder bar(String title) =>
        find.descendant(of: strip, matching: find.text(title));
    Finder chip(String title) =>
        find.byKey(ValueKey<(String, Jiffy?)>((title, null)));
    expect(bar('单日全天'), findsOneWidget);
    expect(bar('跨天全天'), findsOneWidget);
    expect(bar('午夜结束'), findsNothing);
    expect(bar('有具体时间'), findsNothing);
    expect(find.byType(TaskTimeBlockItem), findsOneWidget);

    final source = find.byKey(const ValueKey('source-panel'));
    final draggable = find.descendant(
      of: source,
      matching: find.byType(LongPressDraggable<TaskEntity>),
    );
    final gesture = await tester.startGesture(tester.getCenter(draggable));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(tester.getCenter(find.text('All Day')));
    await tester.pump();
    final highlight = Theme.of(tester.element(strip)).colorScheme.primary
        .withValues(alpha: 0.14);
    expect(
      find.ancestor(
        of: strip,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color == highlight,
        ),
      ),
      findsOneWidget,
    );
    final firstChip = tester.getRect(chip('单日全天'));
    final secondChip = tester.getRect(chip('跨天全天'));
    await gesture.moveTo(
      Offset(
        (firstChip.right + secondChip.left) / 2,
        firstChip.center.dy,
      ),
    );
    await tester.pump();
    await gesture.up();
    await _settle(tester);
    expect(written.single.startAt, day);
    expect(written.single.endAt, day.endOf(Unit.day));
    expect(written.single.isAllDay, isTrue);
    expect(draggable, findsNothing);
    expect(bar('待排期'), findsOneWidget);

    Finder completion(IconData icon) => find.descendant(
      of: chip('跨天全天'),
      matching: find.byIcon(icon),
    );
    await tester.tap(completion(CupertinoIcons.circle));
    await _settle(tester);
    expect(completionRequests.single.id, '跨天全天');
    expect(completionRequests.single.isCompleted, isFalse);
    expect(opened, isEmpty);
    await tester.tap(completion(CupertinoIcons.checkmark_circle_fill));
    await _settle(tester);
    expect(completionRequests, hasLength(2));
    expect(completionRequests.last.isCompleted, isTrue);
    expect(completion(CupertinoIcons.circle), findsOneWidget);

    await tester.tap(bar('跨天全天'));
    await tester.pump();
    expect(opened, isEmpty);
    await tester.tap(bar('跨天全天'));
    await _settle(tester);
    expect(opened.single.taskId, '跨天全天');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('周顶部接收收集箱任务，并能拉伸和移动全天范围', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final h = _Harness(weekMode: TaskWeekViewMode.timeBlock);
    addTearDown(h.close);
    final inboxTask = _task('全天任务');
    final changes = StreamController<TaskEntity>.broadcast();
    addTearDown(changes.close);
    var current = inboxTask;
    List<TaskEntity> tasksOn(Jiffy day, TaskEntity task) => [
      if (taskAllDaySpan(task)?.occupies(day) ?? false) task,
    ];
    h.taskStreamForDay = (day) async* {
      yield tasksOn(day, current);
      yield* changes.stream.map((task) => tasksOn(day, task));
    };
    when(
      () => h.tasks.getAllTodayTaskEntities(
        mode: TaskListMode.inbox,
        isCompleted: any(named: 'isCompleted'),
      ),
    ).thenAnswer((_) async* {
      yield [if (current.startAt == null) current];
      yield* changes.stream.map((task) => [if (task.startAt == null) task]);
    });
    final written = <Task>[];
    when(
      () => h.tasks.update(
        task: any(named: 'task'),
        tags: any(named: 'tags'),
      ),
    ).thenAnswer((invocation) async {
      final task = invocation.namedArguments[#task]! as Task;
      written.add(task);
      current = current.copyWith(task: task);
      changes.add(current);
    });

    await tester.pumpWidget(h.wrap(const TaskWeekPage()));
    h.rootStates.add(h.root.state.copyWith(showSourcePanel: true));
    await _settle(tester);
    final source = find.byKey(const ValueKey('week_source_panel'));
    final sourceDrag = find.descendant(
      of: source,
      matching: find.byType(LongPressDraggable<TaskEntity>),
    );
    final columns = find.byType(TaskTimeBlockDayScope);
    final strip = find.byType(TaskAllDayTaskStrip);
    final monday = tester.widget<TaskTimeBlockDayScope>(columns.first).date;
    final gesture = await tester.startGesture(tester.getCenter(sourceDrag));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(
      Offset(
        tester.getCenter(columns.first).dx,
        tester.getCenter(strip).dy,
      ),
    );
    await tester.pump();
    await gesture.up();
    await _settle(tester);
    expect(written.single.startAt, monday);
    expect(written.single.endAt, monday.endOf(Unit.day));
    expect(written.single.isAllDay, isTrue);
    expect(sourceDrag, findsNothing);

    final bar = find.byKey(ValueKey<(String, Jiffy?)>((inboxTask.id, null)));
    expect(bar, findsOneWidget);
    h.rootStates.add(h.root.state.copyWith(showSourcePanel: false));
    await _settle(tester);
    await tester.tap(bar);
    await tester.pump();
    final dayWidth = tester.getSize(columns.first).width;
    var rect = tester.getRect(bar);
    await tester.dragFrom(
      Offset(rect.right - 6, rect.center.dy),
      Offset(dayWidth * 2, 0),
    );
    await _settle(tester);
    expect(written.last.startAt, monday);
    expect(written.last.endAt, monday.add(days: 2).endOf(Unit.day));

    rect = tester.getRect(bar);
    await tester.dragFrom(
      Offset(rect.left + 6, rect.center.dy),
      Offset(dayWidth, 0),
    );
    await _settle(tester);
    expect(written.last.startAt, monday.add(days: 1));
    expect(written.last.endAt, monday.add(days: 2).endOf(Unit.day));

    final grab = Offset(
      tester.getCenter(columns.at(2)).dx,
      tester.getCenter(bar).dy,
    );
    final move = await tester.startGesture(grab);
    await tester.pump(const Duration(milliseconds: 600));
    await move.moveBy(Offset(dayWidth * 2, 0));
    await tester.pump();
    await move.up();
    await _settle(tester);
    expect(written, hasLength(4));
    expect(written.last.startAt, monday.add(days: 3));
    expect(written.last.endAt, monday.add(days: 4).endOf(Unit.day));
    expect(written.last.isAllDay, isTrue);
    expect(bar, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('全天范围移动保留天数，午夜结束按上一天计算', () {
    final monday = _date.startOf(Unit.week);
    final exclusive = (
      startAt: monday,
      endAt: monday.add(days: 2),
    );
    final moved = exclusive.moveTo(monday.add(days: 2));
    expect(moved.startAt, monday.add(days: 2));
    expect(moved.endAt, monday.add(days: 4));
    expect(exclusive.lastDay, monday.add(days: 1));
    expect(
      exclusive.resizeTo(monday, fromStart: false).endAt,
      monday.add(days: 1),
    );
  });

  test('定时跨天任务拖入顶部时变成落点当天的全天任务', () {
    final monday = _date.startOf(Unit.week);
    final original = _task('定时跨天任务');
    final timed = original.copyWith(
      task: original.task.copyWith(
        isAllDay: false,
        startAt: Value(monday.add(hours: 22)),
        endAt: Value(monday.add(days: 1, hours: 2)),
      ),
    );
    final target = monday.add(days: 2);
    expect(taskAllDaySpan(timed), isNull);
    expect(allDaySpanForDrop(timed, target), (
      startAt: target,
      endAt: target.endOf(Unit.day),
    ));
  });

  testWidgets('投放到顶部右侧时自动横滑，小时网格不纵滑', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final h = _Harness(weekMode: TaskWeekViewMode.timeBlock);
    addTearDown(h.close);
    h
      ..taskData = [_task('待安排全天')]
      ..taskStreamForDay = (_) => Stream.value([]);
    when(
      () => h.tasks.update(
        task: any(named: 'task'),
        tags: any(named: 'tags'),
      ),
    ).thenAnswer((_) async {});

    await tester.pumpWidget(h.wrap(const TaskWeekPage()));
    h.rootStates.add(h.root.state.copyWith(showSourcePanel: true));
    await _settle(tester);
    final scopes = find.byType(TaskTimeBlockDayScope);
    Finder scrollable({required Axis axis}) => find.ancestor(
      of: scopes.first,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView && widget.scrollDirection == axis,
      ),
    );
    final horizontal = scrollable(axis: Axis.horizontal);
    final horizontalController = tester
        .widget<SingleChildScrollView>(horizontal)
        .controller!;
    final verticalController = tester
        .widget<SingleChildScrollView>(scrollable(axis: Axis.vertical))
        .controller!;
    final verticalOffset = verticalController.offset;
    final draggable = find.descendant(
      of: find.byKey(const ValueKey('week_source_panel')),
      matching: find.byType(LongPressDraggable<TaskEntity>),
    );
    final gesture = await tester.startGesture(tester.getCenter(draggable));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(
      Offset(
        tester.getRect(horizontal).right - 8,
        tester.getCenter(find.byType(TaskAllDayTaskStrip)).dy,
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
    expect(horizontalController.offset, greaterThan(0));
    expect(
      horizontalController.offset,
      horizontalController.position.maxScrollExtent,
    );
    expect(verticalController.offset, verticalOffset);
    await gesture.up();
    await _settle(tester);

    final updated =
        verify(
              () => h.tasks.update(
                task: captureAny(named: 'task'),
                tags: any(named: 'tags'),
              ),
            ).captured.single
            as Task;
    final lastDay = tester.widget<TaskTimeBlockDayScope>(scopes.last).date;
    expect(updated.startAt, lastDay);
    expect(updated.endAt, lastDay.endOf(Unit.day));
    expect(updated.isAllDay, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('从收集箱拖到周时间块边缘时自动横滑并投到新日期', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final h = _Harness(weekMode: TaskWeekViewMode.timeBlock);
    addTearDown(h.close);
    final inboxTask = _task('待排期');
    h
      ..taskData = [inboxTask]
      ..taskStreamForDay = (_) => Stream.value([]);
    when(
      () => h.tasks.update(
        task: any(named: 'task'),
        tags: any(named: 'tags'),
      ),
    ).thenAnswer((_) async {});

    await tester.pumpWidget(h.wrap(const TaskWeekPage()));
    h.rootStates.add(h.root.state.copyWith(showSourcePanel: true));
    await _settle(tester);
    final columns = find.byType(TaskTimeBlockDayScope);
    final scroll = find.ancestor(
      of: columns.first,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.horizontal,
      ),
    );
    final controller = tester.widget<SingleChildScrollView>(scroll).controller!;
    final viewport = tester.getRect(scroll);

    final source = find.byKey(const ValueKey('week_source_panel'));
    final draggable = find.descendant(
      of: source,
      matching: find.byType(LongPressDraggable<TaskEntity>),
    );
    final origin = tester.getCenter(draggable);
    final anchorY = origin.dy - tester.getTopLeft(draggable).dy;
    final primary = Theme.of(tester.element(columns.first)).colorScheme.primary;
    final colored = find.byWidgetPredicate(
      (widget) => widget is ColoredBox && widget.color == primary,
    );
    Finder lineIn(Finder column) =>
        find.descendant(of: column, matching: colored);
    Finder highlightedHeader(Jiffy day) =>
        _weekDayBadge(day, isHighlighted: true);

    const minutes = 10 * 60 + 15;
    final first = columns.first;
    final last = columns.last;
    final firstDay = tester.widget<TaskTimeBlockDayScope>(first).date;
    final lastDay = tester.widget<TaskTimeBlockDayScope>(last).date;
    final y =
        viewport.top + TaskTimeBlockMetrics.topFromMinutes(minutes) + anchorY;
    final rightEdge = Offset(viewport.right - 8, y);
    final leftEdge = Offset(viewport.left + 8, y);
    expect(tester.getTopLeft(last).dx, greaterThan(viewport.right));

    final gesture = await tester.startGesture(origin);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(rightEdge);
    await tester.pump();
    final preview = find.byType(TaskTimeBlockDragIndicator);
    expect(tester.widget<TaskTimeBlockDragIndicator>(preview).minutes, minutes);
    expect(highlightedHeader(lastDay), findsNothing);
    await tester.pump(const Duration(milliseconds: 160));
    expect(controller.offset, greaterThan(0));

    await gesture.moveTo(Offset(viewport.center.dx, y));
    final stoppedOffset = controller.offset;
    await tester.pump(const Duration(milliseconds: 160));
    expect(controller.offset, stoppedOffset);

    await gesture.moveTo(leftEdge);
    await tester.pump(const Duration(milliseconds: 800));
    expect(controller.offset, 0);
    expect(highlightedHeader(firstDay), findsOneWidget);
    expect(lineIn(first), findsOneWidget);

    await gesture.moveTo(Offset(tester.getCenter(source).dx, y));
    await tester.pump(const Duration(milliseconds: 160));
    expect(controller.offset, 0);
    expect(highlightedHeader(firstDay), findsNothing);
    expect(lineIn(first), findsNothing);
    expect(preview, findsNothing);

    await gesture.moveTo(rightEdge);
    await tester.pump(const Duration(milliseconds: 800));
    expect(controller.offset, controller.position.maxScrollExtent);
    expect(tester.widget<TaskTimeBlockDragIndicator>(preview).minutes, minutes);
    expect(highlightedHeader(firstDay), findsNothing);
    expect(lineIn(first), findsNothing);
    expect(highlightedHeader(lastDay), findsOneWidget);
    final lineRect = tester.getRect(lineIn(last));
    final columnRect = tester.getRect(last);
    expect(lineRect.left, columnRect.left);
    expect(lineRect.right, columnRect.right);
    expect(lineRect.center.dy, tester.getRect(preview).center.dy);

    await gesture.up();
    await _settle(tester);
    expect(highlightedHeader(lastDay), findsNothing);
    expect(lineIn(last), findsNothing);
    expect(draggable, findsNothing);

    final updated =
        verify(
              () => h.tasks.update(
                task: captureAny(named: 'task'),
                tags: any(named: 'tags'),
              ),
            ).captured.single
            as Task;
    expect(updated.id, inboxTask.id);
    expect(updated.startAt, lastDay.add(minutes: minutes));
    expect(updated.endAt, lastDay.add(minutes: minutes + 60));
    await tester.pumpWidget(const SizedBox());
  });

  for (final resizeStart in [true, false]) {
    final edge = resizeStart ? '上' : '下';
    testWidgets('调整跨天任务的$edge边缘时保留另一端的原始时间', (tester) async {
      final h = _Harness(weekMode: TaskWeekViewMode.timeBlock);
      addTearDown(h.close);
      final firstDay = _date.startOf(Unit.week);
      final nextDay = firstDay.add(days: 1);
      final start = firstDay.add(hours: 9);
      final end = nextDay.add(hours: 10);
      final task = _task('跨天任务');
      final scheduled = task.copyWith(
        task: task.task.copyWith(
          isAllDay: false,
          startAt: Value(start),
          endAt: Value(end),
        ),
      );
      h.taskStreamForDay = (day) => Stream.value([
        if (day.isSame(firstDay, unit: Unit.day) ||
            day.isSame(nextDay, unit: Unit.day))
          scheduled,
      ]);
      when(
        () => h.tasks.update(
          task: any(named: 'task'),
          tags: any(named: 'tags'),
        ),
      ).thenAnswer((_) async {});

      await tester.pumpWidget(h.wrap(const TaskWeekPage()));
      await _settle(tester);
      final resizeDay = resizeStart ? firstDay : nextDay;
      final block = find.byWidgetPredicate(
        (widget) =>
            widget is TaskTimeBlockItem &&
            widget.dayStart.isSame(resizeDay, unit: Unit.day),
      );
      final rect = tester.getRect(block);
      final edgePoint = Offset(
        rect.left + 8,
        resizeStart ? rect.top + 6 : rect.bottom - 6,
      );
      await tester.tapAt(edgePoint);
      await tester.pump();
      await tester.dragFrom(edgePoint, const Offset(0, 45));
      await _settle(tester);

      final updated =
          verify(
                () => h.tasks.update(
                  task: captureAny(named: 'task'),
                  tags: any(named: 'tags'),
                ),
              ).captured.single
              as Task;
      if (resizeStart) {
        expect(updated.startAt!.isAfter(start), isTrue);
        expect(updated.endAt, end);
      } else {
        expect(updated.startAt, start);
        expect(updated.endAt!.isAfter(end), isTrue);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final isWeek in [false, true]) {
    final view = isWeek ? '周' : '日';
    testWidgets('$view时间块先选中再打开详情，空白处可取消选中', (tester) async {
      final h = _Harness(weekMode: TaskWeekViewMode.timeBlock);
      addTearDown(h.close);
      final monday = _date.startOf(Unit.week);
      TaskEntity scheduled(
        String title,
        Jiffy start,
        Jiffy end, {
        bool allDay = false,
      }) {
        final task = _task(title);
        return task.copyWith(
          task: task.task.copyWith(
            startAt: Value(start),
            endAt: Value(end),
            isAllDay: allDay,
          ),
        );
      }

      h.taskStreamForDay = (day) => Stream.value([
        if (day.isSame(monday, unit: Unit.day)) ...[
          scheduled(
            '学习',
            monday.add(hours: 9),
            monday.add(hours: 9, minutes: 15),
          ),
          scheduled('开会', monday.add(hours: 10), monday.add(hours: 11)),
          scheduled('全天', monday, monday.endOf(Unit.day), allDay: true),
        ],
      ]);
      final opened = <TaskDetailRouteArgs>[];
      final quickAdds = <TaskNewRouteArgs>[];
      final router = _quickAddRouter(
        Scaffold(
          body: isWeek ? const TaskWeekPage() : TaskTimeBlockPage(date: monday),
        ),
        quickAdds,
        extraRoutes: [
          NamedRouteDef(
            name: TaskDetailRoute.name,
            builder: (_, data) {
              opened.add(data.argsAs<TaskDetailRouteArgs>());
              return const Scaffold(body: Text('时间块详情'));
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(h.wrap(const SizedBox(), router: router));
      await _settle(tester);

      Finder timedBlock(String title) => find.byWidgetPredicate(
        (widget) =>
            widget is TaskTimeBlockItem && widget.item.task.title == title,
      );
      Finder handles(MouseCursor cursor) => find.byWidgetPredicate(
        (widget) => widget is MouseRegion && widget.cursor == cursor,
      );
      final first = timedBlock('学习');
      final second = timedBlock('开会');
      final verticalScroll = find.ancestor(
        of: first,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is SingleChildScrollView &&
              widget.scrollDirection == Axis.vertical,
        ),
      );
      tester
          .widget<SingleChildScrollView>(verticalScroll)
          .controller!
          .jumpTo(
            TaskTimeBlockMetrics.hourHeight * 8,
          );
      await tester.pump();
      final timedHandles = handles(SystemMouseCursors.resizeRow);
      final allDayHandles = handles(SystemMouseCursors.resizeColumn);
      expect(timedHandles, findsNothing);
      expect(allDayHandles, findsNothing);

      if (isWeek) {
        final bar = find.byKey(const ValueKey<(String, Jiffy?)>(('全天', null)));
        await tester.tap(bar);
        await tester.pump();
        expect(opened, isEmpty);
        expect(allDayHandles, findsNWidgets(2));
        await tester.tap(bar);
        await _settle(tester);
        expect(opened.single.taskId, '全天');
        router.pop();
        await _settle(tester);
      }

      await tester.tap(first);
      await tester.pump();
      expect(opened, hasLength(isWeek ? 1 : 0));
      expect(allDayHandles, findsNothing);
      expect(
        find.descendant(of: first, matching: timedHandles),
        findsNWidgets(2),
      );
      await tester.tap(second);
      await tester.pump();
      expect(find.descendant(of: first, matching: timedHandles), findsNothing);
      expect(
        find.descendant(of: second, matching: timedHandles),
        findsNWidgets(2),
      );

      await tester.tapAt(tester.getBottomLeft(second) + const Offset(12, 20));
      await tester.pump();
      expect(timedHandles, findsNothing);
      expect(quickAdds, isEmpty);
      await tester.tap(second);
      await tester.pump();
      await tester.tap(second);
      await _settle(tester);
      expect(opened, hasLength(isWeek ? 2 : 1));
      expect(opened.last.taskId, '开会');
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final isWeek in [false, true]) {
    final view = isWeek ? '周' : '日';
    testWidgets('$view时间块拖到上下边缘时滚动并按预览时刻排期', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final h = _Harness(weekMode: TaskWeekViewMode.timeBlock);
      addTearDown(h.close);
      final monday = _date.startOf(Unit.week);
      final source = _task('拖动排期');
      h.taskStreamForDay = (day) => Stream.value([
        if (day.isSame(monday, unit: Unit.day))
          source.copyWith(
            task: source.task.copyWith(
              isAllDay: false,
              startAt: Value(monday.add(hours: 9)),
              endAt: Value(monday.add(hours: 10)),
            ),
          ),
      ]);
      when(
        () => h.tasks.update(
          task: any(named: 'task'),
          tags: any(named: 'tags'),
        ),
      ).thenAnswer((_) async {});
      await tester.pumpWidget(
        h.wrap(isWeek ? const TaskWeekPage() : TaskTimeBlockPage(date: monday)),
      );
      await _settle(tester);

      final scroll = find.ancestor(
        of: find.byType(TaskTimeBlockGrid),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is SingleChildScrollView &&
              widget.scrollDirection == Axis.vertical,
        ),
      );
      final controller = tester
          .widget<SingleChildScrollView>(scroll)
          .controller!;
      final viewport = tester.getRect(scroll);
      final beforeDown = controller.offset;
      final taskOrigin = tester.getTopLeft(find.byType(TaskTimeBlockItem));
      const anchor = Offset(12, 24);
      final gesture = await tester.startGesture(taskOrigin + anchor);
      await tester.pump(const Duration(milliseconds: 600));

      final targetX = isWeek
          ? tester.getTopLeft(find.byType(TaskTimeBlockDayScope).at(1)).dx +
                anchor.dx
          : taskOrigin.dx + anchor.dx;
      final preview = find.byType(TaskTimeBlockDragIndicator);
      await gesture.moveTo(Offset(targetX, viewport.bottom - 112));
      await tester.pump();
      final firstPreview = tester
          .widget<TaskTimeBlockDragIndicator>(preview)
          .minutes;
      await tester.pump(const Duration(milliseconds: 160));
      expect(controller.offset, greaterThan(beforeDown));
      expect(
        tester.widget<TaskTimeBlockDragIndicator>(preview).minutes,
        greaterThan(firstPreview),
      );

      final beforeUp = controller.offset;
      await gesture.moveTo(Offset(targetX, viewport.center.dy));
      await tester.pump(const Duration(milliseconds: 96));
      expect(controller.offset, beforeUp);

      await gesture.moveTo(Offset(targetX, viewport.top + 30));
      await tester.pump();
      final initialUpperPreview = tester
          .widget<TaskTimeBlockDragIndicator>(preview)
          .minutes;
      await tester.pump(const Duration(milliseconds: 64));
      expect(controller.offset, lessThan(beforeUp));
      final dropMinutes = tester
          .widget<TaskTimeBlockDragIndicator>(preview)
          .minutes;
      expect(dropMinutes, lessThan(initialUpperPreview));

      final beforeDrop = controller.offset;
      await gesture.up();
      await _settle(tester);
      final updated =
          verify(
                () => h.tasks.update(
                  task: captureAny(named: 'task'),
                  tags: any(named: 'tags'),
                ),
              ).captured.single
              as Task;
      final targetDay = isWeek ? monday.add(days: 1) : monday;
      expect(updated.startAt, targetDay.add(minutes: dropMinutes));
      expect(updated.endAt, targetDay.add(minutes: dropMinutes + 60));
      expect(controller.offset, beforeDrop);
      expect(preview, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('周当前时间线与网格对齐，横滑时标签留在时间轴上', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final h = _Harness(weekMode: TaskWeekViewMode.timeBlock);
    addTearDown(h.close);
    await tester.pumpWidget(h.wrap(const TaskWeekPage()));
    await _settle(tester);
    final line = find.byType(TaskTimeBlockCurrentTimeLine);
    expect(line, findsNothing);

    h.weekStates.add(h.week.state.copyWith(date: Jiffy.now()));
    h.rootStates.add(h.root.state.copyWith(showSourcePanel: true));
    await _settle(tester);
    expect(line, findsOneWidget);

    final clock = tester.widget<TaskTimeBlockCurrentTimeLine>(line);
    final parts = clock.label.split(':');
    final minutes = int.parse(parts.first) * 60 + int.parse(parts.last);
    final rect = tester.getRect(line);
    final firstColumn = find.byType(TaskTimeBlockDayScope).first;
    final grid = find.byType(TaskTimeBlockGrid);
    final origin = tester.getTopLeft(grid);
    final firstColumnLeft = tester.getTopLeft(firstColumn).dx;
    final label = find.descendant(of: line, matching: find.text(clock.label));
    final viewport = tester.getRect(find.byType(TaskWeekTimeBlockView));
    expect(
      rect.center.dy,
      closeTo(origin.dy + TaskTimeBlockMetrics.topFromMinutes(minutes), 0.001),
    );
    expect(rect.center.dy, inInclusiveRange(viewport.top, viewport.bottom));
    expect(rect.right, closeTo(viewport.right, 0.001));
    expect(tester.getCenter(label).dx, lessThan(origin.dx));

    await tester.dragFrom(const Offset(200, 420), const Offset(-120, 0));
    await _settle(tester);
    expect(tester.getTopLeft(firstColumn).dx, lessThan(firstColumnLeft));
    expect(tester.getTopLeft(grid), origin);
    expect(tester.getRect(line).left, rect.left);
    expect(tester.getRect(line).right, rect.right);

    h.weekStates.add(h.week.state.copyWith(date: _date));
    await _settle(tester);
    expect(line, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('周时间块对非 PRO 显示整周演示、升级横幅，开通后显示真实任务', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final h = _Harness(weekMode: TaskWeekViewMode.timeBlock);
    addTearDown(h.close);
    final purchases = StreamController<AppPurchasesState>.broadcast();
    addTearDown(purchases.close);
    whenListen(
      h.purchases,
      purchases.stream,
      initialState: const _NonProPurchasesState(),
    );
    final monday = _date.startOf(Unit.week);
    final scheduled = _task('真实排程');
    h
      ..taskData = [_task('收集箱任务')]
      ..taskStreamForDay = (day) => Stream.value([
        if (day.isSame(monday, unit: Unit.day))
          scheduled.copyWith(
            task: scheduled.task.copyWith(
              isAllDay: false,
              startAt: Value(monday.add(hours: 9)),
              endAt: Value(monday.add(hours: 10)),
            ),
          ),
      ]);
    final router = RootStackRouter.build(
      routes: [
        NamedRouteDef(
          name: 'WeekTimeBlockDemoTestRoute',
          path: '/',
          builder: (_, _) => const Scaffold(body: TaskWeekPage()),
        ),
        NamedRouteDef(
          name: AppPurchasesRoute.name,
          builder: (_, _) => const Scaffold(body: Text('PRO 购买页')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(h.wrap(const SizedBox(), router: router));
    await _settle(tester);

    final banner = find.byType(AppDemoBanner);
    final blocks = find.byType(TaskTimeBlockItem);
    final demoItems = tester.widgetList<TaskTimeBlockItem>(blocks).toList();
    expect(banner, findsOneWidget);
    expect(demoItems, hasLength(14));
    expect(demoItems.every((item) => item.isDemo), isTrue);
    expect(
      demoItems.map((item) => item.item.task.id).toSet(),
      hasLength(demoItems.length),
    );
    expect(find.text('真实排程'), findsNothing);
    expect(h.taskRequests, 0);

    final proPage = find.text('PRO 购买页');
    await tester.tap(banner);
    await _settle(tester);
    expect(proPage, findsOneWidget);
    router.pop();
    await _settle(tester);

    h.rootStates.add(h.root.state.copyWith(showSourcePanel: true));
    await _settle(tester);
    final inbox = find.text('收集箱任务');
    final gesture = await tester.startGesture(tester.getCenter(inbox));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(
      tester.getTopLeft(find.byType(TaskTimeBlockDayScope).first) +
          const Offset(25, 10 * 60),
    );
    await tester.pump();
    await gesture.up();
    await _settle(tester);
    expect(proPage, findsOneWidget);
    verifyNever(
      () => h.tasks.update(
        task: any(named: 'task'),
        tags: any(named: 'tags'),
      ),
    );
    router.pop();
    await _settle(tester);
    expect(inbox, findsOneWidget);

    purchases.add(const AppPurchasesState(activeProductId: 'pro'));
    await _settle(tester);
    expect(banner, findsNothing);
    expect(tester.widget<TaskTimeBlockItem>(blocks).isDemo, isFalse);
    expect(find.text('真实排程'), findsOneWidget);
    expect(h.taskRequests, 7);
    await tester.pumpWidget(const SizedBox());
  });

  for (final mode in [TaskWeekViewMode.grid, TaskWeekViewMode.list]) {
    testWidgets('周$mode：重点总结独立更新，保留任务网格和订阅；切周仍更新日期', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final h = _Harness(weekMode: mode);
      addTearDown(h.close);
      await tester.pumpWidget(h.wrap(const TaskWeekPage()));
      await _settle(tester);
      final cells = mode == TaskWeekViewMode.grid
          ? find.byType(TaskWeekCell)
          : find.byType(TaskWeekListDayGroup);
      expect(cells, findsWidgets);
      final before = tester.widgetList(cells).toList();
      final requests = h.taskRequests;
      h.weekStates.add(h.week.state.copyWith(focusNote: () => _note('周重点二')));
      await _settle(tester);
      expect(find.text('周重点二'), findsOneWidget);
      expect(tester.widgetList(cells).toList(), orderedEquals(before));
      expect(h.taskRequests, requests);
      h.weekStates.add(
        h.week.state.copyWith(summaryNote: () => _note('周总结一')),
      );
      await _settle(tester);
      expect(find.text('周重点二'), findsOneWidget);
      h.rootStates.add(
        h.root.state.copyWith(
          tabFocusNoteTypes: const {RootTaskTab.week: NoteType.weeklySummary},
        ),
      );
      await _settle(tester);
      expect(find.text('周总结一'), findsOneWidget);
      h.weekStates.add(h.week.state.copyWith(isCalendarExpanded: true));
      await _settle(tester);
      expect(find.byType(TaskWeekCalendarView), findsOneWidget);
      expect(h.taskRequests, requests);
      h.weekStates.add(h.week.state.copyWith(date: _date.add(weeks: 1)));
      await _settle(tester);
      final days = mode == TaskWeekViewMode.grid
          ? tester.widgetList<TaskWeekCell>(cells).map((cell) => cell.day!)
          : tester
                .widgetList<TaskWeekListDayGroup>(cells)
                .map((cell) => cell.day);
      expect(
        days.every(
          (day) => !day.isBefore(_date.add(weeks: 1).startOf(Unit.week)),
        ),
        isTrue,
      );
      expect(h.taskRequests, greaterThan(requests));
      // 标题和实际持有的查询日期必须同步，防止只更新日期头却保留旧周订阅。
      expect(
        _taskBlocs(tester).every(
          (bloc) =>
              bloc.state.date!.isSame(_date.add(weeks: 1), unit: Unit.week),
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('月视图：笔记独立更新且可隐藏，日期网格保留，切月和日历仍更新', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _Harness();
    addTearDown(h.close);
    await tester.pumpWidget(h.wrap(const TaskMonthPage()));
    await _settle(tester);
    final cells = find.byType(TaskMonthCell);
    expect(cells, findsNWidgets(31));
    final before = tester.widgetList(cells).toList();
    final requests = h.taskRequests;
    h.monthStates.add(h.month.state.copyWith(focusNote: () => _note('月重点二')));
    await _settle(tester);
    expect(find.text('月重点二'), findsOneWidget);
    expect(tester.widgetList(cells).toList(), orderedEquals(before));
    expect(h.taskRequests, requests);
    h.monthStates.add(h.month.state.copyWith(summaryNote: () => _note('月总结一')));
    await _settle(tester);
    h.rootStates.add(
      h.root.state.copyWith(
        tabFocusNoteTypes: const {RootTaskTab.month: NoteType.monthlySummary},
      ),
    );
    await _settle(tester);
    expect(find.text('月总结一'), findsOneWidget);
    h.rootStates.add(h.root.state.copyWith(tabFocusNoteTypes: const {}));
    await _settle(tester);
    expect(find.byType(TaskFocusView), findsNothing);
    h.monthStates.add(h.month.state.copyWith(summaryNote: () => _note('月总结二')));
    await _settle(tester);
    h.rootStates.add(
      h.root.state.copyWith(
        tabFocusNoteTypes: const {RootTaskTab.month: NoteType.monthlySummary},
      ),
    );
    await _settle(tester);
    expect(find.text('月总结二'), findsOneWidget);
    h.monthStates.add(h.month.state.copyWith(isCalendarExpanded: true));
    await _settle(tester);
    expect(find.byType(TaskMonthCalendarView), findsOneWidget);
    expect(h.taskRequests, requests);
    final next = _date.add(months: 1);
    h.monthStates.add(h.month.state.copyWith(date: next, weeks: _weeks(next)));
    await _settle(tester);
    expect(cells, findsNWidgets(30));
    expect(
      tester
          .widgetList<TaskMonthCell>(cells)
          .every((cell) => cell.day.month == 11),
      isTrue,
    );
    expect(h.taskRequests, greaterThan(requests));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final layout in ['week_grid', 'week_list', 'month']) {
    testWidgets('$layout：局部重建后标签与完成筛选仍走原任务订阅', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final h = _Harness(
        weekMode: layout == 'week_list'
            ? TaskWeekViewMode.list
            : TaskWeekViewMode.grid,
      )..taskData = [_task('tagged', tagged: true), _task('plain')];
      addTearDown(h.close);
      await tester.pumpWidget(
        h.wrap(
          layout == 'month' ? const TaskMonthPage() : const TaskWeekPage(),
        ),
      );
      await _settle(tester);
      final blocs = _taskBlocs(tester);
      expect(blocs, isNotEmpty);
      expect(blocs.every((bloc) => bloc.state.tasks.length == 2), isTrue);
      final requests = h.taskRequests;
      h.rootStates.add(h.root.state.copyWith(selectedTagIds: {'work'}));
      await _settle(tester);
      expect(_taskBlocs(tester), orderedEquals(blocs));
      expect(
        blocs.every(
          (bloc) => bloc.state.tasks.map((task) => task.id).join() == 'tagged',
        ),
        isTrue,
      );
      expect(h.taskRequests, greaterThan(requests));
      h.rootStates.add(h.root.state.copyWith(showCompleted: false));
      await _settle(tester);
      expect(blocs.every((bloc) => bloc.state.isCompleted == false), isTrue);
      h.rootStates.add(h.root.state.copyWith(selectedTagIds: {}));
      await _settle(tester);
      expect(blocs.every((bloc) => bloc.state.tasks.length == 2), isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final layout in ['week_grid', 'week_list', 'month']) {
    testWidgets('$layout：快速切日期后旧流迟到不会覆盖新日期，返回时重新加载', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final h = _Harness(
        weekMode: layout == 'week_list'
            ? TaskWeekViewMode.list
            : TaskWeekViewMode.grid,
      );
      final feeds = <_DayFeed>[];
      h.taskStreamForDay = (day) {
        final feed = _DayFeed(day);
        feeds.add(feed);
        return feed.controller.stream;
      };
      addTearDown(h.close);
      addTearDown(() async {
        for (final feed in feeds) {
          await feed.controller.close();
        }
      });
      await tester.pumpWidget(
        h.wrap(
          layout == 'month' ? const TaskMonthPage() : const TaskWeekPage(),
        ),
      );
      await _settle(tester);
      final oldBlocs = _taskBlocs(tester);
      final firstFeeds = feeds.toList();
      void select(Jiffy date) {
        if (layout == 'month') {
          h.monthStates.add(
            h.month.state.copyWith(date: date, weeks: _weeks(date)),
          );
        } else {
          h.weekStates.add(h.week.state.copyWith(date: date));
        }
      }

      select(layout == 'month' ? _date.add(months: 1) : _date.add(weeks: 1));
      await _settle(tester);
      final secondFeeds = feeds.where((feed) => !feed.cancelled).toList();
      select(layout == 'month' ? _date.add(months: 2) : _date.add(weeks: 2));
      await _settle(tester);
      await tester.runAsync(pumpEventQueue);
      expect(
        oldBlocs.every((bloc) => bloc.isClosed),
        isTrue,
        reason:
            '旧 Bloc: ${oldBlocs.map((b) => (b.state.date, b.isClosed))}; '
            '当前: ${_taskBlocs(tester).map((b) => b.state.date)}; '
            '流: ${feeds.map((f) => (f.day, f.cancelled))}',
      );
      expect(
        [...firstFeeds, ...secondFeeds].every((feed) => feed.cancelled),
        isTrue,
      );
      final currentBlocs = _taskBlocs(tester);
      for (final feed in feeds.where((feed) => !feed.cancelled)) {
        feed.controller.add([_task('current_${feed.day.dateKey}')]);
      }
      // 模拟旧查询已在执行、页面切换后才返回结果。
      for (final feed in [...firstFeeds, ...secondFeeds]) {
        feed.controller.add([_task('late_old')]);
      }
      await _settle(tester);
      for (final bloc in currentBlocs) {
        expect(
          bloc.state.tasks.single.id,
          'current_${bloc.state.date!.dateKey}',
        );
      }
      select(_date);
      await _settle(tester);
      await tester.runAsync(pumpEventQueue);
      expect(currentBlocs.every((bloc) => bloc.isClosed), isTrue);
      for (final feed in feeds.where((feed) => !feed.cancelled)) {
        feed.controller.add([_task('return_${feed.day.dateKey}')]);
      }
      await _settle(tester);
      for (final bloc in _taskBlocs(tester)) {
        expect(
          bloc.state.tasks.single.id,
          'return_${bloc.state.date!.dateKey}',
        );
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final mode in [TaskWeekViewMode.grid, TaskWeekViewMode.list]) {
    testWidgets('周$mode：同周重新选日保留任务 Bloc，清空笔记与切总结立即生效', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final h = _Harness(weekMode: mode);
      addTearDown(h.close);
      await tester.pumpWidget(h.wrap(const TaskWeekPage()));
      await _settle(tester);
      final before = _taskBlocs(tester);
      final requests = h.taskRequests;
      h.weekStates.add(h.week.state.copyWith(date: _date.add(days: 1)));
      await _settle(tester);
      expect(_taskBlocs(tester), orderedEquals(before));
      expect(h.taskRequests, requests);
      h.weekStates.add(h.week.state.copyWith(focusNote: () => null));
      await _settle(tester);
      expect(find.text('周重点一'), findsNothing);
      h.weekStates.add(h.week.state.copyWith(summaryNote: () => _note('最新总结')));
      await _settle(tester);
      h.rootStates.add(
        h.root.state.copyWith(
          tabFocusNoteTypes: const {RootTaskTab.week: NoteType.weeklySummary},
        ),
      );
      await _settle(tester);
      expect(find.text('最新总结'), findsOneWidget);
      if (mode == TaskWeekViewMode.grid) {
        expect(
          tester.widget<TaskWeekFocusCell>(find.byType(TaskWeekFocusCell)).note,
          _note('最新总结'),
        );
      } else {
        expect(
          tester.widget<TaskFocusView>(find.byType(TaskFocusView)).note,
          _note('最新总结'),
        );
      }
      expect(h.taskRequests, requests);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final layout in ['week_grid', 'week_list', 'month']) {
    testWidgets('$layout：未就绪卡片不接收拖入，旧回调不打开错误周期，空笔记使用所选日期', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final h = _Harness(
        weekMode: layout == 'week_list'
            ? TaskWeekViewMode.list
            : TaskWeekViewMode.grid,
      );
      addTearDown(h.close);
      final opened = <NoteNewTypeRouteArgs>[];
      final router = RootStackRouter.build(
        routes: [
          NamedRouteDef(
            name: 'SafetyRoot',
            path: '/',
            builder: (_, _) => Scaffold(
              body: layout == 'month'
                  ? const TaskMonthPage()
                  : const TaskWeekPage(),
            ),
          ),
          NamedRouteDef(
            name: NoteNewTypeRoute.name,
            builder: (_, data) {
              opened.add(data.argsAs<NoteNewTypeRouteArgs>());
              return const SizedBox();
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(h.wrap(const SizedBox(), router: router));
      await _settle(tester);
      final card = find.byType(
        layout == 'week_grid' ? TaskWeekFocusCell : TaskFocusView,
      );
      VoidCallback callback() => layout == 'week_grid'
          ? tester.widget<TaskWeekFocusCell>(card).onTap!
          : tester.widget<TaskFocusView>(card).onTap;
      final oldTap = callback();
      final next = _date.add(months: 2);
      if (layout == 'month') {
        h.monthStates.add(
          h.month.state.copyWith(
            date: next,
            weeks: _weeks(next),
            focusNote: () => null,
            isFocusNoteReady: false,
            isSummaryNoteReady: false,
          ),
        );
      } else {
        h.weekStates.add(
          h.week.state.copyWith(
            date: next,
            focusNote: () => null,
            isFocusNoteReady: false,
            isSummaryNoteReady: false,
          ),
        );
      }
      await _settle(tester);
      final drag = tester.widget<TaskDragTarget>(
        find.descendant(of: card, matching: find.byType(TaskDragTarget)).first,
      );
      expect(drag.onAccept, isNull);
      oldTap();
      callback()();
      await _settle(tester);
      expect(opened, isEmpty);
      if (layout == 'month') {
        h.monthStates.add(h.month.state.copyWith(isFocusNoteReady: true));
      } else {
        h.weekStates.add(h.week.state.copyWith(isFocusNoteReady: true));
      }
      await _settle(tester);
      oldTap();
      await _settle(tester);
      expect(opened, isEmpty);
      callback()();
      await _settle(tester);
      expect(opened, hasLength(1));
      expect(opened.single.initialNote, isNull);
      final type = layout == 'month'
          ? NoteType.monthlyFocus
          : NoteType.weeklyFocus;
      expect(
        opened.single.focusAt,
        PeriodNoteTarget(date: next, type: type).focusAt,
      );
      await tester.pumpWidget(const SizedBox());
      oldTap();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('编辑器输入框等待当前笔记就绪后再显示和编辑，保存中禁止继续改动', (tester) async {
    final h = _Harness();
    addTearDown(h.close);
    final feed = StreamController<Note?>();
    final saved = Completer<Note>();
    when(() => h.notes.getNoteByFocusAt(any(), type: any(named: 'type')))
        .thenAnswer((_) => feed.stream);
    when(
      () => h.notes.savePeriodNote(
        target: any(named: 'target'),
        title: any(named: 'title'),
        content: any(named: 'content'),
      ),
    ).thenAnswer((_) => saved.future);
    final cubit = NoteTypeNewCubit(
      notesRepository: h.notes,
      l10n: await AppLocalizations.delegate.load(const Locale('en')),
      focusAt: _date,
      type: NoteType.monthlyFocus,
    );
    addTearDown(() async {
      await cubit.close();
      await feed.close();
    });
    final loading = cubit.onRequested();
    await tester.pumpWidget(
      h.wrap(
        BlocProvider.value(value: cubit, child: const NoteNewTypeTextfield()),
      ),
    );
    await _settle(tester);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    feed.add(_note('月重点一'));
    await loading;
    await _settle(tester);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '月重点一',
    );
    await tester.enterText(find.byType(TextField), '本次编辑');
    final saving = cubit.onSave();
    await _settle(tester);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(cubit.state.content, '本次编辑');
    saved.complete(_note('月重点一'));
    await saving;
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('周八宫格横竖屏布局有界、分隔线与单元格等高', (tester) async {
    final h = _Harness();
    addTearDown(h.close);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(800, 1200);
    await tester.pumpWidget(h.wrap(const TaskWeekPage()));
    await _settle(tester);
    expect(find.byType(TaskWeekCell), findsNWidgets(7));
    expect(find.byType(IntrinsicHeight), findsNothing);
    final heights = tester.widgetList<VerticalDivider>(
      find.byType(VerticalDivider),
    );
    expect(heights, hasLength(4));
    final cellHeight = tester.getSize(find.byType(TaskWeekCell).first).height;
    for (final divider in find.byType(VerticalDivider).evaluate()) {
      expect(tester.getSize(find.byWidget(divider.widget)).height, cellHeight);
    }
    for (final size in [
      const Size(1200, 800),
      const Size(466, 678),
      const Size(678, 466),
    ]) {
      tester.view.physicalSize = size;
      await _settle(tester);
      expect(find.byType(TaskWeekCell), findsNWidgets(7));
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('真实任务页在天周月切换时保持 ScaffoldState，抽屉仍可打开', (tester) async {
    final h = _Harness();
    addTearDown(h.close);
    final router = RootStackRouter.build(
      routes: [
        NamedRouteDef(
          name: RootTaskRoute.name,
          path: '/',
          builder: (_, _) => const RootTaskPage(),
          children: [
            for (final name in [
              TaskInboxRoute.name,
              TaskOverdueRoute.name,
              TaskTodayRoute.name,
              TaskWeekRoute.name,
              TaskMonthRoute.name,
            ])
              NamedRouteDef(
                name: name,
                initial: name == TaskTodayRoute.name,
                builder: (_, _) => Center(child: Text(name)),
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(h.wrap(const SizedBox(), router: router));
    await _settle(tester);
    final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold));
    final tabs = AutoTabsRouter.of(
      tester.element(find.text(TaskTodayRoute.name)),
    );
    for (final tab in [RootTaskTab.week, RootTaskTab.month, RootTaskTab.day]) {
      tabs.setActiveIndex(tab.index);
      await _settle(tester);
      expect(
        tester.state<ScaffoldState>(find.byType(Scaffold)),
        same(scaffold),
      );
    }
    await tester.tap(find.byType(CupertinoButton).first);
    await _settle(tester);
    expect(scaffold.isDrawerOpen, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
