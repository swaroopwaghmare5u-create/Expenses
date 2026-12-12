import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Zero-overhead 90Hz CustomPainter daily spending curve wrapped in RepaintBoundary.
class SpendingTrendChart extends StatelessWidget {
  const SpendingTrendChart({
    super.key,
    required this.dailyTotals,
    required this.daysInMonth,
    required this.accentColor,
  });

  final Map<int, double> dailyTotals;
  final int daysInMonth;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: 110,
        width: double.infinity,
        child: CustomPaint(
          painter: _TrendPainter(
            dailyTotals: dailyTotals,
            daysInMonth: daysInMonth,
            accentColor: accentColor,
            gridColor: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.25),
          ),
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.dailyTotals,
    required this.daysInMonth,
    required this.accentColor,
    required this.gridColor,
  });

  final Map<int, double> dailyTotals;
  final int daysInMonth;
  final Color accentColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height * 0.5), Offset(size.width, size.height * 0.5), gridPaint);
    canvas.drawLine(Offset(0, size.height - 1), Offset(size.width, size.height - 1), gridPaint);

    if (daysInMonth <= 1) return;

    double maxVal = 1.0;
    for (final v in dailyTotals.values) {
      if (v > maxVal) maxVal = v;
    }

    final Path linePath = Path();
    final Path fillPath = Path();
    final double stepX = size.width / (daysInMonth - 1);

    for (int day = 1; day <= daysInMonth; day++) {
      final double x = (day - 1) * stepX;
      final double val = dailyTotals[day] ?? 0.0;
      final double y = size.height - 8 - ((val / maxVal) * (size.height - 16));
      if (day == 1) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        final double prevX = (day - 2) * stepX;
        final double prevVal = dailyTotals[day - 1] ?? 0.0;
        final double prevY = size.height - 8 - ((prevVal / maxVal) * (size.height - 16));
        final double cx = (prevX + x) / 2;
        linePath.cubicTo(cx, prevY, cx, y, x, y);
        fillPath.cubicTo(cx, prevY, cx, y, x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final Paint fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accentColor.withValues(alpha: 0.28),
          accentColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final Paint strokePaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.dailyTotals != dailyTotals || old.accentColor != accentColor;
}

class DonutSlice {
  const DonutSlice({required this.label, required this.value, required this.color});
  final String label;
  final double value;
  final Color color;
}

class CategoryDonutChart extends StatelessWidget {
  const CategoryDonutChart({super.key, required this.slices, this.size = 170});

  final List<DonutSlice> slices;
  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _DonutPainter(
            slices: slices,
            emptyColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.slices, required this.emptyColor});

  final List<DonutSlice> slices;
  final Color emptyColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = math.min(size.width, size.height) / 2 - 12;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    final double total = slices.fold(0.0, (s, e) => s + e.value);
    if (total <= 0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = emptyColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 22,
      );
      return;
    }

    double startAngle = -math.pi / 2;
    for (final s in slices) {
      final double sweep = (s.value / total) * math.pi * 2;
      canvas.drawArc(
        rect,
        startAngle,
        sweep - 0.03,
        false,
        Paint()
          ..color = s.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 22
          ..strokeCap = StrokeCap.round,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.slices != slices;
}

class TransactionHeatmapGrid extends StatelessWidget {
  const TransactionHeatmapGrid({
    super.key,
    required this.dailyTotals,
    required this.daysInMonth,
    required this.baseColor,
  });

  final Map<int, double> dailyTotals;
  final int daysInMonth;
  final Color baseColor;

  @override
  Widget build(BuildContext context) {
    double maxVal = 1.0;
    for (final v in dailyTotals.values) {
      if (v > maxVal) maxVal = v;
    }
    final Color empty = Theme.of(context).colorScheme.surfaceContainerHighest;

    return RepaintBoundary(
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: daysInMonth,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 10,
          crossAxisSpacing: 5,
          mainAxisSpacing: 5,
        ),
        itemBuilder: (context, index) {
          final int day = index + 1;
          final double val = dailyTotals[day] ?? 0.0;
          final double intensity = val <= 0 ? 0.0 : (0.25 + 0.75 * (val / maxVal)).clamp(0.25, 1.0);
          return Tooltip(
            message: 'Day $day: ${val.toStringAsFixed(0)}',
            child: Container(
              decoration: BoxDecoration(
                color: val <= 0 ? empty : baseColor.withValues(alpha: intensity),
                borderRadius: BorderRadius.circular(5),
              ),
              alignment: Alignment.center,
              child: Text(
                '$day',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: intensity > 0.55 ? Colors.white : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
