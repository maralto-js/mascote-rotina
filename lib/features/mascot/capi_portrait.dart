import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Capi em vetor, como medalhão.
///
/// Perfil inspirado nos emojis de capivara do Noto Emoji (Google) e do
/// Twemoji (Twitter): cabeça longa e baixa, focinho rombudo, orelha pequena
/// e olho alto. Paleta travada no documento do mascote: pelo #E3BE8F,
/// focinho #F3DDBE, contorno #4A342A, lenço #2F6F6A.
///
/// Com [animated] ele respira, pisca e mexe a orelha. Com [interactive],
/// os olhos seguem o dedo enquanto ele é tocado.
class CapiPortrait extends StatefulWidget {
  const CapiPortrait({
    super.key,
    this.size = 96,
    this.animated = true,
    this.interactive = true,
    this.label,
  });

  final double size;
  final bool animated;
  final bool interactive;

  /// Estado lido pelo TalkBack; sem ele, o Capi se apresenta.
  final String? label;

  @override
  State<CapiPortrait> createState() => _CapiPortraitState();
}

class _CapiPortraitState extends State<CapiPortrait>
    with TickerProviderStateMixin {
  late final AnimationController _breath;
  late final AnimationController _blink;
  late final AnimationController _ear;
  late final AnimationController _lookCtrl;

  late Animation<Offset> _lookAnim;
  final math.Random _random = math.Random();

  Timer? _blinkTimer;
  Timer? _earTimer;
  Timer? _returnTimer;

  bool _motion = false;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
    _blink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _ear = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _lookCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _lookAnim = Tween<Offset>(
      begin: Offset.zero,
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _lookCtrl, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final motion = widget.animated && !reduceMotion;
    if (motion == _motion) return;
    _motion = motion;
    if (motion) {
      _start();
    } else {
      _stop();
    }
  }

  void _start() {
    _running = true;
    _breath.repeat();
    _scheduleBlink();
    _scheduleEar();
  }

  void _stop() {
    _running = false;
    _blinkTimer?.cancel();
    _earTimer?.cancel();
    _returnTimer?.cancel();
    _breath.stop();
    _blink.stop();
    _ear.stop();
    _lookCtrl.stop();
    _breath.value = 0;
    _blink.value = 0;
    _ear.value = 0;
    _lookCtrl.value = 1;
    _lookAnim = Tween<Offset>(
      begin: Offset.zero,
      end: Offset.zero,
    ).animate(_lookCtrl);
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _earTimer?.cancel();
    _returnTimer?.cancel();
    _breath.dispose();
    _blink.dispose();
    _ear.dispose();
    _lookCtrl.dispose();
    super.dispose();
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    final delay = 3400 + _random.nextInt(3200);
    _blinkTimer = Timer(Duration(milliseconds: delay), () {
      if (!mounted || !_running) return;
      _blinkNow();
      _scheduleBlink();
    });
  }

  void _scheduleEar() {
    _earTimer?.cancel();
    final delay = 6800 + _random.nextInt(4200);
    _earTimer = Timer(Duration(milliseconds: delay), () {
      if (!mounted || !_running) return;
      _earNow();
      _scheduleEar();
    });
  }

  void _blinkNow() {
    _blink.forward(from: 0).then((_) {
      if (mounted && _running) _blink.reverse();
    });
  }

  void _earNow() {
    _ear.forward(from: 0).then((_) {
      if (mounted && _running) _ear.reverse();
    });
  }

  void _lookAt(Offset local) {
    if (!_motion || !widget.interactive) return;
    final nx = ((local.dx / widget.size) * 2 - 1).clamp(-1.0, 1.0);
    final ny = ((local.dy / widget.size) * 2 - 1).clamp(-1.0, 1.0);
    _setLook(Offset(nx, ny));
    _returnTimer?.cancel();
    _returnTimer = Timer(const Duration(milliseconds: 1300), () {
      _setLook(Offset.zero);
    });
  }

  void _setLook(Offset target) {
    if (!mounted) return;
    final current = _lookAnim.value;
    _lookAnim = Tween<Offset>(begin: current, end: target).animate(
      CurvedAnimation(parent: _lookCtrl, curve: Curves.easeOutCubic),
    );
    _lookCtrl.forward(from: 0);
  }

  void _onPointerDown(PointerDownEvent event) {
    _lookAt(event.localPosition);
    if (_motion) {
      _blinkNow();
      _earNow();
    }
  }

  void _onPointerMove(PointerMoveEvent event) => _lookAt(event.localPosition);

  void _onPointerUp(PointerEvent event) {
    _returnTimer?.cancel();
    _returnTimer = Timer(const Duration(milliseconds: 1300), () {
      _setLook(Offset.zero);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final motion = widget.animated && !reduceMotion;

    Widget medallion = AnimatedBuilder(
      animation: Listenable.merge([_breath, _blink, _ear, _lookCtrl]),
      builder: (context, child) {
        final phase = _breath.value * math.pi * 2;
        final drift = math.sin(phase);
        final look = _lookAnim.value;
        final lookX = (look.dx + drift * 0.14).clamp(-1.0, 1.0);
        final lookY =
            (look.dy + math.sin(phase + 1.2) * 0.05).clamp(-1.0, 1.0);
        final breathScale = 1 + 0.012 * math.sin(phase);

        return Transform.scale(
          scale: motion ? breathScale : 1,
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
            child: CustomPaint(
              painter: _CapiPainter(
                lookX: lookX,
                lookY: lookY,
                blink: _blink.value,
                ear: _ear.value,
                sway: motion ? math.sin(phase + 0.6) * 0.045 : 0,
                tilt: lookX * 0.06 + drift * 0.008,
              ),
              size: Size.square(widget.size),
            ),
          ),
        );
      },
    );

    if (widget.interactive && motion) {
      medallion = Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerUp,
        onPointerCancel: _onPointerUp,
        child: medallion,
      );
    }

    final label =
        widget.label ??
        (widget.interactive && motion
            ? 'Capi, a capivara. Toque para interagir.'
            : 'Capi, a capivara');

    return Semantics(
      image: true,
      label: label,
      child: RepaintBoundary(child: medallion),
    );
  }
}

class _CapiPainter extends CustomPainter {
  const _CapiPainter({
    this.lookX = 0,
    this.lookY = 0,
    this.blink = 0,
    this.ear = 0,
    this.sway = 0,
    this.tilt = 0,
  });

  final double lookX;
  final double lookY;
  final double blink;
  final double ear;
  final double sway;
  final double tilt;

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

    // Cabeça gira em torno do pescoço; o corpo e a faixa ficam parados.
    canvas.save();
    canvas.translate(50, 66);
    canvas.rotate(tilt);
    canvas.translate(-50, -66);
    _paintEar(canvas);
    _paintHead(canvas);
    _paintSnout(canvas);
    _paintFace(canvas);
    canvas.restore();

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

  /// Orelha pequena, no alto e para trás. Gira um pouco no twitch.
  void _paintEar(Canvas canvas) {
    final angle = math.sin(math.pi * ear) * 0.12;
    canvas.save();
    canvas.translate(29, 32);
    canvas.rotate(angle);
    canvas.translate(-29, -32);

    final earPath = Path()
      ..moveTo(24.5, 33.5)
      ..cubicTo(21.5, 27, 23.5, 21, 28.2, 21)
      ..cubicTo(33, 21, 35.4, 26.5, 34.6, 32.5)
      ..close();
    _shape(canvas, earPath, _fur, stroke: 2.2);

    final inner = Path()
      ..moveTo(27.2, 30.8)
      ..cubicTo(25.6, 26.6, 26.6, 23.6, 28.4, 23.6)
      ..cubicTo(30.5, 23.6, 31.8, 26.8, 31.5, 30.2)
      ..close();
    canvas.drawPath(inner, _fill(_earInner));

    canvas.restore();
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

  /// Focinho claro no canto direito, sem contorno.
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

    // Olho alto: segue o toque, pisca e mantém o brilho.
    final eyeX = 59 + lookX * 2.4;
    final eyeY = 39.5 + lookY * 1.6;
    final open = (1 - blink * 0.97).clamp(0.04, 1.0);

    canvas.save();
    canvas.translate(eyeX, eyeY);
    canvas.scale(1, open);
    canvas.drawCircle(Offset.zero, 3.1, _fill(_eye));
    canvas.drawCircle(
      const Offset(-1.1, -1.1),
      1,
      _fill(const Color(0xFFFFF8EC)),
    );
    canvas.restore();

    if (blink > 0.45) {
      final closed = Path()
        ..moveTo(eyeX - 3.6, eyeY)
        ..quadraticBezierTo(eyeX, eyeY + 0.8, eyeX + 3.6, eyeY);
      canvas.drawPath(closed, _stroke(1.3));
    } else {
      final lid = Path()
        ..moveTo(eyeX - 4.2, eyeY - 1.7)
        ..cubicTo(
          eyeX - 2.4,
          eyeY - 3.7,
          eyeX + 2.4,
          eyeY - 3.7,
          eyeX + 4.2,
          eyeY - 1.7,
        );
      canvas.drawPath(lid, _stroke(1.3));
    }

    // Tufo curto no alto da cabeça.
    final tuft = Path()
      ..moveTo(42, 26.5)
      ..cubicTo(42.6, 23.2, 44, 22.4, 44.8, 25.4)
      ..cubicTo(45.4, 22.6, 46.8, 22.6, 47.4, 25.2)
      ..cubicTo(48.2, 23, 49.4, 23.6, 49.8, 26.4);
    canvas.drawPath(tuft, _stroke(1.9));
  }

  /// Nó do lenço à esquerda, com uma leve ondulação.
  void _paintKnot(Canvas canvas) {
    canvas.save();
    canvas.translate(29, 71.5);
    canvas.rotate(sway);
    canvas.translate(-29, -71.5);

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

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CapiPainter oldDelegate) =>
      oldDelegate.lookX != lookX ||
      oldDelegate.lookY != lookY ||
      oldDelegate.blink != blink ||
      oldDelegate.ear != ear ||
      oldDelegate.sway != sway ||
      oldDelegate.tilt != tilt;
}
