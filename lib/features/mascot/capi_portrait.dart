import 'package:material_ui/material_ui.dart';

/// Capi em vetor, como medalhão. Paleta travada no documento do mascote:
/// pelo #E3BE8F, focinho #F3DDBE, contorno #4A342A, lenço #2F6F6A.
class CapiPortrait extends StatefulWidget {
  const CapiPortrait({
    super.key,
    this.size = 88,
    this.animated = true,
  });

  final double size;
  final bool animated;

  @override
  State<CapiPortrait> createState() => _CapiPortraitState();
}

class _CapiPortraitState extends State<CapiPortrait>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    _scale = Tween<double>(begin: 0.985, end: 1.015).animate(
      CurvedAnimation(parent: _breath, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion || !widget.animated) {
      _breath.stop();
      _breath.value = 0.5;
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final scale = (reduceMotion || !widget.animated)
        ? const AlwaysStoppedAnimation<double>(1)
        : _scale;

    return Semantics(
      image: true,
      label: 'Capi, a capivara',
      child: RepaintBoundary(
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFBF6EE),
            border: Border.all(
              color: const Color(0xFF4A342A).withValues(alpha: 0.14),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: ScaleTransition(
            scale: scale,
            child: CustomPaint(
              painter: const _CapiPainter(),
              size: Size.square(widget.size),
            ),
          ),
        ),
      ),
    );
  }
}

class _CapiPainter extends CustomPainter {
  const _CapiPainter();

  static const _fur = Color(0xFFE3BE8F);
  static const _muzzle = Color(0xFFF3DDBE);
  static const _outline = Color(0xFF4A342A);
  static const _eye = Color(0xFF2A1F1A);
  static const _scarf = Color(0xFF2F6F6A);
  static const _scarfDark = Color(0xFF24534F);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 100;
    canvas.save();
    canvas.scale(scale, scale);

    _paintBody(canvas);
    _paintScarfBand(canvas);
    _paintEars(canvas);
    _paintHead(canvas);
    _paintMuzzle(canvas);
    _paintEyes(canvas);
    _paintKnot(canvas);
    _paintTuft(canvas);

    canvas.restore();
  }

  Paint _fill(Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.fill;

  Paint _stroke(double width) => Paint()
    ..color = _outline
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  void _shape(Canvas canvas, Path path, Color fill, {double stroke = 2.4}) {
    canvas.drawPath(path, _fill(fill));
    canvas.drawPath(path, _stroke(stroke));
  }

  void _paintBody(Canvas canvas) {
    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(6, 74, 88, 44),
          const Radius.circular(28),
        ),
      );
    _shape(canvas, body, _fur, stroke: 2.6);
  }

  void _paintScarfBand(Canvas canvas) {
    final band = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(23, 69, 54, 14),
          const Radius.circular(7),
        ),
      );
    _shape(canvas, band, _scarf, stroke: 2.2);

    final tail = Path()
      ..moveTo(29, 79)
      ..quadraticBezierTo(20, 84, 16, 96)
      ..quadraticBezierTo(23, 97, 29, 91)
      ..quadraticBezierTo(34, 87, 35, 80)
      ..close();
    _shape(canvas, tail, _scarf, stroke: 2.2);
  }

  void _paintEars(Canvas canvas) {
    for (final left in const [21.0, 64.0]) {
      final ear = Path()
        ..addOval(Rect.fromLTWH(left, 13, 15, 16));
      _shape(canvas, ear, _fur, stroke: 2.2);
      canvas.drawOval(
        Rect.fromLTWH(left + 4, 17, 7, 8),
        _fill(_muzzle),
      );
    }
  }

  void _paintHead(Canvas canvas) {
    final head = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(20, 18, 60, 61),
          const Radius.circular(22),
        ),
      );
    _shape(canvas, head, _fur, stroke: 2.6);
  }

  void _paintMuzzle(Canvas canvas) {
    final muzzle = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(30, 44, 40, 29),
          const Radius.circular(13),
        ),
      );
    _shape(canvas, muzzle, _muzzle, stroke: 2.2);

    final nostril = _fill(_outline);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(44, 56), width: 4, height: 3),
      nostril,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(56, 56), width: 4, height: 3),
      nostril,
    );

    final mouth = Path()
      ..moveTo(45.5, 62)
      ..quadraticBezierTo(50, 66, 54.5, 62);
    canvas.drawPath(mouth, _stroke(1.6));
  }

  void _paintEyes(Canvas canvas) {
    for (final x in const [38.5, 61.5]) {
      canvas.drawCircle(Offset(x, 37), 3.4, _fill(_eye));
      canvas.drawCircle(
        Offset(x - 1.1, 35.9),
        1.05,
        _fill(const Color(0xFFFFF8EC)),
      );
    }
  }

  void _paintKnot(Canvas canvas) {
    canvas.drawCircle(const Offset(27.5, 79), 5.2, _fill(_scarfDark));
    canvas.drawCircle(const Offset(27.5, 79), 5.2, _stroke(1.8));
  }

  void _paintTuft(Canvas canvas) {
    final tuft = Path()
      ..moveTo(45, 18)
      ..quadraticBezierTo(47, 12.5, 50, 17)
      ..quadraticBezierTo(52, 12.5, 55, 18);
    canvas.drawPath(tuft, _stroke(2.2));
  }

  @override
  bool shouldRepaint(covariant _CapiPainter oldDelegate) => false;
}
