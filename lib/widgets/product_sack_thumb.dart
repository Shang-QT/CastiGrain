import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/product.dart';
import '../theme/app_theme.dart';

/// Illustrated rice-sack thumbnail used by the customer catalog and cart.
///
/// The app does not store product photography, so this draws a small, warm
/// sack illustration instead. The palette is stable per product name, which
/// keeps the same product recognizable between screens without inventing
/// marketing imagery.
class ProductSackThumb extends StatelessWidget {
  const ProductSackThumb({
    super.key,
    required this.productName,
    this.sackSize,
    this.width = 92,
    this.height = 106,
    this.borderRadius = 16,
    this.showSizeTag = true,
  });

  final String productName;
  final SackSize? sackSize;
  final double width;
  final double height;
  final double borderRadius;
  final bool showSizeTag;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _RiceSackPainter(seed: productName)),
          if (showSizeTag && sackSize != null)
            Positioned(
              right: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  sackSize!.label,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.caption,
                    fontWeight: AppFontWeights.medium,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RiceSackPainter extends CustomPainter {
  const _RiceSackPainter({required this.seed});

  final String seed;

  static const _palettes = <List<Color>>[
    [Color(0xFFF6EACD), Color(0xFFE3CB94), Color(0xFF7A5B12)],
    [Color(0xFFE5ECDD), Color(0xFFC9D9BF), Color(0xFF477A55)],
    [Color(0xFFF2E2D6), Color(0xFFDDBFAE), Color(0xFF8A5A3B)],
    [Color(0xFFE8E3D8), Color(0xFFD2C7B2), Color(0xFF6F6A61)],
    [Color(0xFFF5DFAE), Color(0xFFE3BF72), Color(0xFF7A5B12)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    var hash = 7;
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    final palette = _palettes[hash % _palettes.length];
    final paper = palette[0];
    final shade = palette[1];
    final labelInk = palette[2];

    final bagWidth = size.width * 0.58;
    final bagHeight = size.height * 0.71;
    final rect = Rect.fromLTWH(
      (size.width - bagWidth) / 2,
      size.height * 0.16,
      bagWidth,
      bagHeight,
    );

    final shadow = Rect.fromLTWH(
      size.width * 0.21,
      size.height * 0.86,
      size.width * 0.56,
      size.height * 0.08,
    );
    canvas.drawOval(
      shadow,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    final body = RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.circular(bagWidth * 0.14),
      topRight: Radius.circular(bagWidth * 0.14),
      bottomLeft: Radius.circular(bagWidth * 0.2),
      bottomRight: Radius.circular(bagWidth * 0.2),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [paper, shade],
        ).createShader(rect),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = labelInk.withValues(alpha: 0.16),
    );

    // Soft gusset along the right edge keeps the sack from reading as a flat
    // rectangle at thumbnail sizes.
    final gusset = Path()
      ..moveTo(rect.right - bagWidth * 0.14, rect.top + 3)
      ..lineTo(rect.right - 2, rect.top + bagHeight * 0.07)
      ..lineTo(rect.right - 2, rect.bottom - bagHeight * 0.1)
      ..lineTo(rect.right - bagWidth * 0.14, rect.bottom - 3)
      ..close();
    canvas.drawPath(
      gusset,
      Paint()..color = shade.withValues(alpha: 0.6),
    );

    final fold = Path()
      ..moveTo(rect.left - 1.5, rect.top + bagHeight * 0.05)
      ..lineTo(rect.right + 1.5, rect.top + bagHeight * 0.015)
      ..lineTo(rect.right + 1.5, rect.top + bagHeight * 0.14)
      ..lineTo(rect.left - 1.5, rect.top + bagHeight * 0.18)
      ..close();
    canvas.drawPath(fold, Paint()..color = paper);

    final foldLine = Paint()
      ..color = shade.withValues(alpha: 0.75)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(rect.left + 2, rect.top + bagHeight * 0.155),
      Offset(rect.right - 2, rect.top + bagHeight * 0.12),
      foldLine,
    );

    final labelRect = Rect.fromCenter(
      center: Offset(
        rect.center.dx,
        rect.center.dy + bagHeight * 0.04,
      ),
      width: bagWidth * 0.68,
      height: bagHeight * 0.4,
    );
    final labelRRect = RRect.fromRectAndRadius(
      labelRect,
      const Radius.circular(3),
    );
    canvas.drawRRect(
      labelRRect,
      Paint()..color = Colors.white.withValues(alpha: 0.82),
    );
    canvas.drawRRect(
      labelRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = labelInk.withValues(alpha: 0.28),
    );

    final linePaint = Paint()
      ..color = labelInk.withValues(alpha: 0.8)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final lineLeft = labelRect.left + labelRect.width * 0.18;
    final lineRight = labelRect.right - labelRect.width * 0.18;
    final lineStep = labelRect.height * 0.16;
    for (var i = 0; i < 3; i++) {
      final y = labelRect.top + labelRect.height * 0.26 + lineStep * i;
      canvas.drawLine(
        Offset(lineLeft, y),
        Offset(lineLeft + (lineRight - lineLeft) * (i == 1 ? 0.7 : 0.95), y),
        linePaint,
      );
    }

    // A tiny grain motif under the label text.
    final grain = Offset(
      labelRect.center.dx,
      labelRect.bottom - labelRect.height * 0.16,
    );
    canvas.drawOval(
      Rect.fromCenter(center: grain, width: 4.2, height: 2.5),
      Paint()..color = labelInk.withValues(alpha: 0.7),
    );
    canvas.save();
    canvas.translate(grain.dx + 3, grain.dy - 1);
    canvas.rotate(-math.pi / 5);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 4.2, height: 2.5),
      Paint()..color = labelInk.withValues(alpha: 0.45),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RiceSackPainter oldDelegate) =>
      oldDelegate.seed != seed;
}
