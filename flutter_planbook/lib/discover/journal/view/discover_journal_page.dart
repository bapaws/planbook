import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/discover/bookshelf/view/notebook_page_navigation.dart';
import 'package:flutter_planbook/discover/bookshelf/view/notebook_reader_scope.dart';
import 'package:flutter_planbook/discover/daily/journal_daily_bloc_manager.dart';
import 'package:flutter_planbook/discover/daily/view/journal_daily_page.dart';
import 'package:flutter_planbook/discover/journal/bloc/discover_journal_bloc.dart';
import 'package:flutter_planbook/discover/journal/model/journal_date.dart';
import 'package:flutter_planbook/discover/journal/view/discover_journal_cover.dart';
import 'package:flutter_planbook/discover/journal/view/discover_journal_date_change_view.dart';
import 'package:flutter_planbook/discover/journal/view/discover_journal_flip_view.dart';
import 'package:flutter_planbook/discover/monthly/journal_monthly_bloc_manager.dart';
import 'package:flutter_planbook/discover/monthly/view/journal_monthly_highlight_page.dart';
import 'package:flutter_planbook/discover/monthly/view/journal_monthly_summary_page.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/note/gallery/view/note_gallery_calendar_view.dart';
import 'package:flutter_planbook/root/discover/bloc/root_discover_bloc.dart';
import 'package:planbook_core/data/page_status.dart';
import 'package:planbook_core/view/flip_page_view.dart';
import 'package:planbook_repository/planbook_repository.dart';

@RoutePage()
class DiscoverJournalPage extends StatefulWidget {
  const DiscoverJournalPage({super.key});

  @override
  State<DiscoverJournalPage> createState() => _DiscoverJournalPageState();
}

class _DiscoverJournalPageState extends State<DiscoverJournalPage> {
  final FlipPageController _controller = FlipPageController(
    initialPage: FlipPageIndex.cover,
  );

  late final _blocManager = JournalDailyBlocManager(
    notesRepository: context.read(),
    tasksRepository: context.read(),
  );
  late final _monthlyBlocManager = JournalMonthlyBlocManager(
    notesRepository: context.read(),
    tasksRepository: context.read(),
  );

  Timer? _timer;
  final GlobalKey _coverKey = GlobalKey();
  NotebookReaderController? _reader;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reader = NotebookReaderScope.maybeOf(context);
    if (reader == _reader) return;
    _reader?.detach(this);
    _reader = reader;
    reader?.attach(
      this,
      open: () async {
        final target = context.read<DiscoverJournalBloc>().state.date.pageIndex;
        await _controller.animateToPage(
          target == FlipPageIndex.cover ? FlipPageIndex.fromLeft(0) : target,
          duration: const Duration(milliseconds: 560),
        );
        if (mounted) unawaited(_maybeShowFlipGestureHint());
      },
      close: () async {
        _timer?.cancel();
        await reader.waitForIdle(_controller, () => _controller.isAnimating);
        if (!mounted) return;
        context.read<DiscoverJournalBloc>().add(
          const DiscoverJournalCalendarToggled(isExpanded: false),
        );
        await _controller.animateToPage(
          FlipPageIndex.cover,
          duration: const Duration(milliseconds: 560),
        );
      },
      coverRect: () => notebookRenderRect(_coverKey.currentContext),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _prefetch();

      if (_reader == null) unawaited(_maybeShowFlipGestureHint());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _reader?.detach(this);
    _controller.dispose();
    _blocManager.dispose();
    _monthlyBlocManager.dispose();
    super.dispose();
  }

  void _prefetch() {
    if (!mounted) return;
    final journalDate = context.read<DiscoverJournalBloc>().state.date;
    if (journalDate.isDayPage) {
      _blocManager.prefetchDaysAround(
        centerDate: journalDate.date,
        dayCount: journalDate.daysInYear,
      );
    }
    _monthlyBlocManager.prefetchMonthsAround(
      centerDate: journalDate.monthStart,
    );
  }

  /// 首次进入日志翻页模式时提示手势；关闭对话框后写入本地标记。
  Future<void> _maybeShowFlipGestureHint() async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted || (_reader != null && !_reader!.controlsVisible)) return;
    final settings = context.read<SettingsRepository>();
    if (settings.getDiscoverJournalFlipGestureHintShown()) return;
    final l10n = context.l10n;
    await showCupertinoDialog<void>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: Text(l10n.discoverJournalFlipGestureHintTitle),
        content: SingleChildScrollView(
          child: Text(l10n.discoverJournalFlipGestureHintMessage),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.iKnow),
          ),
        ],
      ),
    );
    if (!mounted) return;
    await settings.setDiscoverJournalFlipGestureHintShown(shown: true);
  }

  Future<void> _play({
    required Jiffy from,
    required Jiffy to,
  }) async {
    final fromDate = JournalDate.fromJiffy(from.startOf(Unit.day));
    final toDate = JournalDate.fromJiffy(to.startOf(Unit.day));
    var fromPage = fromDate.contentIndexStart;
    var toPage = toDate.contentIndexStart;

    // 若开始日期是月初，则把 highlight 页包含进来。
    if (fromDate.isDayPage && fromDate.day! == 1) {
      fromPage = JournalDate.monthHighlight(
        year: fromDate.year,
        month: fromDate.month,
      ).contentIndexStart;
    }

    // 若结束日期是月末，则把 summary 页包含进来；否则展示到结束日期右半页。
    if (toDate.isDayPage && toDate.day! == toDate.monthStart.daysInMonth) {
      toPage = JournalDate.monthSummary(
        year: toDate.year,
        month: toDate.month,
      ).contentIndexStart;
    } else if (toDate.isDayPage) {
      toPage = toPage + 1;
    }

    await _controller.animateToPage(FlipPageIndex.fromLeft(fromPage));

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_controller.hasClients) {
        timer.cancel();
        return;
      }

      final page = fromPage + timer.tick * 2;
      if (page > toPage) {
        timer.cancel();
        return;
      }
      _controller.animateToPage(FlipPageIndex.fromLeft(page));
    });
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<DiscoverJournalBloc, DiscoverJournalState>(
          listenWhen: (previous, current) => previous.status != current.status,
          listener: (context, state) {
            if (state.status == PageStatus.loading) {
              EasyLoading.show();
            } else {
              EasyLoading.dismiss();
            }
          },
        ),
        BlocListener<RootDiscoverBloc, RootDiscoverState>(
          listenWhen: (previous, current) =>
              previous.autoPlayCount != current.autoPlayCount,
          listener: (context, state) async {
            final result = await context.router.push<Map<String, dynamic>>(
              const DiscoverJournalPlayRoute(),
            );
            if (result == null) return;

            final from = result['from'];
            final to = result['to'];
            if (from != null && from is Jiffy && to != null && to is Jiffy) {
              await _play(from: from, to: to);
            }
          },
        ),
        BlocListener<DiscoverJournalBloc, DiscoverJournalState>(
          listenWhen: (previous, current) => previous.date != current.date,
          listener: (context, state) {
            _controller.animateToPage(state.date.pageIndex);
          },
        ),
      ],
      child: MultiRepositoryProvider(
        providers: [
          RepositoryProvider.value(value: _blocManager),
          RepositoryProvider.value(value: _monthlyBlocManager),
        ],
        child: _DiscoverJournalPage(
          controller: _controller,
          coverKey: _coverKey,
        ),
      ),
    );
  }
}

class _DiscoverJournalPage extends StatelessWidget {
  const _DiscoverJournalPage({
    required this.controller,
    required this.coverKey,
  });

  final FlipPageController controller;
  final GlobalKey coverKey;

  @override
  Widget build(BuildContext context) {
    // 空白处不接点击，交给阅读页遮罩关闭；点在书页上仍收起日历。
    return GestureDetector(
      behavior: HitTestBehavior.deferToChild,
      onTap: () {
        context.read<DiscoverJournalBloc>().add(
          const DiscoverJournalCalendarToggled(isExpanded: false),
        );
      },
      child: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: Center(
                  child: _DiscoverJournalContent(
                    controller: controller,
                    coverKey: coverKey,
                  ),
                ),
              ),
              SizedBox(
                height: NotebookPageNavigation.bookReserve(context),
              ),
            ],
          ),
          NotebookPageNavigation(
            child: NotebookReaderChrome(
              child: BlocBuilder<DiscoverJournalBloc, DiscoverJournalState>(
                buildWhen: (previous, current) => previous.date != current.date,
                builder: (context, state) {
                  return DiscoverJournalDateChangeView(
                    date: state.date,
                    onDateChanged: (date) {
                      context.read<DiscoverJournalBloc>().add(
                        DiscoverJournalDateChanged(date: date),
                      );
                    },
                  );
                },
              ),
            ),
          ),
          BlocSelector<DiscoverJournalBloc, DiscoverJournalState, bool>(
            selector: (state) => state.isCalendarExpanded,
            builder: (context, isCalendarExpanded) {
              return AnimatedSwitcher(
                duration: Durations.medium1,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SizeTransition(
                    sizeFactor: animation,
                    child: child,
                  ),
                ),
                child: isCalendarExpanded
                    ? NoteGalleryCalendarView(
                        date: context
                            .read<DiscoverJournalBloc>()
                            .state
                            .date
                            .date,
                        onDateSelected: (date) {
                          context.read<DiscoverJournalBloc>().add(
                            DiscoverJournalYearChanged(year: date.year),
                          );
                        },
                      )
                    : null,
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Main reading area on the discover-journal tab: owns `FlipPageController`,
/// warms nearby daily blocs, and switches flip / horizontal layouts.
class _DiscoverJournalContent extends StatelessWidget {
  const _DiscoverJournalContent({
    required this.controller,
    required this.coverKey,
  });

  final FlipPageController controller;
  final GlobalKey coverKey;

  @override
  Widget build(BuildContext context) {
    final reader = NotebookReaderScope.maybeOf(context);
    return BlocBuilder<DiscoverJournalBloc, DiscoverJournalState>(
      buildWhen: (previous, current) =>
          previous.date.year != current.date.year ||
          previous.coverBackgroundImage != current.coverBackgroundImage ||
          previous.coverColorScheme != current.coverColorScheme,
      builder: (context, state) => AnimatedSwitcher(
        duration: Durations.medium1,
        child: DiscoverJournalFlipView(
          autoOpen: reader == null,
          onCoverClosed: () => reader?.onCoverClosed?.call(),
          initialPage: state.date.pageIndex,
          coverBuilder: (context) => JournalCover(
            key: coverKey,
            year: state.date.year,
            backgroundImage:
                state.coverBackgroundImage ?? 'assets/images/cover.jpg',
            colorScheme: state.coverColorScheme,
          ),
          backCoverBuilder: (context) => JournalBackCover(
            year: state.date.year,
            backgroundImage:
                state.coverBackgroundImage ?? 'assets/images/cover.jpg',
            colorScheme: state.coverColorScheme,
          ),
          onPageChanged: (index) {
            final journalDate = context.read<DiscoverJournalBloc>().state.date;
            if (index == journalDate.pageIndex) return;
            context.read<DiscoverJournalBloc>().add(
              DiscoverJournalDateChanged(
                date: JournalDate.fromYear(
                  journalDate.year,
                  pageIndex: index,
                ),
              ),
            );
          },
          controller: controller,
          itemsCount: state.date.contentPageCount,
          itemBuilder: (context, index) {
            final journalDate = JournalDate.fromContentIndex(
              state.date.year,
              index,
            );
            if (journalDate.isMonthHighlightPage) {
              return JournalMonthlyHighlightPage(
                date: journalDate,
                isLeft: index.isEven,
              );
            }
            if (journalDate.isMonthSummaryPage) {
              return JournalMonthlySummaryPage(
                date: journalDate,
                isLeft: index.isEven,
              );
            }
            final date = journalDate.date;
            if (index.isEven) {
              return JournalDailyLeftPage(date: date);
            }
            return JournalDailyRightPage(date: date);
          },
        ),
      ),
    );
  }
}
