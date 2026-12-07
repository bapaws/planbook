import 'package:app_hub_duo/app_hub_duo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/core/view/app_scaffold.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/root/discover/bloc/root_discover_bloc.dart';
import 'package:flutter_planbook/root/home/view/root_home_bottom_bar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('折叠、展开和换边时保留当前标签和输入，并避开系统遮挡', (tester) async {
    const channel = 'app_hub_duo/navigation_bar_edge';
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(
        const MethodChannel(channel),
        (_) async => null,
      );
    final view = tester.view..devicePixelRatio = 1;
    addTearDown(view.reset);
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        const MethodChannel(channel),
        null,
      ),
    );

    Future<void> pose(String edge, Size size, FakeViewPadding padding) async {
      view
        ..physicalSize = size
        ..viewPadding = padding
        ..padding = padding;
      await messenger.handlePlatformMessage(
        channel,
        const StandardMethodCodec().encodeSuccessEnvelope({
          'edge': edge,
          'statusBottom': 128,
        }),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    var actionCount = 0;
    final discover = RootDiscoverBloc();
    addTearDown(discover.close);
    const editor = TextField();
    final router = RootStackRouter.build(
      routes: [
        AutoRoute(
          page: PageInfo(
            'Home',
            builder: (_) => AutoTabsRouter(
              routes: const [
                PageRouteInfo('Tasks'),
                PageRouteInfo('Journal'),
                PageRouteInfo('Notes'),
              ],
              builder: (_, child) => DuoNavigationLayout(
                sideHeight: RootHomeBottomBar.sideHeight,
                navigationBuilder: (_, axis) => RootHomeBottomBar(axis: axis),
                child: child,
              ),
            ),
          ),
          initial: true,
          children: [
            for (final name in ['Tasks', 'Journal', 'Notes'])
              AutoRoute(
                page: PageInfo(
                  name,
                  builder: (_) => AppScaffold(
                    showBackground: false,
                    appBar: DuoPageBar(
                      title: Text(name),
                      leading: IconButton(
                        icon: const Icon(Icons.menu),
                        onPressed: () => actionCount++,
                      ),
                    ),
                    body: Column(
                      children: [
                        if (name == 'Notes') editor,
                        Builder(
                          builder: (context) =>
                              Text('reserve=${duoBottomBarReserve(context)}'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    view.physicalSize = const Size(466, 678);
    await tester.pumpWidget(
      BlocProvider.value(
        value: discover,
        child: MaterialApp.router(
          routerConfig: router.config(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (_, child) => DuoNavigationScope(child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final bar = find.byType(RootHomeBottomBar);
    expect(find.bySemanticsLabel('Task'), findsOneWidget);
    expect(find.bySemanticsLabel('Notebooks'), findsOneWidget);
    expect(find.bySemanticsLabel('Add'), findsOneWidget);
    expect(tester.widget<RootHomeBottomBar>(bar).axis, Axis.horizontal);
    await tester.tap(find.byKey(const ValueKey(RootHomeTab.note)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '草稿');
    final state = tester.state(find.byType(EditableText));

    await pose(
      'right',
      const Size(466, 678),
      const FakeViewPadding(right: 84, bottom: 34),
    );
    expect(tester.widget<RootHomeBottomBar>(bar).axis, Axis.vertical);
    expect(tester.getRect(bar).left, greaterThanOrEqualTo(382));
    expect(tester.getRect(find.byType(TextField)).right, 382);
    final menu = find.widgetWithIcon(IconButton, Icons.menu);
    expect(tester.getRect(menu).top, greaterThan(128));
    expect(tester.getRect(menu).bottom, lessThan(tester.getRect(bar).top));
    await tester.tap(menu);
    expect(actionCount, 1);
    expect(find.text('reserve=0.0'), findsOneWidget);
    expect(
      find.descendant(of: bar, matching: find.bySemanticsLabel('Notes')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('New Note'), findsOneWidget);

    await pose(
      'left',
      const Size(951, 669),
      const FakeViewPadding(left: 84, bottom: 34),
    );
    expect(tester.getRect(bar).right, lessThanOrEqualTo(84));
    expect(tester.getRect(find.byType(TextField)).left, 84);
    expect(tester.state(find.byType(EditableText)), same(state));
    expect(find.text('草稿'), findsOneWidget);
    view.viewInsets = const FakeViewPadding(bottom: 240);
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    view.resetViewInsets();

    await pose('left', const Size(466, 270), const FakeViewPadding(left: 84));
    expect(tester.widget<RootHomeBottomBar>(bar).axis, Axis.horizontal);
    expect(find.text('reserve=56.0'), findsOneWidget);
    await pose(
      'bottom',
      const Size(390, 844),
      const FakeViewPadding(bottom: 34),
    );
    expect(tester.widget<RootHomeBottomBar>(bar).axis, Axis.horizontal);
    expect(tester.state(find.byType(EditableText)), same(state));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));
}
