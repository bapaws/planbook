import 'package:app_hub_duo/app_hub_duo.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/bloc/app_bloc.dart';
import 'package:planbook_api/settings/app_background_entity.dart';

export 'package:app_hub_duo/app_hub_duo.dart'
    show DuoPageBackButton, DuoPageBar, DuoPageIconButton, DuoPageLayout;

class AppPageScaffold extends StatelessWidget {
  AppPageScaffold({
    required this.child,
    double? width,
    double? height,
    BoxConstraints? constraints,
    this.borderRadius,
    this.padding,
    this.useHorizontalSafeArea = true,
    super.key,
    this.clipBehavior = Clip.none,
  }) : constraints = (width != null || height != null)
           ? constraints?.tighten(width: width, height: height) ??
                 BoxConstraints.tightFor(width: width, height: height)
           : constraints;

  final Widget child;
  final bool useHorizontalSafeArea;
  final BoxConstraints? constraints;
  final Clip clipBehavior;

  final BorderRadiusGeometry? borderRadius;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    // const brightness = Brightness.dark;
    return BlocSelector<AppBloc, AppState, AppBackgroundEntity?>(
      selector: (state) => state.background,
      builder: (context, background) {
        final asset = brightness == Brightness.light
            ? (background?.lightAsset ?? 'assets/images/bg_dot_tile_light.png')
            : (background?.darkAsset ?? 'assets/images/bg_dot_tile_dark.png');
        return Container(
          constraints: constraints,
          clipBehavior: clipBehavior,
          decoration: BoxDecoration(
            color: brightness == Brightness.dark
                ? Colors.grey.shade900
                : Colors.grey.shade50,
            image: DecorationImage(
              image: AssetImage(asset),
              scale: 3,
              repeat: ImageRepeat.repeat,
            ),
            borderRadius: borderRadius,
          ),
          padding: padding,
          child: useHorizontalSafeArea ? DuoPageContent(child: child) : child,
        );
      },
    );
  }
}

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    this.scaffoldKey,
    this.appBar,
    this.sideActions = const [],
    this.body,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.floatingActionButtonAnimator,
    this.persistentFooterButtons,
    this.persistentFooterAlignment = AlignmentDirectional.centerEnd,
    this.drawer,
    this.onDrawerChanged,
    this.endDrawer,
    this.onEndDrawerChanged,
    this.bottomNavigationBar,
    this.bottomSheet,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
    this.primary = true,
    this.drawerDragStartBehavior = DragStartBehavior.start,
    this.extendBody = false,
    this.extendBodyBehindAppBar = false,
    this.drawerScrimColor,
    this.drawerEdgeDragWidth,
    this.drawerEnableOpenDragGesture = true,
    this.endDrawerEnableOpenDragGesture = true,
    this.restorationId,
    this.background,
    this.showBackground = true,
  });

  final Key? scaffoldKey;
  final bool extendBody;
  final bool extendBodyBehindAppBar;
  final PreferredSizeWidget? appBar;
  final List<Widget> sideActions;
  final Widget? body;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final FloatingActionButtonAnimator? floatingActionButtonAnimator;
  final List<Widget>? persistentFooterButtons;
  final AlignmentDirectional persistentFooterAlignment;
  final Widget? drawer;
  final DrawerCallback? onDrawerChanged;
  final Widget? endDrawer;
  final DrawerCallback? onEndDrawerChanged;
  final Color? drawerScrimColor;
  final Color? backgroundColor;
  final Widget? bottomNavigationBar;
  final Widget? bottomSheet;
  final bool? resizeToAvoidBottomInset;
  final bool primary;
  final DragStartBehavior drawerDragStartBehavior;
  final double? drawerEdgeDragWidth;
  final bool drawerEnableOpenDragGesture;
  final bool endDrawerEnableOpenDragGesture;
  final String? restorationId;

  final List<Widget>? background;

  /// 是否由 [AppPageScaffold] 渲染点阵背景。
  /// 在已经由外层页面统一包了一层背景的场景中，应设为 `false`，
  /// 避免多个 Tab 页各自渲染背景导致切换时叠加闪烁。
  final bool showBackground;

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      key: scaffoldKey,
      appBar: appBar,
      body: body,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
      floatingActionButtonAnimator: floatingActionButtonAnimator,
      persistentFooterButtons: persistentFooterButtons,
      persistentFooterAlignment: persistentFooterAlignment,
      drawer: drawer,
      onDrawerChanged: onDrawerChanged,
      endDrawer: endDrawer,
      onEndDrawerChanged: onEndDrawerChanged,
      bottomNavigationBar: bottomNavigationBar,
      bottomSheet: bottomSheet,
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      primary: primary,
      drawerDragStartBehavior: drawerDragStartBehavior,
      extendBody: extendBody,
      extendBodyBehindAppBar: extendBodyBehindAppBar,
      drawerScrimColor: drawerScrimColor,
      drawerEdgeDragWidth: drawerEdgeDragWidth,
      drawerEnableOpenDragGesture: drawerEnableOpenDragGesture,
      endDrawerEnableOpenDragGesture: endDrawerEnableOpenDragGesture,
      restorationId: restorationId,
    );

    final page = DuoPageLayout(
      appBar: appBar,
      sideActions: sideActions,
      child: scaffold,
    );
    if (!showBackground) return page;

    return AppPageScaffold(
      useHorizontalSafeArea: false,
      child: page,
    );
  }
}
