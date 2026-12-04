import 'package:drift/drift.dart';

import 'app_database.dart';
import 'tables.dart';

part 'task_dao.g.dart';

@DriftAccessor(tables: [Tasks])
class TaskDao extends DatabaseAccessor<AppDatabase> with _$TaskDaoMixin {
  TaskDao(super.db);

  /// Todas as tarefas, mais recentes primeiro. O agrupamento por período é
  /// feito na tela, onde "hoje" depende do relógio local.
  Stream<List<Task>> watchAllTasks() {
    final query = select(tasks)
      ..orderBy([
        (t) => OrderingTerm.desc(t.createdAt),
      ]);
    return query.watch();
  }

  Future<Task> createTask({
    required String title,
    String? notes,
    DateTime? dueAt,
    String repeatKind = 'none',
    String? repeatDays,
    int? notifId,
  }) {
    return into(tasks).insertReturning(
      TasksCompanion.insert(
        title: title.trim(),
        notes: Value(_emptyToNull(notes)),
        dueAt: Value(dueAt),
        repeatKind: Value(repeatKind),
        repeatDays: Value(_emptyToNull(repeatDays)),
        notifId: Value(notifId),
      ),
    );
  }

  Future<void> updateTask(
    String id, {
    required String title,
    String? notes,
    DateTime? dueAt,
    String repeatKind = 'none',
    String? repeatDays,
  }) {
    return (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        title: Value(title.trim()),
        notes: Value(_emptyToNull(notes)),
        dueAt: Value(dueAt),
        repeatKind: Value(repeatKind),
        repeatDays: Value(_emptyToNull(repeatDays)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Marca ou desmarca a conclusão. A ação inversa limpa `completedAt`.
  Future<void> setCompleted(String id, bool completed) {
    return (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        completedAt: Value(completed ? DateTime.now() : null),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> deleteTask(String id) {
    return (delete(tasks)..where((t) => t.id.equals(id))).go();
  }

  static String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
