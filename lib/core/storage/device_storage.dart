import 'package:flutter/services.dart';

/// Ponte pequena com o Android para dados que o Flutter não expõe:
/// espaço livre e manter a tela ligada durante a leitura.
abstract final class DeviceStorage {
  static const _channel = MethodChannel('mascote/storage');

  /// Bytes livres no armazenamento interno, ou `null` se indisponível
  /// (testes, desktop, plugin ausente).
  static Future<int?> freeBytes() async {
    try {
      return await _channel.invokeMethod<int>('freeBytes');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<void> setKeepScreenOn(bool value) async {
    try {
      await _channel.invokeMethod<void>('setKeepScreenOn', value);
    } on MissingPluginException {
      // Sem canal nativo: não é erro em testes ou desktop.
    } on PlatformException {
      // Falha silenciosa: a leitura continua, só não mantém a tela ligada.
    }
  }
}
