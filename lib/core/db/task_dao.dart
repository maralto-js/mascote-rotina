import 'package:drift/drift.dart';

import 'app_database.dart';
import 'tables.dart';

part 'task_dao.g.dart';

@DriftAccessor(tables: [Tasks, Projects])
class TaskDao extends DatabaseAccessor<AppDatabase> with _$TaskDaoMixin {
  TaskDao(super.db);

  /// Todas as tarefas, mais recentes primeiro. O agrupamento por período é
  /// feito na tela, onde "hoje" depende do relógio local.
  Stream<List<Task>> watchAllTasks() {
    final query = select(tasks)
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    return query.watch();
  }

  /// Só o que foi triado: a caixa de entrada e o "algum dia" têm telas próprias.
  Stream<List<Task>> watchActiveTasks() {
    final query = select(tasks)
      ..where((t) => t.bucket.equals('active'))
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    return query.watch();
  }

  Future<Task> createTask({
    required String title,
    String? notes,
    DateTime? dueAt,
    String repeatKind = 'none',
    String? repeatDays,
    int? notifId,
    String bucket = 'active',
    String? projectId,
  }) async {
    final task = await into(tasks).insertReturning(
      TasksCompanion.insert(
        title: title.trim(),
        notes: Value(_emptyToNull(notes)),
        dueAt: Value(dueAt),
        repeatKind: Value(repeatKind),
        repeatDays: Value(_emptyToNull(repeatDays)),
        notifId: Value(notifId),
        bucket: Value(bucket),
        projectId: Value(projectId),
      ),
    );
    if (projectId != null) await _touchProject(projectId);
    return task;
  }

  /// Devolve a tarefa já atualizada (ou `null` se ela não existir mais).
  Future<Task?> updateTask(
    String id, {
    required String title,
    String? notes,
    DateTime? dueAt,
    String repeatKind = 'none',
    String? repeatDays,
  }) async {
    await (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        title: Value(title.trim()),
        notes: Value(_emptyToNull(notes)),
        dueAt: Value(dueAt),
        repeatKind: Value(repeatKind),
        repeatDays: Value(_emptyToNull(repeatDays)),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return taskById(id);
  }

  /// Uma tarefa só, para as ações vindas de notificação.
  Future<Task?> taskById(String id) {
    return (select(tasks)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  /// Todas as tarefas, inclusive as concluídas e as da caixa de entrada.
  Future<List<Task>> allTasks() => select(tasks).get();

  /// Marca ou desmarca a conclusão. A ação inversa limpa `completedAt`.
  Future<void> setCompleted(String id, bool completed) async {
    final task = await (select(
      tasks,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    await (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        completedAt: Value(completed ? DateTime.now() : null),
        updatedAt: Value(DateTime.now()),
      ),
    );
    final projectId = task?.projectId;
    if (projectId != null) await _touchProject(projectId);
  }

  Future<void> setDueAt(String id, DateTime? dueAt) async {
    await (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(dueAt: Value(dueAt), updatedAt: Value(DateTime.now())),
    );
    final task = await (select(
      tasks,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    final projectId = task?.projectId;
    if (projectId != null) await _touchProject(projectId);
  }

  Future<void> setBucket(String id, String bucket) {
    return (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(bucket: Value(bucket), updatedAt: Value(DateTime.now())),
    );
  }

  Future<void> setProject(String id, String? projectId) async {
    await (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        projectId: Value(projectId),
        updatedAt: Value(DateTime.now()),
      ),
    );
    if (projectId != null) await _touchProject(projectId);
  }

  Stream<List<Task>> watchBucket(String bucket) {
    final query = select(tasks)
      ..where((t) => t.bucket.equals(bucket))
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    return query.watch();
  }

  Future<void> _touchProject(String projectId) {
    return (update(projects)..where((p) => p.id.equals(projectId))).write(
      ProjectsCompanion(lastActivityAt: Value(DateTime.now())),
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
