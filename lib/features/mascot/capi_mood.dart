import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'capi_lines.dart';

/// Humor momentâneo do Capi.
enum CapiMood { idle, happy, thinking, sleeping, celebrating }

/// Estado único do mascote: humor, reações, fala e sono por inatividade.
///
/// Um só controlador para o app inteiro evita que cada medalhão na tela
/// mantenha os próprios timers. Com [playful] desligado ele continua
/// respirando e piscando, mas não muda de humor nem fala.
class CapiController extends ChangeNotifier {
  CapiController({
    this.restAfter = const Duration(minutes: 4),
    this.speakEvery = const Duration(minutes: 6),
    this.lineHold = const Duration(seconds: 6),
  });

  /// Instância do app. Os testes criam a própria com tempos curtos.
  static final CapiController instance = CapiController();

  /// Tempo sem interação até ele cochilar.
  final Duration restAfter;

  /// Intervalo mínimo entre duas falas espontâneas.
  final Duration speakEvery;

  /// Quanto tempo o balão de fala fica na tela.
  final Duration lineHold;

  CapiMood _mood = CapiMood.idle;
  bool _playful = true;
  int _beat = 0;
  Timer? _revert;
  Timer? _rest;
  Timer? _lineTimer;
  Timer? _speakCooldown;
  String? _line;
  String? _lastLine;
  final math.Random _random = math.Random();

  CapiMood get mood => _mood;

  /// Muda a cada reação: dois "feliz" seguidos ainda reiniciam a animação.
  int get beat => _beat;

  bool get playful => _playful;

  /// Fala atual do Capi, ou nulo quando ele está calado.
  String? get line => _line;

  /// Ligado em Ajustes; desligar volta ele para o repouso e cala a boca.
  set playful(bool value) {
    if (value == _playful) return;
    _playful = value;
    _revert?.cancel();
    hush();
    _set(CapiMood.idle);
    if (value) _scheduleRest();
  }

  /// Começa a contagem de inatividade (chamado ao abrir o app).
  void start() => _scheduleRest();

  /// Reação curta a um evento real do app.
  void react(
    CapiMood mood, {
    Duration hold = const Duration(milliseconds: 1800),
  }) {
    if (!_playful || mood == CapiMood.sleeping) return;
    _set(mood);
    _revert?.cancel();
    _revert = Timer(hold, () {
      if (_mood == mood) _set(CapiMood.idle);
    });
    _scheduleRest();
  }

  /// Carinho: toque longo no mascote.
  void pet() {
    react(CapiMood.happy, hold: const Duration(milliseconds: 2600));
    say(CapiLines.pet);
  }

  void think() => react(CapiMood.thinking);

  void celebrate() {
    react(CapiMood.celebrating, hold: const Duration(milliseconds: 2400));
    say(CapiLines.goalMet);
  }

  /// Fala uma das [options] por até [hold], respeitando [speakEvery].
  ///
  /// Devolve `false` quando a fala é descartada: reações desligadas, cooldown
  /// ativo ou lista vazia. Uma fala espontânea por período, como prometido.
  bool say(List<String> options, {Duration? hold}) {
    if (!_playful || options.isEmpty) return false;
    if (_speakCooldown?.isActive ?? false) return false;

    var pool = options.where((option) => option != _lastLine).toList();
    if (pool.isEmpty) pool = options;
    final next = pool[_random.nextInt(pool.length)];

    _lastLine = next;
    _line = next;
    _speakCooldown = Timer(speakEvery, () {});
    _lineTimer?.cancel();
    _lineTimer = Timer(hold ?? lineHold, hush);
    notifyListeners();
    return true;
  }

  /// Some com o balão antes do tempo (troca de assunto, reações desligadas).
  void hush() {
    _lineTimer?.cancel();
    _lineTimer = null;
    if (_line == null) return;
    _line = null;
    notifyListeners();
  }

  /// Acorda (toque, volta ao app) e reinicia a contagem.
  void wake() {
    if (_mood == CapiMood.sleeping) _set(CapiMood.idle);
    _scheduleRest();
  }

  /// Cochila depois de muito tempo sem interação.
  void rest() {
    if (!_playful || _mood == CapiMood.sleeping) return;
    _revert?.cancel();
    _set(CapiMood.sleeping);
  }

  void _scheduleRest() {
    _rest?.cancel();
    _rest = Timer(restAfter, rest);
  }

  void _set(CapiMood mood) {
    _mood = mood;
    _beat++;
    notifyListeners();
  }

  @override
  void dispose() {
    _revert?.cancel();
    _rest?.cancel();
    _lineTimer?.cancel();
    _speakCooldown?.cancel();
    super.dispose();
  }
}
