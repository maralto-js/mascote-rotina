import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mascote_rotina/core/db/app_database.dart';
import 'package:mascote_rotina/core/db/focus_dao.dart';

void main() {
  late AppDatabase db;
  late FocusDao dao;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dao = FocusDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('sessão começa aberta e fecha com a meta cumprida', () async {
    final session = await dao.startSession(goalPages: 20, startPages: 5);
    expect(session.endedAt, isNull);
    expect(session.goalPages, 20);
    expect(session.startPages, 5);

    await dao.finishSession(session.id, endPages: 25, reason: 'goal');

    final active = await dao.activeSession();
    expect(active, isNull);

    final closed = (await dao.watchSessions().first).single;
    expect(closed.completed, isTrue);
    expect(closed.endedReason, 'goal');
    expect(closed.endPages, 25);
    expect(closed.endedAt, isNotNull);
  });

  test('encerrar antes da meta não marca como cumprida', () async {
    final session = await dao.startSession(goalPages: 20, startPages: 0);
    await dao.finishSession(session.id, endPages: 3, reason: 'manual');

    final closed = (await dao.watchSessions().first).single;
    expect(closed.completed, isFalse);
    expect(closed.endedReason, 'manual');
  });

  test('histórico lista a sessão mais recente primeiro', () async {
    final first = await dao.startSession(goalPages: 20, startPages: 0);
    await dao.finishSession(first.id, endPages: 20, reason: 'goal');
    final second = await dao.startSession(goalPages: 20, startPages: 0);
    // O Drift guarda datas em segundos; força uma diferença real entre elas.
    await (db.update(
      db.focusSessions,
    )..where((s) => s.id.equals(second.id))).write(
      FocusSessionsCompanion(
        startedAt: Value(DateTime.now().add(const Duration(minutes: 1))),
      ),
    );

    final sessions = await dao.watchSessions().first;
    expect(sessions.first.id, second.id);
    expect(sessions.last.id, first.id);
  });

  test('minutos somam só sessões fechadas', () async {
    final closed = await dao.startSession(goalPages: 20, startPages: 0);
    await (db.update(
      db.focusSessions,
    )..where((s) => s.id.equals(closed.id))).write(
      FocusSessionsCompanion(
        startedAt: Value(DateTime.now().subtract(const Duration(minutes: 12))),
      ),
    );
    await dao.finishSession(closed.id, endPages: 20, reason: 'goal');
    await dao.startSession(goalPages: 20, startPages: 0);

    final minutes = await dao.minutesBetween(
      DateTime.now().subtract(const Duration(hours: 1)),
      DateTime.now().add(const Duration(hours: 1)),
    );
    expect(minutes, 12);
  });

  test('apps liberados sobrevivem como JSON e lixo é ignorado', () async {
    await dao.setAllowedPackages([
      ' com.whatsapp ',
      'com.google.android.apps.maps',
      'com.whatsapp',
    ]);

    final allowed = await dao.allowedPackages();
    expect(allowed, ['com.google.android.apps.maps', 'com.whatsapp']);
    expect(await dao.watchAllowedPackages().first, allowed);

    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: FocusDao.allowedKey,
            value: 'não é json',
          ),
        );
    expect(await dao.allowedPackages(), isEmpty);
  });
}
