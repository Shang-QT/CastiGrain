import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'brand_mark.dart';

/// Authentication palette derived from the shared CastiGrain theme.
abstract final class AuthColors {
  static const Color background = AppColors.canvas;
  static const Color card = AppColors.surface;
  static const Color ink = AppColors.ink;
  static const Color inkSoft = AppColors.inkSoft;
  static const Color muted = AppColors.inkSoft;
  static const Color field = AppColors.surface;
  static const Color fieldText = AppColors.ink;
  static const Color fieldIcon = AppColors.inkSoft;
  static const Color fieldBorder = AppColors.border;
  static const Color primary = AppColors.accent;
  static const Color onPrimary = AppColors.ink;
  static const Color accent = AppColors.accent;
  static const Color error = AppColors.danger;
}

/// Email pattern shared by the login and registration forms.
final RegExp authEmailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

const TextStyle authFieldTextStyle = TextStyle(
  color: AuthColors.fieldText,
  fontSize: AppTextSizes.body,
  fontWeight: AppFontWeights.medium,
  letterSpacing: 0.1,
);

/// Shared input decoration used by all authentication fields.
InputDecoration authFieldDecoration({
  required String hint,
  required IconData icon,
  required bool enabled,
  Widget? suffixIcon,
}) {
  OutlineInputBorder border(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(
      color: AuthColors.fieldText.withValues(alpha: enabled ? 0.45 : 0.3),
      fontSize: AppTextSizes.body,
      fontWeight: AppFontWeights.medium,
    ),
    filled: true,
    fillColor: enabled ? AuthColors.field : AppColors.surfaceMuted,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    prefixIcon: Icon(
      icon,
      color: AuthColors.fieldIcon.withValues(alpha: enabled ? 0.9 : 0.45),
      size: 20,
    ),
    prefixIconConstraints: const BoxConstraints(minWidth: 46, minHeight: 46),
    suffixIcon: suffixIcon,
    suffixIconConstraints: const BoxConstraints(minWidth: 46, minHeight: 46),
    border: border(AuthColors.fieldBorder, 1),
    enabledBorder: border(AuthColors.fieldBorder, 1),
    disabledBorder: border(AuthColors.fieldBorder, 1),
    focusedBorder: border(AppColors.ink, 1.4),
    errorBorder: border(AuthColors.error, 1.2),
    focusedErrorBorder: border(AuthColors.error, 1.6),
    // Reserve the validation-message line up front so showing an error never
    // pushes the surrounding fields down. The compact style keeps the gap
    // between fields tight while preserving that stability.
    helperText: ' ',
    helperStyle: const TextStyle(
      fontSize: AppTextSizes.caption,
      fontWeight: AppFontWeights.regular,
      height: 1.2,
    ),
    errorMaxLines: 1,
    errorStyle: const TextStyle(
      color: AuthColors.error,
      fontSize: AppTextSizes.caption,
      fontWeight: AppFontWeights.medium,
      height: 1.2,
    ),
  );
}

/// Shared secondary text-button styling for auth actions.
ButtonStyle authTextButtonStyle() {
  return TextButton.styleFrom(
    foregroundColor: AuthColors.ink,
    disabledForegroundColor: AppColors.inkSoft,
    textStyle: const TextStyle(
      fontSize: AppTextSizes.body,
      fontWeight: AppFontWeights.semiBold,
      letterSpacing: 0,
    ),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
    minimumSize: const Size(0, 40),
    tapTargetSize: MaterialTapTargetSize.padded,
  );
}

/// Shared scrollable auth page shell.
class AuthScreenScaffold extends StatelessWidget {
  const AuthScreenScaffold({
    super.key,
    required this.card,
    this.footer = const AuthFooter(),
  });

  final Widget card;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth < 360 ? 16.0 : 24.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AuthColors.background,
        body: SafeArea(
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    24,
                    horizontalPadding,
                    24,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [card, const SizedBox(height: 20), footer],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// CastiGrain logo lockup shown above the auth screen heading.
class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BrandMark(size: 38),
            const SizedBox(width: 10),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Casti',
                      style: TextStyle(
                        color: AuthColors.ink,
                        fontSize: AppTextSizes.screenTitle,
                        fontWeight: AppFontWeights.bold,
                        letterSpacing: -0.5,
                        height: 1.05,
                      ),
                    ),
                    Text(
                      'Grain',
                      style: TextStyle(
                        color: AuthColors.inkSoft,
                        fontSize: AppTextSizes.screenTitle,
                        fontWeight: AppFontWeights.bold,
                        letterSpacing: -0.5,
                        height: 1.05,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 2),
                Text(
                  'RICE TRADING MANAGEMENT',
                  style: TextStyle(
                    color: AuthColors.muted,
                    fontSize: AppTextSizes.caption,
                    fontWeight: AppFontWeights.medium,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AuthColors.inkSoft,
        fontSize: AppTextSizes.caption,
        fontWeight: AppFontWeights.medium,
        letterSpacing: 0.1,
      ),
    );
  }
}

class AuthFooter extends StatelessWidget {
  const AuthFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return const Text(
      'Rice Trading Management System',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: AuthColors.muted,
        fontSize: AppTextSizes.caption,
        fontWeight: AppFontWeights.regular,
        letterSpacing: 0.2,
        height: 1.5,
      ),
    );
  }
}

class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.isLoading,
    required this.onPressed,
    required this.idleLabel,
    required this.loadingLabel,
    required this.loadingSemanticsLabel,
  });

  final bool isLoading;
  final VoidCallback? onPressed;
  final String idleLabel;
  final String loadingLabel;
  final String loadingSemanticsLabel;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: isLoading ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AuthColors.primary,
        foregroundColor: AuthColors.onPrimary,
        disabledBackgroundColor: AppColors.border,
        disabledForegroundColor: AppColors.inkSoft,
        elevation: 0,
        minimumSize: const Size.fromHeight(50),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        textStyle: const TextStyle(
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.semiBold,
          letterSpacing: 0.1,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 160),
        child: isLoading
            ? Row(
                key: const ValueKey('auth-primary-loading'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AuthColors.onPrimary,
                      semanticsLabel: loadingSemanticsLabel,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      loadingLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              )
            : Text(idleLabel, key: ValueKey('auth-primary-$idleLabel')),
      ),
    );
  }
}

class AuthPasswordVisibilityButton extends StatelessWidget {
  const AuthPasswordVisibilityButton({
    super.key,
    required this.obscureText,
    required this.enabled,
    required this.onPressed,
    this.showLabel = 'Show password',
    this.hideLabel = 'Hide password',
  });

  final bool obscureText;
  final bool enabled;
  final VoidCallback onPressed;
  final String showLabel;
  final String hideLabel;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: enabled ? onPressed : null,
      tooltip: obscureText ? showLabel : hideLabel,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 46, height: 46),
      splashRadius: 22,
      iconSize: 20,
      color: AppColors.inkSoft,
      disabledColor: AppColors.inkSoft.withValues(alpha: 0.4),
      icon: Icon(
        obscureText ? Icons.visibility_off_outlined : Icons.visibility_outlined,
      ),
    );
  }
}

/// Multicolor Google "G" mark used on the Google sign-in button.
class GoogleLogo extends StatelessWidget {
  const GoogleLogo({
    super.key,
    this.size = 18,
    this.backgroundColor = Colors.white,
  });

  final double size;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GoogleLogoPainter(backgroundColor: backgroundColor),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter({required this.backgroundColor});

  final Color backgroundColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final center = Offset(s / 2, s / 2);
    final stroke = s * 0.22;
    final radius = (s - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -math.pi * 0.75, math.pi * 0.5, false, paint);

    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, math.pi * 0.75, math.pi * 0.5, false, paint);

    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, math.pi * 0.25, math.pi * 0.5, false, paint);

    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -math.pi * 0.25, math.pi * 0.5, false, paint);

    final notch = Paint()..color = backgroundColor;
    canvas.drawRect(
      Rect.fromLTWH(s * 0.46, s * 0.37, s * 0.54, s * 0.26),
      notch,
    );

    final bar = Paint()..color = const Color(0xFF4285F4);
    canvas.drawRect(Rect.fromLTWH(s * 0.48, s * 0.42, s * 0.46, s * 0.16), bar);
  }

  @override
  bool shouldRepaint(covariant _GoogleLogoPainter oldDelegate) {
    return oldDelegate.backgroundColor != backgroundColor;
  }
}
