import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../theme/palette.dart';

class LagerMark extends StatefulWidget {
  const LagerMark({
    super.key,
    required this.color,
    this.size = 120,
    this.face = false,
    this.bounce = false,
  });

  final Color color;
  final double size;
  final bool face;
  final bool bounce;

  @override
  State<LagerMark> createState() => _LagerMarkState();
}

class _LagerMarkState extends State<LagerMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.bounce || widget.face) _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final accent = LagerAccent('', widget.color);
    return Semantics(
      image: true,
      label: 'Lager',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = still ? 0.0 : _controller.value;
          final hop = widget.bounce ? math.sin(t * math.pi * 2).abs() * 6 : 0.0;
          final blink = widget.face && t > 0.92 && t < 0.97;
          return Transform.translate(
            offset: Offset(0, -hop),
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: _MarkPainter(
                body: widget.color,
                lip: accent.lip,
                on: accent.on,
                face: widget.face,
                blink: blink,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({
    required this.body,
    required this.lip,
    required this.on,
    required this.face,
    required this.blink,
  });

  final Color body;
  final Color lip;
  final Color on;
  final bool face;
  final bool blink;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final lipOffset = s * 0.05;

    Path house(double dy) => Path()
      ..moveTo(s * 0.5, s * 0.08 + dy)
      ..lineTo(s * 0.94, s * 0.36 + dy)
      ..quadraticBezierTo(s * 0.96, s * 0.38 + dy, s * 0.96, s * 0.42 + dy)
      ..lineTo(s * 0.96, s * 0.86 + dy)
      ..quadraticBezierTo(s * 0.96, s * 0.9 + dy, s * 0.92, s * 0.9 + dy)
      ..lineTo(s * 0.08, s * 0.9 + dy)
      ..quadraticBezierTo(s * 0.04, s * 0.9 + dy, s * 0.04, s * 0.86 + dy)
      ..lineTo(s * 0.04, s * 0.42 + dy)
      ..quadraticBezierTo(s * 0.04, s * 0.38 + dy, s * 0.06, s * 0.36 + dy)
      ..close();

    canvas.drawPath(house(lipOffset), Paint()..color = lip);
    canvas.drawPath(house(0), Paint()..color = body);

    final door = RRect.fromLTRBAndCorners(
      s * 0.3,
      s * 0.56,
      s * 0.7,
      s * 0.9,
      topLeft: Radius.circular(s * 0.05),
      topRight: Radius.circular(s * 0.05),
    );
    canvas.drawRRect(door, Paint()..color = on.withValues(alpha: 0.22));
    final slat = Paint()
      ..color = on.withValues(alpha: 0.5)
      ..strokeWidth = s * 0.03
      ..strokeCap = StrokeCap.round;
    for (final y in [0.66, 0.74, 0.82]) {
      canvas.drawLine(Offset(s * 0.36, s * y), Offset(s * 0.64, s * y), slat);
    }

    final eye = Paint()..color = on;
    if (face) {
      for (final x in [0.38, 0.62]) {
        final center = Offset(s * x, s * 0.42);
        if (blink) {
          canvas.drawLine(
            center - Offset(s * 0.035, 0),
            center + Offset(s * 0.035, 0),
            slat..color = on,
          );
        } else {
          canvas.drawOval(
            Rect.fromCenter(center: center, width: s * 0.07, height: s * 0.09),
            eye,
          );
        }
      }
    } else {
      canvas.drawCircle(Offset(s * 0.5, s * 0.4), s * 0.05, eye);
    }
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) =>
      old.body != body ||
      old.lip != lip ||
      old.on != on ||
      old.face != face ||
      old.blink != blink;
}
