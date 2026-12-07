import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../db/app_database.dart';

/// Estado do backup, lido do Android.
class BackupInfo {
  const BackupInfo({
    required this.appVersion,
    required this.schemaVersion,
    required this.preImportAt,
    required this.preImportBytes,
    required this.lastExportAt,
  });

  final String? appVersion;
  final int schemaVersion;
  final DateTime? preImportAt;
  final int preImportBytes;
  final DateTime? lastExportAt;

  static const empty = BackupInfo(
    appVersion: null,
    schemaVersion: 0,
    preImportAt: null,
    preImportBytes: 0,
    lastExportAt: null,
  );

  factory BackupInfo.fromMap(Map<Object?, Object?> map) {
    final pre = map['preImportAt'] as int? ?? 0;
    final last = map['lastExportAt'] as int? ?? 0;
    return BackupInfo(
      appVersion: map['appVersion'] as String?,
      schemaVersion: map['schemaVersion'] as int? ?? 0,
      preImportAt: pre <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(pre),
      preImportBytes: map['preImportBytes'] as int? ?? 0,
      lastExportAt: last <= 0
          ? null
          : DateTime.fromMillisecondsSinceEpoch(last),
    );
  }
}

/// Arquivo escolhido e já validado pelo lado nativo.
class PickedBackup {
  const PickedBackup({
    required this.path,
    required this.schemaVersion,
    required this.bytes,
    required this.displayName,
  });

  final String path;
  final int schemaVersion;
  final int bytes;
  final String? displayName;

  factory PickedBackup.fromMap(Map<Object?, Object?> map) {
    final path = map['path'] as String? ?? '';
    if (path.isEmpty) {
      throw const BackupException('import', 'Backup sem arquivo.');
    }
    return PickedBackup(
      path: path,
      schemaVersion: map['schemaVersion'] as int? ?? 0,
      bytes: map['bytes'] as int? ?? 0,
      displayName: map['displayName'] as String?,
    );
  }
}

class BackupException implements Exception {
  const BackupException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

/// Exporta e importa o banco inteiro pelo seletor de arquivos do sistema.
///
/// A cópia consistente sai de `VACUUM INTO` (nunca de copiar o `.sqlite` com o
/// app aberto). A importação só acontece depois do nativo validar o arquivo e
/// de o banco atual ser guardado em `pre_import.db`.
abstract final class BackupService {
  static const _channel = MethodChannel('mascote/backup');

  static Future<BackupInfo> info() async {
    try {
      final map = await _channel.invokeMethod<Map<Object?, Object?>>('info');
      return map == null ? BackupInfo.empty : BackupInfo.fromMap(map);
    } on MissingPluginException {
      return BackupInfo.empty;
    } on PlatformException {
      return BackupInfo.empty;
    }
  }

  /// Gera a cópia e abre o seletor de salvamento. Devolve o nome sugerido ou
  /// `null` se o usuário cancelar.
  static Future<String?> export(AppDatabase database) async {
    final directory = await getApplicationSupportDirectory();
    final name = backupFileName(DateTime.now());
    final temp = File('${directory.path}/$name');
    try {
      if (await temp.exists()) await temp.delete();
      await database.customStatement('VACUUM INTO ?', [temp.path]);
      final saved = await _invoke<bool>('export', {
        'sourcePath': temp.path,
        'suggestedName': name,
      });
      return (saved ?? false) ? name : null;
    } on FileSystemException catch (error) {
      throw BackupException(
        'write',
        'Não foi possível preparar o backup: ${error.osError?.message ?? error.message}',
      );
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  /// Abre o seletor e valida o arquivo. `null` quando o usuário cancela.
  static Future<PickedBackup?> pickImport() async {
    final map = await _invoke<Map<Object?, Object?>>('pickImport', null);
    return map == null ? null : PickedBackup.fromMap(map);
  }

  /// Guarda uma cópia do banco atual e troca pelo backup escolhido.
  ///
  /// Em caso de sucesso o app reinicia sozinho (lado nativo).
  static Future<void> applyImport(
    AppDatabase database,
    PickedBackup backup,
  ) async {
    final directory = await getApplicationSupportDirectory();
    final pre = File('${directory.path}/pre_import.db');
    // Se o VACUUM falhar, nada é trocado: o banco atual continua valendo.
    if (await pre.exists()) await pre.delete();
    await database.customStatement('VACUUM INTO ?', [pre.path]);

    final ok = await _invoke<bool>('applyImport', {'path': backup.path});
    if (ok != true) {
      throw const BackupException('import', 'A importação não foi concluída.');
    }
  }

  /// Volta ao banco guardado antes da última importação.
  static Future<void> restorePreImport() async {
    final ok = await _invoke<bool>('restorePreImport', null);
    if (ok != true) {
      throw const BackupException('missing', 'Não há banco anterior guardado.');
    }
  }

  static Future<T?> _invoke<T>(
    String method,
    Map<String, Object?>? args,
  ) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      throw const BackupException(
        'unsupported',
        'O backup só funciona no Android.',
      );
    } on PlatformException catch (error) {
      throw BackupException(
        error.code,
        error.message ?? 'Não foi possível concluir o backup.',
      );
    }
  }
}

/// `mascote-2026-12-07-143052.db` — data e hora local, sem sobrescrever.
String backupFileName(DateTime now) {
  String two(int value) => value.toString().padLeft(2, '0');
  return 'mascote-${now.year}-${two(now.month)}-${two(now.day)}-'
      '${two(now.hour)}${two(now.minute)}${two(now.second)}.db';
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    final kb = bytes / 1024;
    return '${kb.toStringAsFixed(kb < 10 ? 1 : 0)} KB';
  }
  final mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} MB';
}
