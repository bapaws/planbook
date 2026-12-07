import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// iOS 的限宽底部弹层居中显示，只有与弹层重叠的系统区域需要避让。
class AppBottomSheetMedia extends StatelessWidget {
  const AppBottomSheetMedia({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return child;
    final media = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.constrainWidth(media.size.width);
        final margin = (media.size.width - width) / 2;
        final bounds = Rect.fromLTWH(margin, 0, width, media.size.height);
        return MediaQuery(
          data: media.removeDisplayFeatures(bounds).copyWith(size: bounds.size),
          child: child,
        );
      },
    );
  }
}
