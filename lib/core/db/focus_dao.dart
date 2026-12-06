import 'dart:convert';

import 'package:drift/drift.dart';

import 'app_database.dart';
import 'tables.dart';

part 'focus_dao.g.dart';

/// Sessões de modo foco: histórico, sessão aberta e minutos para a revisão.
@DriftAccessor(tables: [FocusSessions, AppSettings])
class FocusDao extends DatabaseAccessor<AppDatabase> with _$FocusDaoMixin {
  FocusDao(super.db);

  Future<FocusSession> startSession({
    required int goalPages,
    required int startPages,
  }) {
    return into(focusSessions).insertReturning(
      FocusSessionsCompanion.insert(
        startedAt: DateTime.now(),
        goalPages: goalPages,
        startPages: Value(startPages),
      ),
    );
  }

  /// Fecha a sessão. `reason == 'goal'` marca a meta como cumprida.
  Future<void> finishSession(
    String id, {
    required int endPages,
    required String reason,
  }) {
    return (update(focusSessions)..where((s) => s.id.equals(id))).write(
      FocusSessionsCompanion(
        endedAt: Value(DateTime.now()),
        endPages: Value(endPages),
        completed: Value(reason == 'goal'),
        endedReason: Value(reason),
      ),
    );
  }

  /// Sessão que ficou aberta (serviço ainda rodando ou app morto no meio).
  Future<FocusSession?> activeSession() {
    return (select(focusSessions)
          ..where((s) => s.endedAt.isNull())
          ..orderBy([(s) => OrderingTerm.desc(s.startedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Stream<List<FocusSession>> watchSessions() {
    final query = select(focusSessions)
      ..orderBy([(s) => OrderingTerm.desc(s.startedAt)]);
    return query.watch();
  }

  Future<List<FocusSession>> sessionsBetween(DateTime start, DateTime end) {
    final query = select(focusSessions)
      ..where(
        (s) =>
            s.startedAt.isBiggerOrEqualValue(start) &
            s.startedAt.isSmallerThanValue(end),
      );
    return query.get();
  }

  // ------------------------------------------------------- apps liberados

  static const allowedKey = 'focus_allowed_apps';

  Future<List<String>> allowedPackages() async {
    final row = await (select(
      appSettings,
    )..where((s) => s.key.equals(allowedKey))).getSingleOrNull();
    return _decodePackages(row?.value);
  }

  Stream<List<String>> watchAllowedPackages() {
    return (select(appSettings)..where((s) => s.key.equals(allowedKey)))
        .watchSingleOrNull()
        .map((row) => _decodePackages(row?.value));
  }

  Future<void> setAllowedPackages(List<String> packages) {
    final clean =
        packages
            .map((p) => p.trim())
            .where((p) => p.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    return into(appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(key: allowedKey, value: jsonEncode(clean)),
    );
  }

  static List<String> _decodePackages(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is String && item.isNotEmpty) item,
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Minutos de foco fechados entre duas datas, para o retrato da revisão.
  Future<int> minutesBetween(DateTime start, DateTime end) async {
    final sessions = await sessionsBetween(start, end);
    var seconds = 0;
    for (final session in sessions) {
      final ended = session.endedAt;
      if (ended == null) continue;
      seconds += ended.difference(session.startedAt).inSeconds;
    }
    return seconds ~/ 60;
  }
}
