import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/area_style.dart';

Color get statsColor => areaStyles[AppArea.cooked]!.color;

/// A soft tint of the statistics colour for tracks and light bars.
Color statsSoft(BuildContext context) => Color.alphaBlend(
  statsColor.withValues(
    alpha: Theme.of(context).brightness == Brightness.dark ? 0.35 : 0.2,
  ),
  Theme.of(context).colorScheme.surface,
);

/// A rounded horizontal bar filled to [fraction] (0..1).
class StatBar extends StatelessWidget {
  const StatBar({super.key, required this.fraction, this.height = 6});

  final double fraction;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height / 2),
    child: LinearProgressIndicator(
      value: fraction.clamp(0.0, 1.0),
      minHeight: height,
      color: statsColor,
      backgroundColor: statsSoft(context),
    ),
  );
}

/// Vertical bars with a value above and a label below; the tallest is drawn in the full colour.
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    this.maxBarHeight = 110,
  });

  final List<int> values;
  final List<String> labels;
  final double maxBarHeight;

  @override
  Widget build(BuildContext context) {
    final max = values.fold(0, math.max);
    final soft = statsSoft(context);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < values.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${values[i]}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    key: Key('bar-$i'),
                    height: max == 0
                        ? 3
                        : math.max(3, maxBarHeight * values[i] / max),
                    decoration: BoxDecoration(
                      color: max > 0 && values[i] == max ? statsColor : soft,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(8),
                        bottom: Radius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A ring split in slices of [values] with [center] inside.
class Donut extends StatelessWidget {
  const Donut({
    super.key,
    required this.values,
    required this.colors,
    required this.center,
    this.size = 132,
  });

  final List<int> values;
  final List<Color> colors;
  final Widget center;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(
      painter: _DonutPainter(values, colors, statsSoft(context)),
      child: Center(child: center),
    ),
  );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.values, this.colors, this.track);

  final List<int> values;
  final List<Color> colors;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 22.0;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final total = values.fold(0, (a, b) => a + b);
    if (total == 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = track);
      return;
    }
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = math.pi * 2 * values[i] / total;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        paint..color = colors[i % colors.length],
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.values != values || old.colors != colors || old.track != track;
}

/// The colours of donut slices: the statistics red and its neighbours.
const donutColors = [
  Color(0xFFC0392B),
  Color(0xFFE07A5F),
  Color(0xFFF2B8A0),
  Color(0xFF8E2B20),
  Color(0xFFB5651D),
  Color(0xFF9C8581),
];

/// A small label that starts a block.
class StatsHeading extends StatelessWidget {
  const StatsHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        color: _readableRed(context),
      ),
    ),
  );
}

Color _readableRed(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? Color.lerp(statsColor, Colors.white, 0.5)!
    : statsColor;
