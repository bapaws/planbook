import 'package:app_hub/app_hub.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/app/links/widget_deep_link.dart';
import 'package:flutter_planbook/app/view/app_calendar_view.dart';
import 'package:flutter_planbook/core/view/app_scaffold.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/root/task/bloc/root_task_bloc.dart';
import 'package:flutter_planbook/root/task/model/root_task_tab.dart';
import 'package:flutter_planbook/root/task/view/root_task_drawer.dart';
import 'package:flutter_planbook/root/task/view/root_task_month_title_view.dart';
import 'package:flutter_planbook/root/task/view/root_task_week_title_view.dart';
import 'package:flutter_planbook/root/task/view/task_view_share_card.dart';
import 'package:flutter_planbook/task/month/bloc/task_month_bloc.dart';
import 'package:flutter_planbook/task/today/bloc/task_today_bloc.dart';
import 'package:flutter_planbook/task/week/bloc/task_week_bloc.dart';
import 'package:flutter_planbook/task/week/model/task_week_view_mode.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:planbook_core/data/page_status.dart';
import 'package:planbook_repository/planbook_repository.dart';
import 'package:pull_down_button/pull_down_button.dart';

@RoutePage()
class RootTaskPage extends StatelessWidget {
  const RootTaskPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => TaskWeekBloc(
            notesRepository: context.read(),
            l10n: l10n,
          )..add(TaskWeekDateSelected(date: Jiffy.now())),
        ),
        BlocProvider(
          create: (context) => TaskMonthBloc(
            notesRepository: context.read(),
            l10n: l10n,
          )..add(TaskMonthDateSelected(date: Jiffy.now())),
        ),
      ],
      child: BlocListener<RootTaskBloc, RootTaskState>(
        listenWhen: (previous, current) => previous.status != current.status,
        listener: (context, state) {
          if (state.status == PageStatus.loading) {
            EasyLoading.show(maskType: EasyLoadingMaskType.clear);
          } else if (EasyLoading.isShow) {
            EasyLoading.dismiss();
          }
        },
        child: AutoTabsRouter.tabBar(
          routes: const [
            TaskInboxRoute(),
            TaskOverdueRoute(),
            TaskTodayRoute(),
            TaskWeekRoute(),
            TaskMonthRoute(),
          ],
          builder: (context, child, controller) => _WidgetOpenTaskBinder(
            child: _RootTaskPage(child: child),
          ),
        ),
      ),
    );
  }
}

class _WidgetOpenTaskBinder extends StatefulWidget {
  const _WidgetOpenTaskBinder({required this.child});

  final Widget child;

  @override
  State<_WidgetOpenTaskBinder> createState() => _WidgetOpenTaskBinderState();
}

class _WidgetOpenTaskBinderState extends State<_WidgetOpenTaskBinder> {
  @override
  void initState() {
    super.initState();
    WidgetDeepLink.bindOpenTask(_onOpenTask);
  }

  @override
  void dispose() {
    WidgetDeepLink.unbindOpenTask(_onOpenTask);
    super.dispose();
  }

  void _onOpenTask(WidgetOpenTaskRequest request) {
    if (!mounted) return;
    context.tabsRouter.setActiveIndex(request.tab.index);
    final date = request.date;
    if (request.tab == RootTaskTab.day && date != null) {
      final isCompleted = context.read<RootTaskBloc>().isCompleted;
      context.read<TaskTodayBloc>().add(
        TaskTodayDateSelected(date: date, isCompleted: isCompleted),
      );
    }
    if (request.tab == RootTaskTab.week) {
      if (date != null) {
        context.read<TaskWeekBloc>().add(TaskWeekDateSelected(date: date));
      }
      final weekViewMode = request.weekViewMode;
      if (weekViewMode != null) {
        context.read<RootTaskBloc>().add(
          RootTaskWeekViewModeChanged(weekViewMode: weekViewMode),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _RootTaskPage extends StatefulWidget {
  const _RootTaskPage({required this.child});

  final Widget child;

  @override
  State<_RootTaskPage> createState() => _RootTaskPageState();
}

class _RootTaskPageState extends State<_RootTaskPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey _taskViewKey = GlobalKey();
  final GlobalKey _menuButtonKey = GlobalKey();
  bool _isSharing = false;

  Future<void> _shareView(RootTaskTab tab) async {
    if (!mounted || _isSharing) return;
    _isSharing = true;
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || context.tabsRouter.activeIndex != tab.index) return;

      final boundary = _taskViewKey.currentContext?.findRenderObject();
      final menuButton = _menuButtonKey.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary ||
          !boundary.hasSize ||
          boundary.size.isEmpty ||
          menuButton is! RenderBox ||
          !menuButton.hasSize) {
        throw StateError('任务视图还未绘制');
      }

      final origin = menuButton.localToGlobal(Offset.zero) & menuButton.size;
      final (title, date) = _shareTitle(tab);
      final png = await renderTaskViewShareCard(
        boundary: boundary,
        title: title,
        theme: Theme.of(context),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      );
      if (!mounted || context.tabsRouter.activeIndex != tab.index) return;

      await shareTaskViewCard(
        png: png,
        name: 'planbook-${tab.name}-${date.format(pattern: 'yyyy-MM-dd')}.png',
        title: title,
        origin: origin,
      );
    } on Object catch (error, stackTrace) {
      debugPrint('任务视图分享失败：$error\n$stackTrace');
      if (mounted) {
        await EasyLoading.showError(context.l10n.taskViewShareFailed);
      }
    } finally {
      _isSharing = false;
    }
  }

  (String, Jiffy) _shareTitle(RootTaskTab tab) {
    final dates = MaterialLocalizations.of(context);
    switch (tab) {
      case RootTaskTab.day:
        final date = context.read<TaskTodayBloc>().state.date;
        return (dates.formatFullDate(date.dateTime), date);
      case RootTaskTab.week:
        final days = context.read<TaskWeekBloc>().state.weekDays;
        final start = days.first;
        final end = days.last;
        return (
          '${dates.formatCompactDate(start.dateTime)} – '
              '${dates.formatCompactDate(end.dateTime)}',
          start,
        );
      case RootTaskTab.month:
        final date = context.read<TaskMonthBloc>().state.date;
        return (dates.formatMonthYear(date.dateTime), date);
      case RootTaskTab.inbox:
      case RootTaskTab.overdue:
        throw StateError('此任务视图没有日期');
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeIndex = context.tabsRouter.activeIndex;
    final tab = RootTaskTab.values[activeIndex];
    return AppScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const RootTaskDrawer(),
      drawerEdgeDragWidth: 72,
      backgroundColor: Colors.transparent,
      showBackground: false,
      appBar: DuoPageBar(
        forceMaterialTransparency: true,
        leading: DuoPageIconButton(
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          label: MaterialLocalizations.of(context).openAppDrawerTooltip,
          icon: const FaIcon(FontAwesomeIcons.bars),
        ),
        automaticallyImplyLeading: false,
        titleSpacing: 0,
        title: AnimatedSwitcher(
          duration: Durations.medium1,
          child: switch (tab) {
            RootTaskTab.day => BlocBuilder<TaskTodayBloc, TaskTodayState>(
              builder: (context, state) {
                return AppCalendarDateView(
                  date: state.date,
                  calendarFormat: state.calendarFormat,
                  onDateSelected: (date) {
                    final isCompleted =
                        context.read<RootTaskBloc>().state.showCompleted
                        ? null
                        : false;
                    context.read<TaskTodayBloc>().add(
                      TaskTodayDateSelected(
                        date: date,
                        isCompleted: isCompleted,
                      ),
                    );
                  },
                  onCalendarFormatChanged: (calendarFormat) {
                    context.read<TaskTodayBloc>().add(
                      TaskTodayCalendarFormatChanged(
                        calendarFormat: calendarFormat,
                      ),
                    );
                  },
                );
              },
            ),
            RootTaskTab.inbox => Text(context.l10n.inbox),
            RootTaskTab.overdue => Text(context.l10n.overdue),
            RootTaskTab.week => const RootTaskWeekTitleView(),
            RootTaskTab.month => const RootTaskMonthTitleView(),
          },
        ),
        actions: [
          const AppHubNoticeAppBarAction(),
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size.square(kMinInteractiveDimension),
            onPressed: () => context.router.push(const SearchRoute()),
            child: const FaIcon(FontAwesomeIcons.magnifyingGlass, size: 18),
          ),
          _buildViewTypeSwitcher(context, tab),
          PullDownButton(
            itemBuilder: (context) {
              final activeIndex = context.tabsRouter.activeIndex;
              final tab = RootTaskTab.values[activeIndex];
              final bloc = context.read<RootTaskBloc>();
              final theme = Theme.of(context);
              return [
                if (tab == RootTaskTab.inbox || tab == RootTaskTab.overdue) ...[
                  PullDownMenuTitle(title: Text(context.l10n.selectViewType)),
                  PullDownMenuItem.selectable(
                    icon: FontAwesomeIcons.list.data,
                    iconColor: theme.colorScheme.primary,
                    title: context.l10n.list,
                    selected: bloc.state.dayViewType == RootTaskViewType.list,
                    onTap: () => context.read<RootTaskBloc>().add(
                      const RootTaskDayViewTypeChanged(
                        dayViewType: RootTaskViewType.list,
                      ),
                    ),
                  ),
                  PullDownMenuItem.selectable(
                    icon: FontAwesomeIcons.solidFlag.data,
                    iconColor: theme.colorScheme.primary,
                    title: context.l10n.quadrant,
                    selected:
                        bloc.state.dayViewType == RootTaskViewType.priority,
                    onTap: () => context.read<RootTaskBloc>().add(
                      const RootTaskDayViewTypeChanged(
                        dayViewType: RootTaskViewType.priority,
                      ),
                    ),
                  ),
                ],
                if (tab == RootTaskTab.inbox || tab == RootTaskTab.overdue)
                  const PullDownMenuDivider.large(),
                if (tab == RootTaskTab.month ||
                    (tab == RootTaskTab.day &&
                        bloc.state.dayViewType == RootTaskViewType.timeBlock) ||
                    (tab == RootTaskTab.week &&
                        bloc.state.weekViewMode ==
                            TaskWeekViewMode.timeBlock)) ...[
                  PullDownMenuTitle(title: Text(context.l10n.taskColor)),
                  PullDownMenuItem.selectable(
                    icon: FontAwesomeIcons.tableCellsLarge.data,
                    iconColor: theme.colorScheme.primary,
                    title: context.l10n.quadrant,
                    selected: !bloc.state.useTagColors,
                    onTap: () => bloc.add(
                      const RootTaskColorChanged(useTagColors: false),
                    ),
                  ),
                  PullDownMenuItem.selectable(
                    icon: FontAwesomeIcons.tags.data,
                    iconColor: theme.colorScheme.primary,
                    title: context.l10n.tag,
                    selected: bloc.state.useTagColors,
                    onTap: () => bloc.add(
                      const RootTaskColorChanged(useTagColors: true),
                    ),
                  ),
                  const PullDownMenuDivider.large(),
                ],
                PullDownMenuTitle(title: Text(context.l10n.showAndHide)),
                if (tab != RootTaskTab.overdue)
                  PullDownMenuItem(
                    icon: FontAwesomeIcons.solidCircleCheck.data,
                    iconColor: theme.colorScheme.primary,
                    title: bloc.state.showCompleted
                        ? context.l10n.hideCompleted
                        : context.l10n.showCompleted,
                    onTap: () => context.read<RootTaskBloc>().add(
                      const RootTaskShowCompletedChanged(),
                    ),
                  ),
                if (tab == RootTaskTab.day || tab == RootTaskTab.month) ...[
                  PullDownMenuItem(
                    icon: FontAwesomeIcons.arrowsToDot.data,
                    iconColor: theme.colorScheme.primary,
                    title: bloc.state.tabFocusNoteTypes[tab] == null
                        ? context.l10n.showFocusNote
                        : context.l10n.hideFocusNote,
                    onTap: () {
                      final noteType = bloc.state.tabFocusNoteTypes[tab];
                      context.read<RootTaskBloc>().add(
                        RootTaskTabFocusNoteTypeChanged(
                          tab: tab,
                          noteType: noteType == null
                              ? switch (tab) {
                                  RootTaskTab.day => NoteType.dailyFocus,
                                  RootTaskTab.week => NoteType.weeklyFocus,
                                  RootTaskTab.month => NoteType.monthlyFocus,
                                  _ => throw UnimplementedError(),
                                }
                              : null,
                        ),
                      );
                    },
                  ),
                ],
                if (tab == RootTaskTab.day ||
                    tab == RootTaskTab.week ||
                    tab == RootTaskTab.overdue)
                  PullDownMenuItem(
                    icon: FontAwesomeIcons.tableColumns.data,
                    iconColor: theme.colorScheme.primary,
                    title: bloc.state.showSourcePanel
                        ? context.l10n.hideSourcePanel
                        : context.l10n.showSourcePanel,
                    onTap: () => context.read<RootTaskBloc>().add(
                      const RootTaskSourcePanelVisibilityChanged(),
                    ),
                  ),
                const PullDownMenuDivider.large(),
                if (tab == RootTaskTab.day ||
                    tab == RootTaskTab.week ||
                    tab == RootTaskTab.month)
                  PullDownMenuItem(
                    icon: CupertinoIcons.share,
                    iconColor: theme.colorScheme.primary,
                    title: context.l10n.share,
                    onTap: _isSharing ? null : () => _shareView(tab),
                  ),
                PullDownMenuItem(
                  icon: FontAwesomeIcons.arrowsRotate.data,
                  iconColor: theme.colorScheme.primary,
                  title: context.l10n.refresh,
                  onTap: () {
                    context.read<RootTaskBloc>().add(
                      const RootTaskRefreshRequested(),
                    );
                  },
                ),
              ];
            },
            buttonBuilder: (context, showMenu) => CupertinoButton(
              key: _menuButtonKey,
              padding: EdgeInsets.zero,
              minimumSize: const Size.square(kMinInteractiveDimension),
              onPressed: showMenu,
              child: const FaIcon(FontAwesomeIcons.ellipsis, size: 18),
            ),
          ),
        ],
      ),
      body: RepaintBoundary(key: _taskViewKey, child: widget.child),
    );
  }

  Widget _buildViewTypeSwitcher(BuildContext context, RootTaskTab tab) {
    final theme = Theme.of(context);
    return switch (tab) {
      RootTaskTab.day =>
        BlocSelector<RootTaskBloc, RootTaskState, RootTaskViewType>(
          selector: (state) => state.dayViewType,
          builder: (context, dayViewType) => PullDownButton(
            itemBuilder: (context) => [
              PullDownMenuTitle(title: Text(context.l10n.selectViewType)),
              PullDownMenuItem.selectable(
                icon: FontAwesomeIcons.hashtag.data,
                iconColor: theme.colorScheme.primary,
                title: context.l10n.tagList,
                selected: dayViewType == RootTaskViewType.list,
                onTap: () => context.read<RootTaskBloc>().add(
                  const RootTaskDayViewTypeChanged(
                    dayViewType: RootTaskViewType.list,
                  ),
                ),
              ),
              PullDownMenuItem.selectable(
                icon: FontAwesomeIcons.solidFlag.data,
                iconColor: theme.colorScheme.primary,
                title: context.l10n.quadrant,
                selected: dayViewType == RootTaskViewType.priority,
                onTap: () => context.read<RootTaskBloc>().add(
                  const RootTaskDayViewTypeChanged(
                    dayViewType: RootTaskViewType.priority,
                  ),
                ),
              ),
              PullDownMenuItem.selectable(
                icon: FontAwesomeIcons.tableList.data,
                iconColor: theme.colorScheme.primary,
                title: context.l10n.timeBlock,
                selected: dayViewType == RootTaskViewType.timeBlock,
                onTap: () => context.read<RootTaskBloc>().add(
                  const RootTaskDayViewTypeChanged(
                    dayViewType: RootTaskViewType.timeBlock,
                  ),
                ),
              ),
            ],
            buttonBuilder: (context, showMenu) => CupertinoButton(
              padding: EdgeInsets.zero,
              onLongPress: showMenu,
              minimumSize: const Size.square(kMinInteractiveDimension),
              onPressed: () {
                final next = switch (dayViewType) {
                  RootTaskViewType.list => RootTaskViewType.priority,
                  RootTaskViewType.priority => RootTaskViewType.timeBlock,
                  RootTaskViewType.timeBlock => RootTaskViewType.list,
                };
                context.read<RootTaskBloc>().add(
                  RootTaskDayViewTypeChanged(dayViewType: next),
                );
              },
              child: FaIcon(
                switch (dayViewType) {
                  RootTaskViewType.list => FontAwesomeIcons.hashtag,
                  RootTaskViewType.priority => FontAwesomeIcons.solidFlag,
                  RootTaskViewType.timeBlock => FontAwesomeIcons.tableList,
                },
                size: 18,
              ),
            ),
          ),
        ),
      RootTaskTab.week =>
        BlocSelector<RootTaskBloc, RootTaskState, TaskWeekViewMode>(
          selector: (state) => state.weekViewMode,
          builder: (context, viewMode) => PullDownButton(
            itemBuilder: (context) => [
              PullDownMenuTitle(title: Text(context.l10n.selectViewType)),
              PullDownMenuItem.selectable(
                icon: FontAwesomeIcons.gripVertical.data,
                iconColor: theme.colorScheme.primary,
                title: context.l10n.octant,
                selected: viewMode == TaskWeekViewMode.grid,
                onTap: () => context.read<RootTaskBloc>().add(
                  const RootTaskWeekViewModeChanged(
                    weekViewMode: TaskWeekViewMode.grid,
                  ),
                ),
              ),
              PullDownMenuItem.selectable(
                icon: FontAwesomeIcons.list.data,
                iconColor: theme.colorScheme.primary,
                title: context.l10n.list,
                selected: viewMode == TaskWeekViewMode.list,
                onTap: () => context.read<RootTaskBloc>().add(
                  const RootTaskWeekViewModeChanged(
                    weekViewMode: TaskWeekViewMode.list,
                  ),
                ),
              ),
              PullDownMenuItem.selectable(
                icon: FontAwesomeIcons.tableList.data,
                iconColor: theme.colorScheme.primary,
                title: context.l10n.timeBlock,
                selected: viewMode == TaskWeekViewMode.timeBlock,
                onTap: () => context.read<RootTaskBloc>().add(
                  const RootTaskWeekViewModeChanged(
                    weekViewMode: TaskWeekViewMode.timeBlock,
                  ),
                ),
              ),
            ],
            buttonBuilder: (context, showMenu) => CupertinoButton(
              padding: EdgeInsets.zero,
              onLongPress: showMenu,
              minimumSize: const Size.square(kMinInteractiveDimension),
              onPressed: () => context.read<RootTaskBloc>().add(
                const RootTaskWeekViewModeChanged(),
              ),
              child: FaIcon(
                switch (viewMode) {
                  TaskWeekViewMode.grid => FontAwesomeIcons.gripVertical,
                  TaskWeekViewMode.list => FontAwesomeIcons.list,
                  TaskWeekViewMode.timeBlock => FontAwesomeIcons.tableList,
                },
                size: 18,
              ),
            ),
          ),
        ),
      _ => const SizedBox.shrink(),
    };
  }

  // Widget _buildBody(BuildContext context) {
  //   return BlocBuilder<RootTaskBloc, RootTaskState>(
  //     buildWhen: (previous, current) =>
  //         previous.tab != current.tab || previous.tag != current.tag,
  //     builder: (context, state) => AnimatedSwitcher(
  //       duration: Durations.medium1,
  //       child: switch (state.tab) {
  //         RootTaskTab.day => const TaskTodayPage(),
  //         RootTaskTab.inbox => const TaskInboxPage(),
  //         RootTaskTab.overdue => const TaskOverduePage(),
  //         RootTaskTab.week => const TaskWeekPage(),
  //         RootTaskTab.month => const TaskMonthPage(),
  //         RootTaskTab.tag => TaskTagPage(
  //           key: ValueKey(state.tag!.id),
  //           tag: state.tag!,
  //         ),
  //       },
  //     ),
  //   );
  // }
}
