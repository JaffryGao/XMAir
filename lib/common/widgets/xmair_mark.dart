import 'package:flutter/material.dart';

/// Minimalist audiobook brand mark for XMAir: an open-book horizon cradling
/// three balanced acoustic wave pillars inside a liquid-glass emblem.
class XMAirMark extends StatelessWidget {
  const XMAirMark({this.size = 28, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primary = colors.primary;
    final topColor = Color.lerp(primary, const Color(0xFF4CC3C8), 0.34)!;
    final bottomColor = Color.lerp(primary, const Color(0xFF0C2A36), 0.38)!;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topColor, primary, bottomColor],
          stops: const [0.0, 0.48, 1.0],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? 0.34 : 0.62),
          width: (size * 0.032).clamp(0.8, 2.0),
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: dark ? 0.34 : 0.26),
            blurRadius: size * 0.34,
            spreadRadius: -size * 0.04,
            offset: Offset(0, size * 0.10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.32 : 0.12),
            blurRadius: size * 0.18,
            offset: Offset(0, size * 0.05),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.28),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Subtle inner specular sheen
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.28),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                  stops: const [0.0, 0.46],
                ),
              ),
            ),
            CustomPaint(
              painter: _AudiobookEmblemPainter(),
            ),
          ],
        ),
      ),
    );
  }
}

class _AudiobookEmblemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = (w * 0.088).clamp(1.8, 10.0);

    final wavePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Three balanced acoustic pillars rising above the open book.
    final cx = w * 0.5;
    final leftX = cx - w * 0.165;
    final rightX = cx + w * 0.165;
    final baseWaveY = h * 0.54;

    canvas.drawLine(
      Offset(leftX, baseWaveY),
      Offset(leftX, h * 0.36),
      wavePaint..color = Colors.white.withValues(alpha: 0.86),
    );
    canvas.drawLine(
      Offset(cx, baseWaveY - h * 0.02),
      Offset(cx, h * 0.24),
      wavePaint..color = Colors.white,
    );
    canvas.drawLine(
      Offset(rightX, baseWaveY),
      Offset(rightX, h * 0.36),
      wavePaint..color = Colors.white.withValues(alpha: 0.86),
    );

    // Open-book wings cradling the sound waves.
    final bookPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.94)
      ..strokeWidth = stroke * 0.92
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final bookPath = Path()
      ..moveTo(w * 0.22, h * 0.62)
      ..quadraticBezierTo(w * 0.36, h * 0.60, cx, h * 0.72)
      ..quadraticBezierTo(w * 0.64, h * 0.60, w * 0.78, h * 0.62);
    canvas.drawPath(bookPath, bookPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
