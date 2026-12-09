import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'capi_mood.dart';
import 'capi_painter.dart';

/// Capi em vetor: o mesmo rosto em qualquer escala.
///
/// Perfil inspirado nos emojis de capivara do Noto Emoji (Google) e do
/// Twemoji (Twitter): cabeça longa e baixa, focinho rombudo, orelha pequena
/// e olho alto. Paleta travada no documento do mascote: pelo #E3BE8F,
/// focinho #F3DDBE, contorno #4A342A, lenço #2F6F6A.
///
/// Com [framed] ele mora no medalhão circular; sem moldura aparece solto,
/// para ocupar o cabeçalho de um card sem parecer um adesivo ampliado.
/// Com [animated] ele respira, pisca e mexe a orelha; com [interactive],
/// os olhos seguem o dedo, toque curto acorda e toque longo faz carinho.
/// O humor vem de [CapiController], que o app alimenta nos eventos reais;
/// [mood] força uma expressão fixa sem mexer no controlador.
class CapiPortrait extends StatefulWidget {
  const CapiPortrait({
    super.key,
    this.size = 96,
    this.animated = true,
    this.interactive = true,
    this.framed = true,
    this.mood,
    this.label,
  });

  final double size;
  final bool animated;
  final bool interactive;
  final bool framed;

  /// Expressão fixa; nulo deixa o controlador mandar.
  final CapiMood? mood;

  /// Estado lido pelo TalkBack; sem ele, o Capi se apresenta.
  final String? label;

  @override
  State<CapiPortrait> createState() => _CapiPortraitState();
}

class _CapiPortraitState extends State<CapiPortrait>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _breath;
  late final AnimationController _blink;
  late final AnimationController _ear;
  late final AnimationController _lookCtrl;
  late final AnimationController _joy;

  late Animation<Offset> _lookAnim;
  final ValueNotifier<CapiMood> _mood = ValueNotifier(CapiMood.idle);
  final math.Random _random = math.Random();
  final CapiController _controller = CapiController.instance;

  Timer? _blinkTimer;
  Timer? _earTimer;
  Timer? _returnTimer;
  Timer? _petTimer;
  Offset _downAt = Offset.zero;
  int _seenBeat = 0;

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
    _joy = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _lookAnim = Tween<Offset>(
      begin: Offset.zero,
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _lookCtrl, curve: Curves.easeOutCubic),
    );

    _mood.value = _controller.mood;
    _seenBeat = _controller.beat;
    _controller.addListener(_onMoodChanged);
    WidgetsBinding.instance.addObserver(this);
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Fora da frente não há o que animar: solta o ticker até voltar.
    if (state != AppLifecycleState.resumed) {
      if (_running) _stop();
    } else if (_motion && !_running) {
      _start();
    }
  }

  Duration _breathFor(CapiMood mood) => switch (mood) {
    CapiMood.sleeping => const Duration(seconds: 9),
    CapiMood.happy => const Duration(milliseconds: 4200),
    CapiMood.celebrating => const Duration(milliseconds: 2600),
    _ => const Duration(seconds: 6),
  };

  void _onMoodChanged() {
    final mood = _controller.mood;
    final beat = _controller.beat;
    final changed = mood != _mood.value;
    _mood.value = mood;

    if (beat != _seenBeat) {
      _seenBeat = beat;
      if (mood == CapiMood.celebrating) _joy.forward(from: 0);
    }

    if (!changed) return;
    _breath.duration = _breathFor(mood);
    if (_running) {
      _breath.repeat();
      if (mood == CapiMood.sleeping) {
        _blinkTimer?.cancel();
        _earTimer?.cancel();
      } else {
        _scheduleBlink();
        _scheduleEar();
      }
    }
    if (mood != CapiMood.celebrating) {
      _joy.stop();
      _joy.value = 0;
    }
  }

  void _start() {
    _running = true;
    _breath.repeat();
    if (_mood.value != CapiMood.sleeping) {
      _scheduleBlink();
      _scheduleEar();
    }
  }

  void _stop() {
    _running = false;
    _blinkTimer?.cancel();
    _earTimer?.cancel();
    _returnTimer?.cancel();
    _petTimer?.cancel();
    _breath.stop();
    _blink.stop();
    _ear.stop();
    _lookCtrl.stop();
    _joy.stop();
    _breath.value = 0;
    _blink.value = 0;
    _ear.value = 0;
    _joy.value = 0;
    _lookCtrl.value = 1;
    _lookAnim = Tween<Offset>(
      begin: Offset.zero,
      end: Offset.zero,
    ).animate(_lookCtrl);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onMoodChanged);
    _blinkTimer?.cancel();
    _earTimer?.cancel();
    _returnTimer?.cancel();
    _petTimer?.cancel();
    _breath.dispose();
    _blink.dispose();
    _ear.dispose();
    _lookCtrl.dispose();
    _joy.dispose();
    _mood.dispose();
    super.dispose();
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    final delay = 3400 + _random.nextInt(3200);
    _blinkTimer = Timer(Duration(milliseconds: delay), () {
      if (!mounted || !_running) return;
      if (_mood.value != CapiMood.sleeping) _blinkNow();
      _scheduleBlink();
    });
  }

  void _scheduleEar() {
    _earTimer?.cancel();
    final delay = 6800 + _random.nextInt(4200);
    _earTimer = Timer(Duration(milliseconds: delay), () {
      if (!mounted || !_running) return;
      if (_mood.value != CapiMood.sleeping) _earNow();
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
    _controller.wake();
    _downAt = event.localPosition;
    _lookAt(event.localPosition);
    if (_motion) _blinkNow();
    _petTimer?.cancel();
    _petTimer = Timer(const Duration(milliseconds: 520), () {
      if (!mounted) return;
      // Toque parado: carinho, com o olho fechado de felicidade.
      _controller.pet();
    });
  }

  void _onPointerMove(PointerMoveEvent event) {
    if ((event.localPosition - _downAt).distance > 14) _petTimer?.cancel();
    _lookAt(event.localPosition);
  }

  void _onPointerUp(PointerEvent event) {
    _petTimer?.cancel();
    _controller.wake();
    _returnTimer?.cancel();
    _returnTimer = Timer(const Duration(milliseconds: 1300), () {
      _setLook(Offset.zero);
    });
  }

  String _label() {
    final mood = switch (widget.mood ?? _mood.value) {
      CapiMood.sleeping => 'Capi, cochilando',
      CapiMood.happy => 'Capi, feliz',
      CapiMood.thinking => 'Capi, pensando',
      CapiMood.celebrating => 'Capi, comemorando',
      CapiMood.idle => 'Capi, a capivara',
    };
    return widget.label ??
        (widget.interactive && _motion ? '$mood. Toque para interagir.' : mood);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final motion = widget.animated && !reduceMotion;

    Widget medallion = AnimatedBuilder(
      animation: Listenable.merge([
        _breath,
        _blink,
        _ear,
        _lookCtrl,
        _joy,
        _mood,
      ]),
      builder: (context, child) {
        final mood = widget.mood ?? _mood.value;
        final phase = _breath.value * math.pi * 2;
        final drift = math.sin(phase);
        final look = _lookAnim.value;
        final lookX = (look.dx + drift * 0.14).clamp(-1.0, 1.0);
        final lookY =
            (look.dy + math.sin(phase + 1.2) * 0.05).clamp(-1.0, 1.0);
        final sleeping = mood == CapiMood.sleeping;
        final breathScale =
            1 + (sleeping ? 0.008 : 0.012) * math.sin(phase);

        final joyT = _joy.value;
        final hop = motion && mood == CapiMood.celebrating
            ? math.sin(joyT * math.pi * 2).abs()
            : 0.0;
        final joy = mood == CapiMood.celebrating
            ? (motion ? math.sin(joyT * math.pi).clamp(0.0, 1.0) : 0.7)
            : 0.0;
        final rest = sleeping
            ? (motion ? 0.5 + 0.5 * math.sin(phase).abs() : 1.0)
            : 0.0;

        final art = CustomPaint(
          painter: CapiPainter(
            lookX: lookX,
            lookY: lookY,
            blink: _blink.value,
            ear: _ear.value,
            sway: motion ? math.sin(phase + 0.6) * 0.045 : 0,
            tilt: lookX * 0.06 + drift * 0.008,
            mood: mood,
            rest: rest,
            joy: joy,
          ),
          size: Size.square(widget.size),
        );

        final body = widget.framed
            ? Container(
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
                child: art,
              )
            : SizedBox(
                width: widget.size,
                height: widget.size,
                // Os ombros são desenhados além da caixa de 100 × 100.
                child: ClipRect(child: art),
              );

        return Transform.translate(
          offset: Offset(0, -2.4 * hop),
          child: Transform.scale(
            scaleX: motion ? breathScale * (1 + 0.02 * hop) : 1,
            scaleY: motion ? breathScale * (1 - 0.02 * hop) : 1,
            child: body,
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

    return AnimatedBuilder(
      animation: _mood,
      builder: (context, child) =>
          Semantics(image: true, label: _label(), child: child!),
      child: RepaintBoundary(child: medallion),
    );
  }
}
