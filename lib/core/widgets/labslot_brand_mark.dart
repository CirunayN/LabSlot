import 'package:flutter/material.dart';

/// Vector LabSlot brand emblem matching the native launcher icon:
/// an Electric Violet-to-Indigo gradient squircle featuring three rounded
/// workstation slot tiles and a quadratic-Bezier 4-point active slot sparkle.
class LabSlotBrandMark extends StatelessWidget {
  final double size;
  final double? borderRadius;
  final List<Color>? gradientColors;
  final bool showShadow;

  const LabSlotBrandMark({
    super.key,
    this.size = 38,
    this.borderRadius,
    this.gradientColors,
    this.showShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? (size * 0.29);
    final colors =
        gradientColors ??
        const [Color(0xFF7366FF), Color(0xFF5B4CF5), Color(0xFF3A2BE0)];

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: colors[1].withValues(alpha: 0.28),
                  blurRadius: size * 0.34,
                  offset: Offset(0, size * 0.14),
                ),
              ]
            : null,
      ),
      child: CustomPaint(
        painter: _LabSlotGlyphPainter(),
      ),
    );
  }
}

class _LabSlotGlyphPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final box = s * 0.52;
    final left = (size.width - box) / 2.0;
    final top = (size.height - box) / 2.0;

    final gap = box * 0.135;
    final tile = (box - gap) / 2.0;
    final tileRadius = Radius.circular(tile * 0.30);

    final whitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // 3 solid workstation slot tiles (Top-Left, Bottom-Left, Bottom-Right)
    final slots = <Offset>[
      Offset(left, top),
      Offset(left, top + tile + gap),
      Offset(left + tile + gap, top + tile + gap),
    ];

    for (final pos in slots) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(pos.dx, pos.dy, tile, tile),
          tileRadius,
        ),
        whitePaint,
      );
    }

    // Top-Right active slot: curved 4-point sparkle + northeast satellite spark
    final trX = left + tile + gap;
    final trY = top;
    canvas.drawPath(
      _sparkPath(
        cx: trX + tile * 0.48,
        cy: trY + tile * 0.52,
        outerR: tile * 0.52,
        waistRatio: 0.18,
      ),
      whitePaint,
    );

    final glintPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.94)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.drawPath(
      _sparkPath(
        cx: trX + tile * 0.88,
        cy: trY + tile * 0.14,
        outerR: tile * 0.165,
        waistRatio: 0.22,
      ),
      glintPaint,
    );
  }

  Path _sparkPath({
    required double cx,
    required double cy,
    required double outerR,
    required double waistRatio,
  }) {
    final k = outerR * waistRatio;
    return Path()
      ..moveTo(cx, cy - outerR)
      ..quadraticBezierTo(cx + k, cy - k, cx + outerR, cy)
      ..quadraticBezierTo(cx + k, cy + k, cx, cy + outerR)
      ..quadraticBezierTo(cx - k, cy + k, cx - outerR, cy)
      ..quadraticBezierTo(cx - k, cy - k, cx, cy - outerR)
      ..close();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
