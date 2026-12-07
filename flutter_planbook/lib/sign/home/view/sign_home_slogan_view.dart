import 'package:flutter/material.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';

class SignHomeSloganView extends StatelessWidget {
  const SignHomeSloganView({required this.illustrationSize, super.key});

  final double illustrationSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SvgPicture.asset(
          'assets/images/sign-in-bg.svg',
          height: illustrationSize,
          width: illustrationSize,
          excludeFromSemantics: true,
        ),
        const SizedBox(height: 8),
        Text(
          context.l10n.slogen,
          textAlign: TextAlign.center,
          style: GoogleFonts.zcoolKuaiLe(
            textStyle: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
