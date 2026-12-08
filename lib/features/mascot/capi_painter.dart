import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'capi_mood.dart';

/// Desenha o Capi em vetor, num quadrado de 100 × 100.
///
/// O humor entra só como expressão: olho, boca, orelha, inclinação e dois
/// enfeites desenhados no próprio vetor — "z" quando dorme e faíscas quando
/// comemora. Nada de asset novo.
class CapiPainter extends CustomPainter {
  const CapiPainter({
    this.lookX = 0,
    this.lookY = 0,
    this.blink = 0,
    this.ear = 0,
    this.sway = 0,
    this.tilt = 0,
    this.mood = CapiMood.idle,
    this.rest = 0,
    this.joy = 0,
  });

  final double lookX;
  final double lookY;
  final double blink;
  final double ear;
  final double sway;
  final double tilt;
  final CapiMood mood;

  /// 0..1: intensidade dos "z" do sono.
  final double rest;

  /// 0..1: progresso da celebração (faíscas).
  final double joy;

  static const _fur = Color(0xFFE3BE8F);
  static const _furShade = Color(0xFFC99C6C);
  static const _furLight = Color(0xFFF0D3AC);
  static const _muzzle = Color(0xFFF3DDBE);
  static const _earInner = Color(0xFFD8AD7C);
  static const _outline = Color(0xFF4A342A);
  static const _eye = Color(0xFF2A1F1A);
  static const _scarf = Color(0xFF2F6F6A);
  static const _scarfDark = Color(0xFF24534F);
  static const _sparkle = Color(0xFFCE9A4B);

  bool get _eyesClosed =>
      mood == CapiMood.happy ||
      mood == CapiMood.celebrating ||
      mood == CapiMood.sleeping;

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
    canvas.rotate(tilt + _moodTilt);
    canvas.translate(-50, -66);
    _paintEar(canvas);
    _paintHead(canvas);
    _paintSnout(canvas);
    _paintFace(canvas);
    canvas.restore();

    _paintKnot(canvas);
    if (mood == CapiMood.sleeping) _paintZs(canvas);
    if (joy > 0) _paintSparkles(canvas);

    canvas.restore();
  }

  double get _moodTilt => switch (mood) {
    CapiMood.sleeping => 0.055,
    CapiMood.thinking => -0.05,
    CapiMood.celebrating => math.sin(joy * math.pi * 2) * 0.03,
    _ => 0,
  };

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
  ///
  /// Caída quando dorme, em pé quando está feliz ou comemorando.
  void _paintEar(Canvas canvas) {
    final twitch = math.sin(math.pi * ear) * 0.12;
    final angle = switch (mood) {
      CapiMood.sleeping => 0.17 + twitch * 0.4,
      CapiMood.happy || CapiMood.celebrating => -0.15 + twitch,
      _ => twitch,
    };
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

    _paintMouth(canvas);
    _paintEye(canvas);

    // Tufo curto no alto da cabeça.
    final tuft = Path()
      ..moveTo(42, 26.5)
      ..cubicTo(42.6, 23.2, 44, 22.4, 44.8, 25.4)
      ..cubicTo(45.4, 22.6, 46.8, 22.6, 47.4, 25.2)
      ..cubicTo(48.2, 23, 49.4, 23.6, 49.8, 26.4);
    canvas.drawPath(tuft, _stroke(1.9));
  }

  void _paintMouth(Canvas canvas) {
    switch (mood) {
      case CapiMood.happy:
        final smile = Path()
          ..moveTo(84.2, 55)
          ..cubicTo(83.8, 60.8, 79.5, 63.2, 74.5, 61.2)
          ..cubicTo(73, 60.6, 72, 59.6, 71.5, 58.6);
        canvas.drawPath(smile, _stroke(1.8));
      case CapiMood.celebrating:
        final open = Path()
          ..moveTo(83.6, 55.5)
          ..cubicTo(83.2, 61, 79, 63.6, 75, 61.8)
          ..cubicTo(78.5, 59.6, 82, 58, 83.6, 55.5)
          ..close();
        canvas.drawPath(open, _fill(_eye));
      case CapiMood.thinking:
        final flat = Path()
          ..moveTo(84, 57.5)
          ..cubicTo(82, 58.4, 79, 58.3, 77, 57.4);
        canvas.drawPath(flat, _stroke(1.5));
      case CapiMood.sleeping:
      case CapiMood.idle:
        final mouth = Path()
          ..moveTo(84.5, 54)
          ..cubicTo(85, 57.5, 82.5, 60, 78.5, 60.5)
          ..cubicTo(76, 60.8, 74, 60, 73, 59);
        canvas.drawPath(mouth, _stroke(mood == CapiMood.idle ? 1.6 : 1.4));
    }
  }

  void _paintEye(Canvas canvas) {
    final eyeX = 59 + lookX * 2.4;
    final eyeY = 39.5 + lookY * 1.6;

    if (_eyesClosed) {
      final closed = Path();
      if (mood == CapiMood.sleeping) {
        closed
          ..moveTo(eyeX - 3.4, eyeY + 0.2)
          ..quadraticBezierTo(eyeX, eyeY + 1.9, eyeX + 3.4, eyeY + 0.2);
      } else {
        closed
          ..moveTo(eyeX - 3.8, eyeY + 1.5)
          ..quadraticBezierTo(eyeX, eyeY - 3.2, eyeX + 3.8, eyeY + 1.5);
      }
      canvas.drawPath(closed, _stroke(mood == CapiMood.sleeping ? 1.4 : 1.8));
      return;
    }

    if (blink > 0.45) {
      final closed = Path()
        ..moveTo(eyeX - 3.6, eyeY)
        ..quadraticBezierTo(eyeX, eyeY + 0.8, eyeX + 3.6, eyeY);
      canvas.drawPath(closed, _stroke(1.3));
      return;
    }

    final open = (1 - blink * 0.97).clamp(0.04, 1.0);
    final thinking = mood == CapiMood.thinking;
    final pupilX = eyeX + (thinking ? -0.9 : 0);
    final pupilY = eyeY + (thinking ? -1.3 : 0);
    final radius = thinking ? 2.7 : 3.1;

    canvas.save();
    canvas.translate(pupilX, pupilY);
    canvas.scale(1, open);
    canvas.drawCircle(Offset.zero, radius, _fill(_eye));
    canvas.drawCircle(
      const Offset(-1.1, -1.1),
      1,
      _fill(const Color(0xFFFFF8EC)),
    );
    canvas.restore();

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

    if (thinking) {
      final brow = Path()
        ..moveTo(eyeX - 4.6, eyeY - 5.6)
        ..quadraticBezierTo(eyeX - 0.4, eyeY - 7.2, eyeX + 3.8, eyeY - 5.2);
      canvas.drawPath(brow, _stroke(1.2));
    }
  }

  /// Três "z" subindo, no alto à direita, quando ele cochila.
  void _paintZs(Canvas canvas) {
    final alpha = (0.22 + 0.5 * rest).clamp(0.0, 0.8);
    final color = _outline.withValues(alpha: alpha);
    _z(canvas, const Offset(63.5, 19), 5.4, color);
    _z(canvas, const Offset(71.5, 13), 4.0, color);
    _z(canvas, const Offset(77.5, 8.5), 2.9, color);
  }

  void _z(Canvas canvas, Offset center, double side, Color color) {
    final half = side / 2;
    final glyph = Path()
      ..moveTo(center.dx - half, center.dy - half)
      ..lineTo(center.dx + half, center.dy - half)
      ..lineTo(center.dx - half, center.dy + half)
      ..lineTo(center.dx + half, center.dy + half);
    canvas.drawPath(glyph, _stroke(math.max(1.1, side * 0.22), color));
  }

  /// Faíscas curtas em volta da cabeça durante a comemoração.
  void _paintSparkles(Canvas canvas) {
    final alpha = (0.9 * joy).clamp(0.0, 0.9);
    final color = _sparkle.withValues(alpha: alpha);
    final grow = 0.7 + 0.3 * joy;
    _sparkleAt(canvas, const Offset(18, 24), 4.4 * grow, color);
    _sparkleAt(canvas, const Offset(81, 25), 3.6 * grow, color);
    _sparkleAt(canvas, const Offset(13, 55), 2.9 * grow, color);
  }

  void _sparkleAt(Canvas canvas, Offset c, double r, Color color) {
    final waist = r * 0.2;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + waist, c.dy - waist, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + waist, c.dy + waist, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - waist, c.dy + waist, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - waist, c.dy - waist, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, _fill(color));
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
  bool shouldRepaint(covariant CapiPainter oldDelegate) =>
      oldDelegate.lookX != lookX ||
      oldDelegate.lookY != lookY ||
      oldDelegate.blink != blink ||
      oldDelegate.ear != ear ||
      oldDelegate.sway != sway ||
      oldDelegate.tilt != tilt ||
      oldDelegate.mood != mood ||
      oldDelegate.rest != rest ||
      oldDelegate.joy != joy;
}
