import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../theme/colors.dart';
import '../theme/palette.dart';

class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.values, this.height = 96});

  final List<int> values;
  final double height;

  @override
  Widget build(BuildContext context) {
    final accent = LagerTheme.accentOf(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => CustomPaint(
          painter: _SparklinePainter(
            values: values,
            line: accent.color,
            fill: Color.alphaBlend(
              accent.soft,
              LagerColors.card.resolveFrom(context),
            ),
            progress: t,
          ),
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({
    required this.values,
    required this.line,
    required this.fill,
    required this.progress,
  });

  final List<int> values;
  final Color line;
  final Color fill;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final points = values.length == 1 ? [values.first, values.first] : values;
    final high = points.reduce(math.max).toDouble();
    final low = points.reduce(math.min).toDouble();
    final span = high - low == 0 ? 1.0 : high - low;
    const inset = 4.0;
    final usable = size.height - inset * 2;
    Offset at(int i) => Offset(
      size.width * i / (points.length - 1),
      inset +
          usable * (1 - (points[i] - low) / span) * progress +
          usable * (1 - progress),
    );

    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < points.length; i++) {
      final previous = at(i - 1);
      final current = at(i);
      final mid = (previous.dx + current.dx) / 2;
      path.cubicTo(mid, previous.dy, mid, current.dy, current.dx, current.dy);
    }
    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final last = at(points.length - 1);
    canvas.drawCircle(last, 5, Paint()..color = line);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.values != values ||
      old.line != line ||
      old.fill != fill ||
      old.progress != progress;
}
