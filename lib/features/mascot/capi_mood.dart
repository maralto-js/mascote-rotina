import 'dart:async';

import 'package:flutter/foundation.dart';

/// Humor momentâneo do Capi.
enum CapiMood { idle, happy, thinking, sleeping, celebrating }

/// Estado único do mascote: humor, reações e sono por inatividade.
///
/// Um só controlador para o app inteiro evita que cada medalhão na tela
/// mantenha os próprios timers. Com [playful] desligado ele continua
/// respirando e piscando, mas não muda de humor.
class CapiController extends ChangeNotifier {
  CapiController({this.restAfter = const Duration(minutes: 4)});

  /// Instância do app. Os testes criam a própria com tempos curtos.
  static final CapiController instance = CapiController();

  /// Tempo sem interação até ele cochilar.
  final Duration restAfter;

  CapiMood _mood = CapiMood.idle;
  bool _playful = true;
  int _beat = 0;
  Timer? _revert;
  Timer? _rest;

  CapiMood get mood => _mood;

  /// Muda a cada reação: dois "feliz" seguidos ainda reiniciam a animação.
  int get beat => _beat;

  bool get playful => _playful;

  /// Ligado em Ajustes; desligar volta ele para o repouso.
  set playful(bool value) {
    if (value == _playful) return;
    _playful = value;
    _revert?.cancel();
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
  void pet() =>
      react(CapiMood.happy, hold: const Duration(milliseconds: 2600));

  void think() => react(CapiMood.thinking);

  void celebrate() =>
      react(CapiMood.celebrating, hold: const Duration(milliseconds: 2400));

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
    super.dispose();
  }
}
