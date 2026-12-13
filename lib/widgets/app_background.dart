import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Solid taupe-tinted application backdrop.
///
/// CastiGrain intentionally avoids gradients and decorative glows so content
/// and actions carry the visual hierarchy.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: AppColors.canvas, child: child);
  }
}
