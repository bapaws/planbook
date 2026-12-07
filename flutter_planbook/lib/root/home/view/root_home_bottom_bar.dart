import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/app/purchases/bloc/app_purchases_bloc.dart';
import 'package:flutter_planbook/discover/bookshelf/model/notebook_kind.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/root/discover/bloc/root_discover_bloc.dart';
import 'package:flutter_planbook/root/task/model/root_task_tab.dart';
import 'package:flutter_planbook/task/today/bloc/task_today_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:planbook_repository/planbook_repository.dart';

const double kRootBottomBarHeight = kToolbarHeight + 8;
const double kRootBottomBarItemHeight = kToolbarHeight;
const double kRootBottomBarItemWidth = kToolbarHeight + 16;

enum RootHomeTab {
  task,
  journal,
  note;

  FaIconData get icon => switch (this) {
    RootHomeTab.task => FontAwesomeIcons.solidCalendarCheck,
    RootHomeTab.journal => FontAwesomeIcons.solidCompass,
    RootHomeTab.note => FontAwesomeIcons.book,
  };

  String label(AppLocalizations l10n) => switch (this) {
    RootHomeTab.task => l10n.task,
    RootHomeTab.journal => l10n.notebooks,
    RootHomeTab.note => l10n.notes,
  };

  FaIconData get actionIcon => switch (this) {
    RootHomeTab.task => FontAwesomeIcons.plus,
    RootHomeTab.journal => FontAwesomeIcons.download,
    RootHomeTab.note => FontAwesomeIcons.featherPointed,
  };
}

class RootHomeBottomBar extends StatelessWidget {
  const RootHomeBottomBar({this.axis = Axis.horizontal, super.key});

  final Axis axis;
  static const sideItemExtent = 50.0;
  static double get sideHeight =>
      sideItemExtent * RootHomeTab.values.length + 12 + 48;

  static const Duration animationDuration = Durations.short4;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final tabsRouter = context.watchTabsRouter;
    final activeTab = RootHomeTab.values[tabsRouter.activeIndex];
    final openedNotebook = context.select(
      (RootDiscoverBloc bloc) => bloc.state.openedNotebook,
    );
    // 这排 Tab 叠在阅读页遮罩上面，调透明度只会让图标发虚，白底还是清楚的。
    // 打开时把它藏掉，露出底下同一层毛玻璃。
    final notebookOpen = openedNotebook != null;
    final actionIcon =
        activeTab == RootHomeTab.journal &&
            openedNotebook != NotebookKind.planner
        ? FontAwesomeIcons.featherPointed
        : activeTab.actionIcon;
    final actionLabel = switch (activeTab) {
      RootHomeTab.task => l10n.add,
      RootHomeTab.journal when openedNotebook == NotebookKind.planner =>
        l10n.journalExportTitle,
      _ => l10n.newNote,
    };
    final vertical = axis == Axis.vertical;
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = RootHomeTab.values.length;
        final buttonSize = vertical
            ? constraints.maxWidth
            : kRootBottomBarItemHeight;
        final itemExtent = vertical
            ? sideItemExtent
            : ((constraints.maxWidth - buttonSize - 8) / count).clamp(
                0.0,
                kRootBottomBarItemWidth,
              );
        final itemWidth = vertical ? buttonSize : itemExtent;
        final itemHeight = vertical ? itemExtent : kRootBottomBarItemHeight;
        return Flex(
          direction: axis,
          children: [
            ExcludeSemantics(
              excluding: notebookOpen,
              child: IgnorePointer(
                ignoring: notebookOpen,
                child: AnimatedOpacity(
                  duration: Durations.medium2,
                  curve: Curves.easeInOutCubic,
                  opacity: notebookOpen ? 0 : 1,
                  child: Container(
                    width: vertical ? itemWidth : itemWidth * count,
                    height: vertical ? itemHeight * count : itemHeight,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(32),
                      boxShadow: [
                        BoxShadow(
                          color: theme.colorScheme.surfaceContainerHighest,
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: Stack(
                      children: [
                        AnimatedPositioned(
                          duration: animationDuration,
                          top:
                              2 +
                              (vertical
                                  ? tabsRouter.activeIndex * itemHeight
                                  : 0),
                          left:
                              2 +
                              (vertical
                                  ? 0
                                  : tabsRouter.activeIndex * itemWidth),
                          child: Container(
                            width: math.max(0, itemWidth - 4),
                            height: itemHeight - 4,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(32),
                            ),
                          ),
                        ),
                        Flex(
                          direction: axis,
                          children: [
                            for (final tab in RootHomeTab.values)
                              Semantics(
                                label: tab.label(l10n),
                                selected: activeTab == tab,
                                button: true,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    _onTabTapped(context, tab);
                                  },
                                  child: SizedBox(
                                    height: itemHeight,
                                    width: itemWidth,
                                    child: AnimatedSwitcher(
                                      duration: animationDuration,
                                      child: FaIcon(
                                        tab.icon,
                                        key: ValueKey(tab),
                                        size: 24,
                                        color: activeTab == tab
                                            ? theme.colorScheme.onSurface
                                            : Colors.grey.shade400,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Spacer(),
            Semantics(
              label: actionLabel,
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onDoubleTap: () {},
                onTap: () {
                  final activeTab = RootHomeTab.values[tabsRouter.activeIndex];
                  _onActionTapped(context, activeTab);
                },
                child: Container(
                  width: buttonSize,
                  height: buttonSize,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(
                      kRootBottomBarItemHeight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: theme.colorScheme.surfaceContainerHighest,
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: AnimatedSwitcher(
                    duration: animationDuration,
                    child: FaIcon(
                      actionIcon,
                      key: ValueKey((activeTab, actionIcon)),
                      size: 18,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _onTabTapped(BuildContext context, RootHomeTab tab) {
    HapticFeedback.lightImpact();
    context.tabsRouter.setActiveIndex(tab.index);
  }

  Future<void> _onActionTapped(BuildContext context, RootHomeTab tab) async {
    unawaited(HapticFeedback.lightImpact());

    switch (tab) {
      case RootHomeTab.task:
        if (await context.read<AppPurchasesBloc>().isTaskLimitReached() &&
            context.mounted) {
          await context.router.push(const AppPurchasesRoute());
          return;
        }
        final tabsRouter =
            context.tabsRouter.childControllers.firstOrNull as TabsRouter?;
        if (tabsRouter == null) return;

        final activeIndex = tabsRouter.activeIndex;
        final tab = RootTaskTab.values[activeIndex];
        final dueAt = switch (tab) {
          RootTaskTab.inbox => null,
          RootTaskTab.day => context.read<TaskTodayBloc>().state.date,
          _ => Jiffy.now().startOf(Unit.day),
        };
        await context.router.push(TaskNewRoute(dueAt: dueAt));
      case RootHomeTab.journal:
        if (context.read<RootDiscoverBloc>().state.openedNotebook ==
            NotebookKind.planner) {
          await context.router.push(const JournalExportRoute());
        } else {
          if (await context.read<AppPurchasesBloc>().isNoteLimitReached() &&
              context.mounted) {
            await context.router.push(const AppPurchasesRoute());
            return;
          }
          if (!context.mounted) return;
          await context.router.push(NoteNewRoute());
        }
      case RootHomeTab.note:
        if (await context.read<AppPurchasesBloc>().isNoteLimitReached() &&
            context.mounted) {
          await context.router.push(const AppPurchasesRoute());
          return;
        }
        await context.router.push(NoteNewRoute());
    }
  }
}
