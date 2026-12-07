import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/core/view/sign_button.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/sign/home/cubit/sign_home_cubit.dart';
import 'package:flutter_planbook/sign/home/view/sign_home_page.dart';
import 'package:flutter_planbook/sign/home/view/sign_home_slogan_view.dart';
import 'package:flutter_planbook/sign/in/cubit/sign_in_cubit.dart';
import 'package:flutter_planbook/sign/in/view/sign_in_code_page.dart';
import 'package:flutter_planbook/sign/welcome/view/sign_welcome_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:planbook_repository/planbook_repository.dart';

class _Users extends Mock implements UsersRepository {}

void main() {
  Widget host(Widget form) {
    final users = _Users();
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => SignHomeCubit(usersRepository: users)),
        BlocProvider(create: (_) => SignInCubit(usersRepository: users)),
      ],
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SignHomeLayout(form: form),
      ),
    );
  }

  testWidgets('Duo 外屏完整显示插画、标语和协议，面板铺满宽度且控件避开状态区', (tester) async {
    final view = tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678);
    addTearDown(view.reset);
    for (final left in [false, true]) {
      final safe = FakeViewPadding(
        left: left ? 84 : 0,
        right: left ? 0 : 84,
        bottom: 34,
      );
      view
        ..viewPadding = safe
        ..padding = safe;
      await tester.pumpWidget(host(const SignWelcomePage()));
      await tester.pumpAndSettle();
      final hero = tester.getRect(find.byType(SignHomeSloganView));
      final form = tester.getRect(find.byType(SignWelcomePage));
      final panel = find
          .ancestor(
            of: find.byType(SignWelcomePage),
            matching: find.byType(DecoratedBox),
          )
          .first;
      expect(tester.getRect(panel).width, 466);
      final decoration = tester.widget<DecoratedBox>(panel).decoration;
      expect(
        (decoration as BoxDecoration).borderRadius,
        const BorderRadius.only(topRight: Radius.circular(96)),
      );
      expect(hero.top, greaterThanOrEqualTo(0));
      expect(hero.bottom, lessThan(form.top));
      expect(form.left, greaterThanOrEqualTo(safe.left + 24));
      expect(form.right, lessThanOrEqualTo(466 - safe.right - 24));
      expect(
        tester.getRect(find.byType(Checkbox)).bottom,
        lessThanOrEqualTo(678 - 34),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('宽屏并排显示；折回外屏后键盘避让并保留输入，提交按钮可滚动到达', (tester) async {
    final view = tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(951, 669);
    addTearDown(view.reset);
    await tester.pumpWidget(
      host(const SignInCodePage(status: SignHomeStatus.signInWithEmail)),
    );
    await tester.pumpAndSettle();
    final form = find.byType(SignInCodePage);
    expect(
      tester.getRect(find.byType(SignHomeSloganView)).right,
      lessThan(tester.getRect(form).left),
    );
    final panel = find
        .ancestor(of: form, matching: find.byType(DecoratedBox))
        .first;
    expect(
      (tester.widget<DecoratedBox>(panel).decoration as BoxDecoration)
          .borderRadius,
      const BorderRadius.only(topRight: Radius.circular(96)),
    );
    expect(tester.getRect(form).width, lessThanOrEqualTo(440));
    await tester.enterText(find.byType(TextFormField).first, 'duo@example.com');
    view
      ..physicalSize = const Size(466, 678)
      ..viewInsets = const FakeViewPadding(bottom: 360)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
      ..padding = const FakeViewPadding(right: 84);
    await tester.pumpAndSettle();
    expect(find.byType(SignHomeSloganView), findsNothing);
    expect(find.text('duo@example.com'), findsOneWidget);
    final submit = find.widgetWithText(
      SignButton,
      tester.element(form).l10n.loginOrRegister,
    );
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    expect(submit.hitTestable(), findsOneWidget);
    expect(tester.getRect(submit).bottom, lessThanOrEqualTo(678 - 360));
    expect(tester.takeException(), isNull);
  });
}
