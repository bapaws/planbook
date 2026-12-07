import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/app/bloc/app_bloc.dart';
import 'package:flutter_planbook/app/purchases/bloc/app_purchases_bloc.dart';
import 'package:flutter_planbook/core/view/app_scaffold.dart';
import 'package:flutter_planbook/sign/home/cubit/sign_home_cubit.dart';
import 'package:flutter_planbook/sign/home/view/sign_home_slogan_view.dart';
import 'package:flutter_planbook/sign/in/cubit/sign_in_cubit.dart';
import 'package:flutter_planbook/sign/in/view/sign_in_code_page.dart';
import 'package:flutter_planbook/sign/in/view/sign_in_password_page.dart';
import 'package:flutter_planbook/sign/password/view/sign_password_page.dart';
import 'package:flutter_planbook/sign/up/view/sign_up_page.dart';
import 'package:flutter_planbook/sign/welcome/view/sign_welcome_page.dart';

@RoutePage()
class SignHomePage extends StatelessWidget {
  const SignHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) {
            context.read<AppBloc>().add(const AppInitialized());
            return SignHomeCubit(
              usersRepository: context.read(),
            )..onInitialized();
          },
        ),
        BlocProvider(
          create: (context) => SignInCubit(
            usersRepository: context.read(),
          ),
        ),
      ],
      child: BlocListener<SignHomeCubit, SignHomeState>(
        listenWhen: (previous, current) =>
            previous.authResponse != current.authResponse,
        listener: (context, state) {
          if (state.authResponse == null) return;
          final isPremium = context.read<AppPurchasesBloc>().state.isPremium;
          context.router.replaceAll([
            const RootHomeRoute(),
            if (!isPremium) const AppPurchasesRoute(),
          ]);
        },
        child: const _SignHomePage(),
      ),
    );
  }
}

class _SignHomePage extends StatelessWidget {
  const _SignHomePage();

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      useHorizontalSafeArea: false,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: BlocSelector<SignHomeCubit, SignHomeState, SignHomeStatus>(
          selector: (state) => state.status,
          builder: (context, status) => SignHomeLayout(
            form: AnimatedSwitcher(
              duration: Durations.medium2,
              child: KeyedSubtree(
                key: ValueKey(status),
                child: switch (status) {
                  SignHomeStatus.welcome => const SignWelcomePage(),
                  SignHomeStatus.signInWithCode => const SignInCodePage(),
                  SignHomeStatus.signInWithEmail ||
                  SignHomeStatus.signInWithPhone => SignInCodePage(
                    status: status,
                  ),
                  SignHomeStatus.signInWithPassword =>
                    const SignInPasswordPage(),
                  SignHomeStatus.signUp => const SignUpPage(),
                  SignHomeStatus.forgotPassword => const SignPasswordPage(),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 外屏的面板背景延伸至屏幕边缘，交互内容避开系统状态区。
class SignHomeLayout extends StatelessWidget {
  const SignHomeLayout({required this.form, super.key});

  final Widget form;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final editing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.maxWidth - safe.horizontal;
          final wide = availableWidth >= 680;
          final outer = wide
              ? EdgeInsets.fromLTRB(
                  24 + safe.left,
                  24 + safe.top,
                  24 + safe.right,
                  24 + safe.bottom,
                )
              : EdgeInsets.only(top: safe.top);
          final formWidth = wide
              ? math.min<double>(440, (availableWidth - 48) * 0.56)
              : constraints.maxWidth;
          return CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: outer,
                  child: Flex(
                    direction: wide ? Axis.horizontal : Axis.vertical,
                    children: [
                      Expanded(
                        child: editing && !wide
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: EdgeInsets.fromLTRB(
                                  20 + (wide ? 0 : safe.left),
                                  16,
                                  20 + (wide ? 0 : safe.right),
                                  20,
                                ),
                                child: Center(
                                  child: SignHomeSloganView(
                                    illustrationSize:
                                        (constraints.maxHeight * 0.29).clamp(
                                          100,
                                          260,
                                        ),
                                  ),
                                ),
                              ),
                      ),
                      SizedBox(
                        width: formWidth,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerLowest,
                            borderRadius: const BorderRadius.only(
                              topRight: Radius.circular(96),
                            ),
                          ),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              24 + (wide ? 0 : safe.left),
                              24,
                              24 + (wide ? 0 : safe.right),
                              16 + (wide ? 0 : safe.bottom),
                            ),
                            child: Align(
                              heightFactor: 1,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 440,
                                ),
                                child: form,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
