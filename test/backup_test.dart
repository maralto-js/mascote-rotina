import 'package:flutter_test/flutter_test.dart';
import 'package:mascote_rotina/core/backup/backup_service.dart';

void main() {
  test('nome do backup tem data, hora e extensão .db', () {
    final name = backupFileName(DateTime(2026, 12, 7, 14, 30, 5));
    expect(name, 'mascote-2026-12-07-143005.db');
    expect(name.endsWith('.db'), isTrue);
  });

  test('dois backups no mesmo dia não colidem', () {
    final first = backupFileName(DateTime(2026, 12, 7, 8, 0, 0));
    final second = backupFileName(DateTime(2026, 12, 7, 8, 0, 1));
    expect(first, isNot(second));
  });

  test('tamanho é legível em B, KB e MB', () {
    expect(formatBytes(512), '512 B');
    expect(formatBytes(2048), '2.0 KB');
    expect(formatBytes(10 * 1024 * 1024), '10 MB');
  });

  test('info ignora datas zero e lê a versão do app', () {
    final info = BackupInfo.fromMap({
      'appVersion': '0.5.0',
      'schemaVersion': 4,
      'preImportAt': 0,
      'preImportBytes': 0,
      'lastExportAt': 1765032000000,
    });
    expect(info.appVersion, '0.5.0');
    expect(info.schemaVersion, 4);
    expect(info.preImportAt, isNull);
    expect(info.lastExportAt, isNotNull);
    expect(info.preImportBytes, 0);
  });

  test('arquivo escolhido sem caminho é recusado', () {
    expect(
      () => PickedBackup.fromMap({'path': '', 'schemaVersion': 4}),
      throwsA(isA<BackupException>()),
    );
    final picked = PickedBackup.fromMap({
      'path': '/data/files/import_pending.db',
      'schemaVersion': 4,
      'bytes': 2048,
      'displayName': 'mascote.db',
    });
    expect(picked.schemaVersion, 4);
    expect(picked.displayName, 'mascote.db');
  });
}
