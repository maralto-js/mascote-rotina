import 'package:flutter/services.dart';

/// Estado do serviço de foco, lido do Android.
class FocusStatus {
  const FocusStatus({
    required this.running,
    required this.goalPages,
    required this.remaining,
    required this.emergencyUsedToday,
    required this.emergencyLeftToday,
    required this.overlayVisible,
    required this.emergencyUntil,
  });

  final bool running;
  final int goalPages;
  final int remaining;
  final int emergencyUsedToday;
  final int emergencyLeftToday;
  final bool overlayVisible;
  final DateTime? emergencyUntil;

  static const idle = FocusStatus(
    running: false,
    goalPages: 20,
    remaining: 20,
    emergencyUsedToday: 0,
    emergencyLeftToday: 2,
    overlayVisible: false,
    emergencyUntil: null,
  );

  factory FocusStatus.fromMap(Map<Object?, Object?> map) {
    final until = map['emergencyUntil'] as int? ?? 0;
    return FocusStatus(
      running: map['running'] as bool? ?? false,
      goalPages: map['goalPages'] as int? ?? 20,
      remaining: map['remaining'] as int? ?? 0,
      emergencyUsedToday: map['emergencyUsedToday'] as int? ?? 0,
      emergencyLeftToday: map['emergencyLeftToday'] as int? ?? 0,
      overlayVisible: map['overlayVisible'] as bool? ?? false,
      emergencyUntil: until <= 0
          ? null
          : DateTime.fromMillisecondsSinceEpoch(until),
    );
  }

  int get donePages => (goalPages - remaining).clamp(0, goalPages);
  double get progress =>
      goalPages <= 0 ? 0 : (donePages / goalPages).clamp(0.0, 1.0);
}

/// Permissões que o modo foco precisa do sistema.
class FocusPermissions {
  const FocusPermissions({
    required this.usageAccess,
    required this.overlay,
    required this.notifications,
    required this.batteryUnrestricted,
  });

  final bool usageAccess;
  final bool overlay;
  final bool notifications;
  final bool batteryUnrestricted;

  static const missing = FocusPermissions(
    usageAccess: false,
    overlay: false,
    notifications: false,
    batteryUnrestricted: false,
  );

  /// As duas que realmente impedem o bloqueio de funcionar.
  bool get ready => usageAccess && overlay;

  factory FocusPermissions.fromMap(Map<Object?, Object?> map) {
    return FocusPermissions(
      usageAccess: map['usageAccess'] as bool? ?? false,
      overlay: map['overlay'] as bool? ?? false,
      notifications: map['notifications'] as bool? ?? false,
      batteryUnrestricted: map['batteryUnrestricted'] as bool? ?? false,
    );
  }
}

/// Um app instalado que pode entrar na lista de exceções.
class FocusApp {
  const FocusApp({required this.packageName, required this.label});

  final String packageName;
  final String label;

  factory FocusApp.fromMap(Map<Object?, Object?> map) {
    return FocusApp(
      packageName: map['package'] as String? ?? '',
      label: map['label'] as String? ?? '',
    );
  }
}

/// Falha ao iniciar o foco, com o código que a UI usa para pedir a permissão.
class FocusException implements Exception {
  const FocusException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

/// Ponte com o serviço nativo `FocusBlockerService`.
abstract final class FocusBridge {
  static const _channel = MethodChannel('mascote/focus');

  static Future<FocusStatus> status() async {
    try {
      final map = await _channel.invokeMethod<Map<Object?, Object?>>('status');
      return map == null ? FocusStatus.idle : FocusStatus.fromMap(map);
    } on MissingPluginException {
      return FocusStatus.idle;
    } on PlatformException {
      return FocusStatus.idle;
    }
  }

  static Future<FocusPermissions> permissions() async {
    try {
      final map = await _channel.invokeMethod<Map<Object?, Object?>>(
        'permissions',
      );
      return map == null
          ? FocusPermissions.missing
          : FocusPermissions.fromMap(map);
    } on MissingPluginException {
      return FocusPermissions.missing;
    } on PlatformException {
      return FocusPermissions.missing;
    }
  }

  static Future<List<FocusApp>> installedApps() async {
    try {
      final list = await _channel.invokeMethod<List<Object?>>('installedApps');
      return [
        for (final item in list ?? const <Object?>[])
          if (item is Map<Object?, Object?>) FocusApp.fromMap(item),
      ];
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  /// Inicia a sessão. Lança [FocusException] quando falta permissão.
  static Future<void> start({
    required int goalPages,
    required int remaining,
    required List<String> allowed,
  }) async {
    try {
      await _channel.invokeMethod<bool>('start', {
        'goalPages': goalPages,
        'remaining': remaining,
        'allowed': allowed,
      });
    } on MissingPluginException {
      throw const FocusException(
        'unsupported',
        'O modo foco só funciona no Android.',
      );
    } on PlatformException catch (error) {
      throw FocusException(
        error.code,
        error.message ?? 'Não foi possível iniciar o foco.',
      );
    }
  }

  static Future<void> stop() async {
    await _safe('stop');
  }

  /// Chamado pelo leitor a cada página contada, para o serviço liberar a meta.
  static Future<void> updateRemaining(int remaining) async {
    try {
      await _channel.invokeMethod<bool>('updateRemaining', {
        'remaining': remaining.clamp(0, 9999),
      });
    } on MissingPluginException {
      // Desktop/teste: sem serviço.
    } on PlatformException {
      // Serviço já parou; nada a fazer.
    }
  }

  static Future<int> setAllowed(List<String> packages) async {
    try {
      return await _channel.invokeMethod<int>('setAllowed', {
            'packages': packages,
          }) ??
          0;
    } on MissingPluginException {
      return 0;
    } on PlatformException {
      return 0;
    }
  }

  static Future<bool> grantEmergency(int minutes) async {
    try {
      return await _channel.invokeMethod<bool>('grantEmergency', {
            'minutes': minutes.clamp(1, 10),
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> requestNotifications() async {
    try {
      return await _channel.invokeMethod<bool>('requestNotifications') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> openUsageAccess() => _safe('openUsageAccess');
  static Future<void> openOverlaySettings() => _safe('openOverlaySettings');
  static Future<void> openNotificationSettings() =>
      _safe('openNotificationSettings');
  static Future<void> openBatterySettings() => _safe('openBatterySettings');

  static Future<void> _safe(String method) async {
    try {
      await _channel.invokeMethod<Object?>(method);
    } on MissingPluginException {
      // Sem canal nativo.
    } on PlatformException {
      // A tela de ajustes não abriu; o usuário chega lá manualmente.
    }
  }
}
