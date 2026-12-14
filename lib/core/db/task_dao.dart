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
  ///
  /// Concluir uma tarefa com repetição cria a próxima ocorrência (com o mesmo
  /// título, notas, projeto e regra), já com a data seguinte. A concluída fica
  /// no histórico; a nova entra na lista ativa.
  Future<void> setCompleted(
    String id,
    bool completed, {
    DateTime? now,
  }) async {
    final task = await (select(
      tasks,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    await (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        completedAt: Value(completed ? DateTime.now() : null),
        updatedAt: Value(DateTime.now()),
      ),
    );
    if (task == null) return;
    if (completed && task.repeatKind != 'none') {
      await _spawnNextOccurrence(task, now ?? DateTime.now());
    }
    final projectId = task.projectId;
    if (projectId != null) await _touchProject(projectId);
  }

  Future<void> _spawnNextOccurrence(Task task, DateTime now) async {
    final nextDue = nextDueFor(task, now);
    // Concluir → reabrir → concluir de novo não pode duplicar a próxima.
    final open = await (select(
      tasks,
    )..where((t) => t.completedAt.isNull())).get();
    final exists = open.any(
      (t) =>
          t.title == task.title &&
          t.dueAt == nextDue &&
          t.repeatKind == task.repeatKind &&
          t.projectId == task.projectId,
    );
    if (exists) return;
    await createTask(
      title: task.title,
      notes: task.notes,
      dueAt: nextDue,
      repeatKind: task.repeatKind,
      repeatDays: task.repeatDays,
      bucket: task.bucket,
      projectId: task.projectId,
    );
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

/// Próxima data de uma tarefa que repete, sempre depois de [now].
///
/// Base: `dueAt`; sem data, usa 09:00 de hoje. Diária soma dias; semanal
/// respeita `repeatDays` (1 = seg … 7 = dom) e, sem dias, soma 7; mensal
/// mantém o dia e, em mês curto, cai no último dia (31 → 28/29).
DateTime nextDueFor(Task task, DateTime now) {
  final base = task.dueAt ?? DateTime(now.year, now.month, now.day, 9);
  if (task.repeatKind == 'monthly') {
    var add = 1;
    var next = _addMonths(base, add);
    while (!next.isAfter(now) && add < 400) {
      add++;
      next = _addMonths(base, add);
    }
    return next;
  }

  var next = _advanceOnce(base, task);
  var guard = 0;
  while (!next.isAfter(now) && guard < 800) {
    next = _advanceOnce(next, task);
    guard++;
  }
  return next;
}

DateTime _advanceOnce(DateTime from, Task task) {
  switch (task.repeatKind) {
    case 'daily':
      return _addDays(from, 1);
    case 'weekly':
      final days = _weekdaysOf(task.repeatDays);
      if (days.isEmpty) return _addDays(from, 7);
      for (var add = 1; add <= 7; add++) {
        final weekday = ((from.weekday - 1 + add) % 7) + 1;
        if (days.contains(weekday)) return _addDays(from, add);
      }
      return _addDays(from, 7);
    default:
      return _addDays(from, 1);
  }
}

Set<int> _weekdaysOf(String? raw) => (raw ?? '')
    .split(',')
    .map((s) => int.tryParse(s))
    .whereType<int>()
    .where((d) => d >= 1 && d <= 7)
    .toSet();

DateTime _addDays(DateTime from, int days) => DateTime(
  from.year,
  from.month,
  from.day + days,
  from.hour,
  from.minute,
);

DateTime _addMonths(DateTime from, int months) {
  final total = from.year * 12 + (from.month - 1) + months;
  final year = total ~/ 12;
  final month = total % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(
    year,
    month,
    from.day.clamp(1, lastDay),
    from.hour,
    from.minute,
  );
}
