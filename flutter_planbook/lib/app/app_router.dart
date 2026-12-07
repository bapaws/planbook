import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_planbook/app/app_router.gr.dart';
import 'package:flutter_planbook/core/view/app_bottom_sheet_media.dart';
import 'package:flutter_planbook/discover/bookshelf/view/notebook_flight.dart';
import 'package:planbook_api/planbook_api.dart';

export 'package:auto_route/auto_route.dart';

export 'app_router.gr.dart';

/// 任务日、周、月视图共用的思维导图入口，保持与发现页的嵌套路由一致。
RootHomeRoute discoverMindMapRoute(NoteType noteType) => RootHomeRoute(
  children: [
    RootDiscoverRoute(
      children: [
        DiscoverBrowseRoute(
          children: [
            if (noteType.isFocus)
              const DiscoverFocusRoute()
            else
              const DiscoverSummaryRoute(),
          ],
        ),
      ],
    ),
  ],
);

@AutoRouterConfig(replaceInRouteName: 'Screen|Page,Route')
class AppRouter extends RootStackRouter {
  @override
  RouteType get defaultRouteType => const RouteType.cupertino();

  @override
  List<AutoRouteGuard> get guards => [
    AutoRouteGuard.simple(
      (resolver, router) async {
        final user = AppSupabase.user;
        final routeName = resolver.route.name;

        // 如果用户未登录，重定向到登录页面
        if (user == null && routeName != 'SignHomeRoute') {
          await resolver.redirectUntil(const SignHomeRoute(), replace: true);
        } else {
          resolver.next();
        }

        // 如果用户已登录且在登录页面，重定向到主页
        // if (routeName == 'SignHomeRoute') {
        //   await resolver.redirectUntil(const RootRoute(), replace: true);
        //   return;
        // }

        // // 如果用户已登录且在引导页面，检查是否需要重定向
        // if (routeName == 'OnboardingRoute') {
        //   final settingsRepository = resolver.context
        //       .read<SettingsRepository>();
        //   final onboardingCompleted = await settingsRepository
        //       .getOnboardingCompleted();
        //   if (onboardingCompleted) {
        //     await resolver.redirectUntil(const RootRoute(), replace: true);
        //     return;
        //   }
        // }

        // // 其他情况继续导航
        // resolver.next();
      },
    ),
  ];

  AutoRoute _buildModalBottomSheetRoute(
    PageInfo page, {
    List<AutoRoute>? children,
  }) {
    return CustomRoute<void>(
      page: page,
      children: children,
      customRouteBuilder: <T>(context, child, page) {
        return ModalBottomSheetRoute<T>(
          settings: page,
          builder: (context) => AppBottomSheetMedia(child: child),
          isScrollControlled: true,
          clipBehavior: Clip.hardEdge,
          backgroundColor: Colors.transparent,
          shape: const RoundedRectangleBorder(),
        );
      },
    );
  }

  @override
  List<AutoRoute> get routes => [
    AutoRoute(initial: true, page: SplashRoute.page),
    CustomRoute<void>(
      page: RootHomeRoute.page,
      fullscreenDialog: true,
      transitionsBuilder: TransitionsBuilders.fadeIn,
      duration: Durations.medium2,
      reverseDuration: Durations.medium2,
      children: [
        AutoRoute(
          page: RootTaskRoute.page,
          children: [
            AutoRoute(page: TaskInboxRoute.page),
            AutoRoute(page: TaskTodayRoute.page, initial: true),
            AutoRoute(page: TaskOverdueRoute.page),
            AutoRoute(page: TaskWeekRoute.page),
            AutoRoute(page: TaskMonthRoute.page),
            AutoRoute(page: TaskTagRoute.page),
          ],
        ),
        AutoRoute(
          page: RootDiscoverRoute.page,
          children: [
            AutoRoute(
              initial: true,
              page: DiscoverBrowseRoute.page,
              children: [
                AutoRoute(page: DiscoverJournalRoute.page),
                AutoRoute(page: DiscoverFocusRoute.page),
                AutoRoute(page: DiscoverSummaryRoute.page),
              ],
            ),
            CustomRoute<void>(
              page: NotebookReaderRoute.page,
              customRouteBuilder: notebookReaderFlightBuilder,
            ),
          ],
        ),
        AutoRoute(
          page: RootNoteRoute.page,
          children: [
            AutoRoute(page: NoteTimelineRoute.page),
            AutoRoute(page: NoteWrittenRoute.page),
            AutoRoute(page: NoteGalleryRoute.page),
            AutoRoute(page: NoteTaskRoute.page),
            AutoRoute(page: NoteTagRoute.page),
          ],
        ),
      ],
    ),
    AutoRoute(page: DiscoverJournalCoverRoute.page),
    AutoRoute(page: DiaryNotebookSettingsRoute.page),

    // AutoRoute(page: TaskNewRoute.page),
    _buildModalBottomSheetRoute(TaskNewChildRoute.page),
    _buildModalBottomSheetRoute(TaskNewRoute.page),
    _buildModalBottomSheetRoute(TaskNewRecurrenceEndAtRoute.page),
    _buildModalBottomSheetRoute(TaskDoneRoute.page),
    _buildModalBottomSheetRoute(TaskAlarmRoute.page),

    _buildModalBottomSheetRoute(TaskPickerRoute.page),
    _buildModalBottomSheetRoute(TaskPriorityPickerRoute.page),
    _buildModalBottomSheetRoute(TaskDatePickerRoute.page),
    _buildModalBottomSheetRoute(TaskDurationRoute.page),
    _buildModalBottomSheetRoute(TaskRecurrenceRoute.page),
    _buildModalBottomSheetRoute(TaskSourcePanelPickerRoute.page),

    _buildModalBottomSheetRoute(
      NoteNewTypeRoute.page,
      // children: [
      //   AutoRoute(page: NoteFocusRoute.page),
      //   AutoRoute(page: NoteSummaryRoute.page),
      // ],
    ),

    AutoRoute(page: TaskDetailRoute.page),

    AutoRoute(page: SearchRoute.page),
    AutoRoute(page: TagDetailRoute.page),

    AutoRoute(page: NoteNewFullscreenRoute.page),
    _buildModalBottomSheetRoute(NoteNewRoute.page),

    AutoRoute(page: TagListRoute.page),
    _buildModalBottomSheetRoute(TagPickerRoute.page),
    _buildModalBottomSheetRoute(TagNewRoute.page),

    AutoRoute(page: SettingsHomeRoute.page),
    AutoRoute(page: FeedbackRoute.page),
    AutoRoute(page: AboutRoute.page),
    AutoRoute(page: SettingsDarkModeRoute.page),
    AutoRoute(page: SettingsLanguageRoute.page),
    AutoRoute(page: SettingsSeedColorRoute.page),
    AutoRoute(page: SettingsIconRoute.page),
    AutoRoute(page: SettingsTaskRoute.page),
    _buildModalBottomSheetRoute(SettingsQuadrantRoute.page),
    AutoRoute(page: SettingsBackgroundRoute.page),

    AutoRoute(page: AppPurchasesRoute.page),

    CustomRoute<void>(
      page: SignHomeRoute.page,
      fullscreenDialog: true,
      transitionsBuilder: TransitionsBuilders.fadeIn,
      duration: Durations.medium2,
      reverseDuration: Durations.medium2,
    ),

    AutoRoute(page: MinePasswordRoute.page),
    AutoRoute(page: MinePhoneRoute.page),
    AutoRoute(page: MineEmailRoute.page),
    AutoRoute(page: MineProfileRoute.page),
    AutoRoute(page: MineDeleteRoute.page),

    AutoRoute(path: '/activity/list', page: AppActivityListRoute.page),
    AutoRoute(
      path: '/activity/redeem-list',
      page: AppActivityRedeemListRoute.page,
    ),
    AutoRoute(path: '/activity/:activityId', page: AppActivityRoute.page),
    AutoRoute(
      path: '/activity/:activityId/redeem',
      page: AppActivityRedeemRoute.page,
    ),

    _buildModalBottomSheetRoute(DiscoverJournalPlayRoute.page),

    AutoRoute(page: JournalExportRoute.page),
    AutoRoute(page: DiaryExportRoute.page),

    // CustomRoute<void>(
    //   page: DiscoverJournalFullRoute.page,
    //   customRouteBuilder: <T>(context, child, page) {
    //     return TransparentRoute<T>(
    //       settings: page,
    //       builder: (context) => child,
    //       transitionDuration: Durations.medium2,
    //       reverseTransitionDuration: Durations.medium2,
    //       backgroundColor: Colors.transparent,
    //     );
    //   },
    // ),
  ];
}
