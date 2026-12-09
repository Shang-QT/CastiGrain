import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Quiet taupe badge containing a stylised rice grain.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 76, this.scaleShadow = false});

  final double size;

  /// Retained for API compatibility with larger brand placements.
  final bool scaleShadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.taupe,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Center(
        child: CustomPaint(
          size: Size(size * 0.34, size * 0.52),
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
        ..color = AppColors.ink
        ..style = PaintingStyle.fill,
    );

    final vein = Path()
      ..moveTo(0, -h * 0.30)
      ..quadraticBezierTo(w * 0.11, 0, 0, h * 0.33);

    canvas.drawPath(
      vein,
      Paint()
        ..color = AppColors.taupe
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.075
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
