import 'package:flutter/material.dart';

/// A custom-painted vector illustration of a classical university campus building
/// with pillars, clock pediment, roof flag, lawn path, and surrounding trees.
class CampusIllustration extends StatelessWidget {
  final double width;
  final double height;

  const CampusIllustration({
    super.key,
    this.width = 175,
    this.height = 115,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _CampusBuildingPainter(),
      ),
    );
  }
}

class _CampusBuildingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // ── 1. Front Lawn & Pathway ──
    final lawnPaint = Paint()
      ..color = const Color(0xFF4ADE80)
      ..style = PaintingStyle.fill;
    final lawnRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, h * 0.76, w, h * 0.24),
      const Radius.circular(8),
    );
    canvas.drawRRect(lawnRect, lawnPaint);

    final lawnDarkPaint = Paint()
      ..color = const Color(0xFF22C55E)
      ..style = PaintingStyle.fill;
    canvas.drawRect(Rect.fromLTWH(0, h * 0.88, w, h * 0.12), lawnDarkPaint);

    // Central white / slate pathway leading to steps
    final pathPaint = Paint()
      ..color = const Color(0xFFF8FAFC)
      ..style = PaintingStyle.fill;
    final pathOutline = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final pathway = Path()
      ..moveTo(w * 0.44, h * 0.74)
      ..lineTo(w * 0.56, h * 0.74)
      ..lineTo(w * 0.64, h)
      ..lineTo(w * 0.36, h)
      ..close();
    canvas.drawPath(pathway, pathPaint);
    canvas.drawPath(pathway, pathOutline);

    // ── 2. Surrounding Lush Trees ──
    _drawTrees(canvas, w, h);

    // ── 3. Base Steps ──
    final stepPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..style = PaintingStyle.fill;
    final stepOutline = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Lower step
    final step1 = Rect.fromLTWH(w * 0.28, h * 0.72, w * 0.44, h * 0.04);
    canvas.drawRect(step1, stepPaint);
    canvas.drawRect(step1, stepOutline);

    // Upper step
    final step2 = Rect.fromLTWH(w * 0.31, h * 0.69, w * 0.38, h * 0.035);
    canvas.drawRect(step2, stepPaint);
    canvas.drawRect(step2, stepOutline);

    // ── 4. Main Building Facade ──
    final wallPaint = Paint()
      ..color = const Color(0xFFF8FAFC)
      ..style = PaintingStyle.fill;
    final wallOutline = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    // Left Wing
    final leftWing = Rect.fromLTWH(w * 0.15, h * 0.36, w * 0.22, h * 0.34);
    canvas.drawRect(leftWing, wallPaint);
    canvas.drawRect(leftWing, wallOutline);

    // Right Wing
    final rightWing = Rect.fromLTWH(w * 0.63, h * 0.36, w * 0.22, h * 0.34);
    canvas.drawRect(rightWing, wallPaint);
    canvas.drawRect(rightWing, wallOutline);

    // Central Portico Body
    final centralBody = Rect.fromLTWH(w * 0.33, h * 0.29, w * 0.34, h * 0.41);
    canvas.drawRect(centralBody, wallPaint);
    canvas.drawRect(centralBody, wallOutline);

    // Roof Parapet / Cornice on Wings
    final roofPaint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..style = PaintingStyle.fill;
    canvas.drawRect(Rect.fromLTWH(w * 0.14, h * 0.33, w * 0.24, h * 0.035), roofPaint);
    canvas.drawRect(Rect.fromLTWH(w * 0.62, h * 0.33, w * 0.24, h * 0.035), roofPaint);

    // ── 5. Windows on Wings ──
    _drawWindows(canvas, leftWing.left + 5, leftWing.top + 6, leftWing.width - 10, leftWing.height - 12);
    _drawWindows(canvas, rightWing.left + 5, rightWing.top + 6, rightWing.width - 10, rightWing.height - 12);

    // ── 6. Central Entrance Doors ──
    final doorPaint = Paint()
      ..color = const Color(0xFF334155)
      ..style = PaintingStyle.fill;
    final doorRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.455, h * 0.48, w * 0.09, h * 0.21),
      topLeft: const Radius.circular(3),
      topRight: const Radius.circular(3),
    );
    canvas.drawRRect(doorRect, doorPaint);

    // Central window above door
    final transomPaint = Paint()
      ..color = const Color(0xFF93C5FD)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.46, h * 0.34, w * 0.08, h * 0.10),
        const Radius.circular(2),
      ),
      transomPaint,
    );

    // ── 7. Classical Pillars (6 Columns) ──
    final columnPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final columnShadow = Paint()
      ..color = const Color(0xFF94A3B8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    const columnCount = 6;
    final colSpan = w * 0.31;
    final colStart = w * 0.345;
    final colY = h * 0.29;
    final colH = h * 0.40;
    final colW = w * 0.024;

    for (int i = 0; i < columnCount; i++) {
      final cx = colStart + (i * (colSpan / (columnCount - 1)));
      // Base capital
      canvas.drawRect(Rect.fromLTWH(cx - 1.5, colY + colH - 2, colW + 3, 2), columnPaint);
      canvas.drawRect(Rect.fromLTWH(cx - 1.5, colY + colH - 2, colW + 3, 2), columnShadow);

      // Column shaft
      final colRect = Rect.fromLTWH(cx, colY, colW, colH);
      canvas.drawRect(colRect, columnPaint);
      canvas.drawRect(colRect, columnShadow);

      // Top capital
      canvas.drawRect(Rect.fromLTWH(cx - 1.5, colY, colW + 3, 2.5), columnPaint);
      canvas.drawRect(Rect.fromLTWH(cx - 1.5, colY, colW + 3, 2.5), columnShadow);
    }

    // ── 8. Classical Triangular Pediment ──
    final pedimentPath = Path()
      ..moveTo(w * 0.31, h * 0.29)
      ..lineTo(w * 0.50, h * 0.14)
      ..lineTo(w * 0.69, h * 0.29)
      ..close();

    canvas.drawPath(pedimentPath, wallPaint);
    canvas.drawPath(pedimentPath, wallOutline);

    // Pediment inner trim
    final innerPediment = Path()
      ..moveTo(w * 0.34, h * 0.28)
      ..lineTo(w * 0.50, h * 0.16)
      ..lineTo(w * 0.66, h * 0.28)
      ..close();
    canvas.drawPath(
      innerPediment,
      Paint()
        ..color = const Color(0xFFE2E8F0).withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // ── 9. Circular Clock in Pediment ──
    final clockCenter = Offset(w * 0.50, h * 0.22);
    final clockRadius = w * 0.035;

    // Clock Face
    canvas.drawCircle(clockCenter, clockRadius, Paint()..color = Colors.white);
    canvas.drawCircle(
      clockCenter,
      clockRadius,
      Paint()
        ..color = const Color(0xFF64748B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Clock Hands (pointing at ~10:10)
    final handPaint = Paint()
      ..color = const Color(0xFF334155)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    // Hour hand
    canvas.drawLine(
      clockCenter,
      Offset(clockCenter.dx - clockRadius * 0.45, clockCenter.dy - clockRadius * 0.45),
      handPaint,
    );
    // Minute hand
    canvas.drawLine(
      clockCenter,
      Offset(clockCenter.dx + clockRadius * 0.55, clockCenter.dy - clockRadius * 0.5),
      handPaint,
    );
    // Center point
    canvas.drawCircle(clockCenter, 1.2, handPaint);

    // ── 10. Flagpole & Light Blue Flag on Apex ──
    final polePaint = Paint()
      ..color = const Color(0xFF64748B)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.50, h * 0.14), Offset(w * 0.50, h * 0.04), polePaint);

    // Flag fluttering to right
    final flagPath = Path()
      ..moveTo(w * 0.50, h * 0.04)
      ..quadraticBezierTo(w * 0.54, h * 0.02, w * 0.59, h * 0.05)
      ..lineTo(w * 0.59, h * 0.10)
      ..quadraticBezierTo(w * 0.54, h * 0.07, w * 0.50, h * 0.09)
      ..close();

    final flagPaint = Paint()
      ..color = const Color(0xFF60A5FA)
      ..style = PaintingStyle.fill;
    canvas.drawPath(flagPath, flagPaint);
  }

  void _drawTrees(Canvas canvas, double w, double h) {
    // Left trees
    final t1 = Paint()..color = const Color(0xFF16A34A);
    final t2 = Paint()..color = const Color(0xFF22C55E);
    final t3 = Paint()..color = const Color(0xFF15803D);

    // Left cluster
    canvas.drawCircle(Offset(w * 0.10, h * 0.48), w * 0.075, t1);
    canvas.drawCircle(Offset(w * 0.04, h * 0.58), w * 0.065, t2);
    canvas.drawCircle(Offset(w * 0.13, h * 0.62), w * 0.060, t3);

    // Right cluster
    canvas.drawCircle(Offset(w * 0.90, h * 0.48), w * 0.075, t1);
    canvas.drawCircle(Offset(w * 0.96, h * 0.58), w * 0.065, t2);
    canvas.drawCircle(Offset(w * 0.87, h * 0.62), w * 0.060, t3);
  }

  void _drawWindows(Canvas canvas, double x, double y, double width, double height) {
    final winPaint = Paint()
      ..color = const Color(0xFF93C5FD)
      ..style = PaintingStyle.fill;
    final winFrame = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    const cols = 3;
    const rows = 2;
    final winW = (width - ((cols - 1) * 3)) / cols;
    final winH = (height - ((rows - 1) * 4)) / rows;

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final wx = x + (c * (winW + 3));
        final wy = y + (r * (winH + 4));
        final rect = Rect.fromLTWH(wx, wy, winW, winH);
        canvas.drawRect(rect, winPaint);
        canvas.drawRect(rect, winFrame);
        // Cross mullion
        canvas.drawLine(Offset(wx + winW / 2, wy), Offset(wx + winW / 2, wy + winH), winFrame);
        canvas.drawLine(Offset(wx, wy + winH / 2), Offset(wx + winW, wy + winH / 2), winFrame);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
