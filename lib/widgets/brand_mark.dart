import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Rounded sage badge containing a stylised rice grain.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 76, this.scaleShadow = false});

  final double size;

  /// When true, the drop shadow scales with [size] instead of using the
  /// default header proportions.
  final bool scaleShadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.sageLight, AppColors.sage],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [
          BoxShadow(
            color: AppColors.sage.withValues(alpha: 0.22),
            blurRadius: scaleShadow ? size * 0.45 : 34,
            offset: scaleShadow ? Offset(0, size * 0.18) : const Offset(0, 14),
          ),
        ],
      ),
      child: Center(
        child: CustomPaint(
          size: Size(size * 0.36, size * 0.54),
          painter: const _RiceGrainPainter(),
        ),
      ),
    );
  }
}

class _RiceGrainPainter extends CustomPainter {
  const _RiceGrainPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.save();
    canvas.translate(w / 2, h / 2);
    canvas.rotate(-0.34);

    final grain = Path()
      ..moveTo(0, -h * 0.47)
      ..cubicTo(w * 0.62, -h * 0.26, w * 0.54, h * 0.20, 0, h * 0.47)
      ..cubicTo(-w * 0.54, h * 0.20, -w * 0.62, -h * 0.26, 0, -h * 0.47)
      ..close();

    canvas.drawPath(
      grain,
      Paint()
        ..color = AppColors.navy
        ..style = PaintingStyle.fill,
    );

    final vein = Path()
      ..moveTo(0, -h * 0.30)
      ..quadraticBezierTo(w * 0.11, 0, 0, h * 0.33);

    canvas.drawPath(
      vein,
      Paint()
        ..color = AppColors.sage
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.075
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
