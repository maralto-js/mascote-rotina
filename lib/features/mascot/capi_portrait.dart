import 'package:material_ui/material_ui.dart';

/// Capi em vetor, como medalhão.
///
/// Perfil inspirado nos emojis de capivara do Noto Emoji (Google) e do
/// Twemoji (Twitter): cabeça longa e baixa, focinho rombudo, orelha pequena
/// e olho alto. Paleta travada no documento do mascote: pelo #E3BE8F,
/// focinho #F3DDBE, contorno #4A342A, lenço #2F6F6A.
class CapiPortrait extends StatefulWidget {
  const CapiPortrait({
    super.key,
    this.size = 96,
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
              color: const Color(0xFF4A342A).withValues(alpha: 0.12),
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
  static const _furShade = Color(0xFFC99C6C);
  static const _furLight = Color(0xFFF0D3AC);
  static const _muzzle = Color(0xFFF3DDBE);
  static const _earInner = Color(0xFFD8AD7C);
  static const _outline = Color(0xFF4A342A);
  static const _eye = Color(0xFF2A1F1A);
  static const _scarf = Color(0xFF2F6F6A);
  static const _scarfDark = Color(0xFF24534F);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 100;
    canvas.save();
    canvas.scale(scale, scale);

    _paintShoulders(canvas);
    _paintScarfBand(canvas);
    _paintEar(canvas);
    _paintHead(canvas);
    _paintSnout(canvas);
    _paintFace(canvas);
    _paintKnot(canvas);

    canvas.restore();
  }

  Paint _fill(Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;

  Paint _stroke(double width, [Color color = _outline]) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..isAntiAlias = true;

  void _shape(Canvas canvas, Path path, Color fill, {double stroke = 2.2}) {
    canvas.drawPath(path, _fill(fill));
    canvas.drawPath(path, _stroke(stroke));
  }

  /// Peito e ombros, cortados pelo medalhão.
  void _paintShoulders(Canvas canvas) {
    final body = Path()
      ..moveTo(11, 101)
      ..lineTo(11, 89)
      ..cubicTo(11, 80.5, 20, 75, 31, 74)
      ..lineTo(69, 74)
      ..cubicTo(80, 75, 89, 80.5, 89, 89)
      ..lineTo(89, 101)
      ..close();
    _shape(canvas, body, _fur, stroke: 2.4);
  }

  /// Lenço em volta do pescoço. A cabeça cobre a parte de cima.
  void _paintScarfBand(Canvas canvas) {
    final band = Path()
      ..moveTo(25, 58)
      ..cubicTo(25, 54.5, 32, 52.5, 41, 52.5)
      ..lineTo(59, 52.5)
      ..cubicTo(68, 52.5, 75, 54.5, 75, 58)
      ..lineTo(75, 69)
      ..cubicTo(75, 72.5, 68, 74.5, 59, 74.5)
      ..lineTo(41, 74.5)
      ..cubicTo(32, 74.5, 25, 72.5, 25, 69)
      ..close();
    _shape(canvas, band, _scarf, stroke: 2.2);

    final fold = Path()
      ..moveTo(28, 71)
      ..cubicTo(35, 73.8, 45, 74.6, 50, 74.6)
      ..cubicTo(55, 74.6, 65, 73.8, 72, 71);
    canvas.drawPath(fold, _stroke(1.4, _scarfDark));
  }

  /// Orelha pequena, no alto e para trás.
  void _paintEar(Canvas canvas) {
    final ear = Path()
      ..moveTo(24.5, 33.5)
      ..cubicTo(21.5, 27, 23.5, 21, 28.2, 21)
      ..cubicTo(33, 21, 35.4, 26.5, 34.6, 32.5)
      ..close();
    _shape(canvas, ear, _fur, stroke: 2.2);

    final inner = Path()
      ..moveTo(27.2, 30.8)
      ..cubicTo(25.6, 26.6, 26.6, 23.6, 28.4, 23.6)
      ..cubicTo(30.5, 23.6, 31.8, 26.8, 31.5, 30.2)
      ..close();
    canvas.drawPath(inner, _fill(_earInner));
  }

  /// Cabeça longa e baixa: topo quase reto, focinho à direita.
  void _paintHead(Canvas canvas) {
    final head = Path()
      ..moveTo(23, 31)
      ..cubicTo(31, 26, 43, 25, 55, 26)
      ..cubicTo(69, 27, 79.5, 32, 83.5, 39)
      ..cubicTo(87, 44.5, 87.5, 50.5, 85.5, 56)
      ..cubicTo(83.5, 61.5, 77, 65, 68, 65.5)
      ..lineTo(31, 65.5)
      ..cubicTo(22, 65.5, 15.5, 60, 14, 52.5)
      ..cubicTo(12.5, 45, 15, 37, 23, 31)
      ..close();
    _shape(canvas, head, _fur, stroke: 2.5);

    // Luz vinda de cima e sombra sob a mandíbula, presas à cabeça.
    canvas.save();
    canvas.clipPath(head);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(50, 28), width: 76, height: 20),
      _fill(_furLight.withValues(alpha: 0.55)),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(50, 70), width: 88, height: 24),
      _fill(_furShade.withValues(alpha: 0.40)),
    );
    canvas.restore();
  }

  /// Focinho claro no canto direito, sem contorno: a capivara não tem
  /// uma máscara desenhada no rosto, só um focinho rombudo e claro.
  void _paintSnout(Canvas canvas) {
    final snout = Path()
      ..moveTo(64, 38)
      ..cubicTo(73, 37, 81, 41, 84, 46.5)
      ..cubicTo(86.5, 51.5, 85, 57.5, 81, 61)
      ..cubicTo(76, 65, 68, 65.5, 63, 62.5)
      ..cubicTo(67, 56, 68, 46, 64, 38)
      ..close();
    canvas.drawPath(snout, _fill(_muzzle));
  }

  void _paintFace(Canvas canvas) {
    // Narina única no perfil, rente à ponta do focinho.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(82.5, 46.5), width: 3.8, height: 2.6),
      _fill(_outline),
    );

    // Boca curta, com o canto caído de quem está relaxado.
    final mouth = Path()
      ..moveTo(84.5, 54)
      ..cubicTo(85, 57.5, 82.5, 60, 78.5, 60.5)
      ..cubicTo(76, 60.8, 74, 60, 73, 59);
    canvas.drawPath(mouth, _stroke(1.6));

    // Olho alto, com brilho e pálpebra.
    canvas.drawCircle(const Offset(59, 39.5), 3.1, _fill(_eye));
    canvas.drawCircle(
      const Offset(57.9, 38.4),
      1,
      _fill(const Color(0xFFFFF8EC)),
    );
    final lid = Path()
      ..moveTo(54.8, 37.8)
      ..cubicTo(56.6, 35.8, 61.4, 35.8, 63.2, 37.8);
    canvas.drawPath(lid, _stroke(1.3));

    // Tufo curto no alto da cabeça.
    final tuft = Path()
      ..moveTo(42, 26.5)
      ..cubicTo(42.6, 23.2, 44, 22.4, 44.8, 25.4)
      ..cubicTo(45.4, 22.6, 46.8, 22.6, 47.4, 25.2)
      ..cubicTo(48.2, 23, 49.4, 23.6, 49.8, 26.4);
    canvas.drawPath(tuft, _stroke(1.9));
  }

  void _paintKnot(Canvas canvas) {
    // Nó do lenço à esquerda, como no documento do mascote.
    canvas.drawCircle(const Offset(29, 71.5), 5.3, _fill(_scarfDark));
    canvas.drawCircle(const Offset(29, 71.5), 5.3, _stroke(2));

    final tailA = Path()
      ..moveTo(26.5, 75.5)
      ..cubicTo(24, 80, 22, 85, 21.5, 89.5)
      ..lineTo(26, 87.6)
      ..lineTo(28, 90.8)
      ..lineTo(30, 84)
      ..cubicTo(31, 80.5, 31.5, 77.5, 31, 76)
      ..close();
    _shape(canvas, tailA, _scarf, stroke: 2);

    final tailB = Path()
      ..moveTo(31.5, 76)
      ..cubicTo(31, 80, 31.5, 83.5, 33, 86.5)
      ..lineTo(35.2, 84.2)
      ..cubicTo(35.2, 81.5, 34.5, 78, 34, 76.5)
      ..close();
    _shape(canvas, tailB, _scarf, stroke: 2);
  }

  @override
  bool shouldRepaint(covariant _CapiPainter oldDelegate) => false;
}
