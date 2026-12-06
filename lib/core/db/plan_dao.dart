import 'package:drift/drift.dart';

import 'app_database.dart';
import 'tables.dart';

part 'plan_dao.g.dart';

/// Resumo de uma semana usado no passo 1 da revisão e no histórico.
class WeekSnapshot {
  const WeekSnapshot({
    required this.tasksDone,
    required this.tasksOpen,
    required this.pagesRead,
    this.focusMinutes = 0,
  });

  final int tasksDone;
  final int tasksOpen;
  final int pagesRead;
  final int focusMinutes;
}

/// Projetos, caixa de entrada e revisão semanal.
@DriftAccessor(
  tables: [
    Tasks,
    Projects,
    WeeklyReviews,
    ReviewFocus,
    PageReads,
    FocusSessions,
    AppSettings,
  ],
)
class PlanDao extends DatabaseAccessor<AppDatabase> with _$PlanDaoMixin {
  PlanDao(super.db);

  // ---------------------------------------------------------------- projetos

  Stream<List<Project>> watchProjects() {
    final query = select(projects)
      ..orderBy([
        (p) => OrderingTerm(expression: p.status),
        (p) => OrderingTerm(expression: p.name),
      ]);
    return query.watch();
  }

  Future<Project?> projectById(String id) {
    return (select(projects)..where((p) => p.id.equals(id))).getSingleOrNull();
  }

  Stream<Project?> watchProject(String id) {
    return (select(
      projects,
    )..where((p) => p.id.equals(id))).watchSingleOrNull();
  }

  Future<Project> createProject({
    required String name,
    String? outcome,
    int staleDays = 14,
  }) {
    final now = DateTime.now();
    return into(projects).insertReturning(
      ProjectsCompanion.insert(
        name: name.trim(),
        outcome: Value(_emptyToNull(outcome)),
        staleDays: Value(staleDays),
        lastActivityAt: Value(now),
      ),
    );
  }

  Future<void> updateProject(
    String id, {
    required String name,
    String? outcome,
    int staleDays = 14,
  }) {
    return (update(projects)..where((p) => p.id.equals(id))).write(
      ProjectsCompanion(
        name: Value(name.trim()),
        outcome: Value(_emptyToNull(outcome)),
        staleDays: Value(staleDays),
      ),
    );
  }

  Future<void> setProjectStatus(String id, String status) {
    return (update(projects)..where((p) => p.id.equals(id))).write(
      ProjectsCompanion(
        status: Value(status),
        archivedAt: Value(status == 'archived' ? DateTime.now() : null),
      ),
    );
  }

  Future<void> touchProject(String id) {
    return (update(projects)..where((p) => p.id.equals(id))).write(
      ProjectsCompanion(lastActivityAt: Value(DateTime.now())),
    );
  }

  Future<void> setNextAction(String projectId, String? taskId) {
    return (update(projects)..where((p) => p.id.equals(projectId))).write(
      ProjectsCompanion(nextActionId: Value(taskId)),
    );
  }

  /// Exclui o projeto sem tocar nas tarefas: elas ficam soltas.
  Future<void> deleteProject(String id) {
    return transaction(() async {
      await (update(tasks)..where((t) => t.projectId.equals(id))).write(
        const TasksCompanion(projectId: Value(null)),
      );
      await (delete(projects)..where((p) => p.id.equals(id))).go();
    });
  }

  /// Tarefas abertas de um projeto, para o detalhe.
  Stream<List<Task>> watchProjectTasks(String projectId) {
    final query = select(tasks)
      ..where((t) => t.projectId.equals(projectId) & t.completedAt.isNull())
      ..orderBy([(t) => OrderingTerm(expression: t.createdAt)]);
    return query.watch();
  }

  /// Todas as tarefas, de qualquer balde, para resolver próxima ação e
  /// contadores sem N consultas.
  Stream<List<Task>> watchEveryTask() => select(tasks).watch();

  Stream<Task?> watchTask(String id) {
    return (select(tasks)..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  // ------------------------------------------------------------------ caixa

  Stream<List<Task>> watchInbox() {
    final query = select(tasks)
      ..where((t) => t.bucket.equals('inbox'))
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    return query.watch();
  }

  Stream<int> watchInboxCount() {
    final count = tasks.id.count();
    final query = selectOnly(tasks)
      ..addColumns([count])
      ..where(tasks.bucket.equals('inbox'));
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }

  /// Triagem da caixa: vira tarefa ativa, algum dia, vai para um projeto ou
  /// é descartada.
  Future<void> triage(
    String taskId, {
    required String action,
    String? projectId,
  }) async {
    switch (action) {
      case 'trash':
        await (delete(tasks)..where((t) => t.id.equals(taskId))).go();
      case 'someday':
        await (update(tasks)..where((t) => t.id.equals(taskId))).write(
          const TasksCompanion(
            bucket: Value('someday'),
            projectId: Value(null),
          ),
        );
      case 'project':
        await (update(tasks)..where((t) => t.id.equals(taskId))).write(
          TasksCompanion(
            bucket: const Value('active'),
            projectId: Value(projectId),
          ),
        );
        if (projectId != null) await touchProject(projectId);
      default:
        await (update(tasks)..where((t) => t.id.equals(taskId))).write(
          const TasksCompanion(bucket: Value('active'), projectId: Value(null)),
        );
    }
  }

  // ---------------------------------------------------------------- revisão

  /// Revisão da semana que começa em [weekStart], criada na primeira abertura.
  Future<WeeklyReview> reviewForWeek(DateTime weekStart) async {
    final day = _dayOnly(weekStart);
    final existing = await (select(
      weeklyReviews,
    )..where((r) => r.weekStart.equals(day))).getSingleOrNull();
    if (existing != null) return existing;
    return into(weeklyReviews)
        .insertReturning(WeeklyReviewsCompanion.insert(weekStart: day));
  }

  Stream<WeeklyReview?> watchReview(String id) {
    return (select(
      weeklyReviews,
    )..where((r) => r.id.equals(id))).watchSingleOrNull();
  }

  /// Revisão já criada para a semana, sem criar nada ao observar.
  Stream<WeeklyReview?> watchReviewForWeek(DateTime weekStart) {
    final day = _dayOnly(weekStart);
    return (select(
      weeklyReviews,
    )..where((r) => r.weekStart.equals(day))).watchSingleOrNull();
  }

  Future<void> saveReviewStep(String id, int step, {int? mood, String? notes}) {
    return (update(weeklyReviews)..where((r) => r.id.equals(id))).write(
      WeeklyReviewsCompanion(
        currentStep: Value(step),
        mood: mood == null ? const Value.absent() : Value(mood),
        notes: notes == null
            ? const Value.absent()
            : Value(_emptyToNull(notes)),
      ),
    );
  }

  Future<WeekSnapshot> snapshotFor(DateTime weekStart) async {
    final start = _dayOnly(weekStart);
    final end = start.add(const Duration(days: 7));

    final doneCount = tasks.id.count();
    final doneQuery = selectOnly(tasks)
      ..addColumns([doneCount])
      ..where(
        tasks.completedAt.isBiggerOrEqualValue(start) &
            tasks.completedAt.isSmallerThanValue(end),
      );

    final openCount = tasks.id.count();
    final openQuery = selectOnly(tasks)
      ..addColumns([openCount])
      ..where(tasks.completedAt.isNull() & tasks.bucket.equals('active'));

    final pages = pageReads.bookId.count();
    final pagesQuery = selectOnly(pageReads)
      ..addColumns([pages])
      ..where(
        pageReads.readOn.isBiggerOrEqualValue(start) &
            pageReads.readOn.isSmallerThanValue(end),
      );

    final focusRows =
        await (select(focusSessions)..where(
              (s) =>
                  s.startedAt.isBiggerOrEqualValue(start) &
                  s.startedAt.isSmallerThanValue(end) &
                  s.endedAt.isNotNull(),
            ))
            .get();
    var focusSeconds = 0;
    for (final row in focusRows) {
      focusSeconds += row.endedAt!.difference(row.startedAt).inSeconds;
    }

    return WeekSnapshot(
      tasksDone: (await doneQuery.getSingle()).read(doneCount) ?? 0,
      tasksOpen: (await openQuery.getSingle()).read(openCount) ?? 0,
      pagesRead: (await pagesQuery.getSingle()).read(pages) ?? 0,
      focusMinutes: focusSeconds ~/ 60,
    );
  }

  Future<void> completeReview(
    String id, {
    required WeekSnapshot snapshot,
    int? mood,
    String? notes,
  }) {
    return (update(weeklyReviews)..where((r) => r.id.equals(id))).write(
      WeeklyReviewsCompanion(
        completedAt: Value(DateTime.now()),
        currentStep: const Value(4),
        tasksDoneSnapshot: Value(snapshot.tasksDone),
        tasksOpenSnapshot: Value(snapshot.tasksOpen),
        pagesReadSnapshot: Value(snapshot.pagesRead),
        focusMinutesSnapshot: Value(snapshot.focusMinutes),
        mood: Value(mood),
        notes: Value(_emptyToNull(notes)),
      ),
    );
  }

  Future<void> reopenReview(String id) {
    return (update(weeklyReviews)..where((r) => r.id.equals(id))).write(
      const WeeklyReviewsCompanion(
        completedAt: Value(null),
        currentStep: Value(0),
      ),
    );
  }

  Stream<List<WeeklyReview>> watchReviews() {
    final query = select(weeklyReviews)
      ..where((r) => r.completedAt.isNotNull())
      ..orderBy([(r) => OrderingTerm.desc(r.weekStart)]);
    return query.watch();
  }

  // -------------------------------------------------------------- prioridades

  Stream<List<ReviewFocusData>> watchReviewFocus(String reviewId) {
    final query = select(reviewFocus)
      ..where((f) => f.reviewId.equals(reviewId))
      ..orderBy([(f) => OrderingTerm(expression: f.rank)]);
    return query.watch();
  }

  /// Prioridades da revisão concluída mais recente — é o que fica na home.
  Stream<List<ReviewFocusData>> watchLatestFocus() {
    final latest = selectOnly(weeklyReviews)
      ..addColumns([weeklyReviews.id])
      ..where(weeklyReviews.completedAt.isNotNull())
      ..orderBy([OrderingTerm.desc(weeklyReviews.weekStart)])
      ..limit(1);
    final query = select(reviewFocus)
      ..where((f) => f.reviewId.isInQuery(latest))
      ..orderBy([(f) => OrderingTerm(expression: f.rank)]);
    return query.watch();
  }

  /// Devolve `false` quando as três prioridades já foram escolhidas.
  Future<bool> addFocus(
    String reviewId, {
    required String title,
    String? taskId,
  }) async {
    final current = await (select(
      reviewFocus,
    )..where((f) => f.reviewId.equals(reviewId))).get();
    if (current.length >= 3) return false;
    final used = current.map((f) => f.rank).toSet();
    var rank = 1;
    while (used.contains(rank)) {
      rank++;
    }
    await into(reviewFocus).insert(
      ReviewFocusCompanion.insert(
        reviewId: reviewId,
        rank: rank,
        title: title.trim(),
        taskId: Value(taskId),
      ),
    );
    return true;
  }

  Future<void> removeFocus(String id) {
    return (delete(reviewFocus)..where((f) => f.id.equals(id))).go();
  }

  // -------------------------------------------------------- projeto parado

  /// No máximo um cartão por dia, e o mesmo projeto só volta depois de 7 dias.
  Future<Project?> staleProjectForToday() async {
    final today = _dayOnly(DateTime.now());
    if (await _setting('stale_card_day') == today.toIso8601String()) {
      return null;
    }
    final active = await (select(
      projects,
    )..where((p) => p.status.equals('active'))).get();
    for (final project in active) {
      final last = project.lastActivityAt;
      if (last == null) continue;
      final days = today.difference(_dayOnly(last)).inDays;
      if (days <= project.staleDays) continue;
      final snooze = await _setting('stale_snooze_${project.id}');
      if (snooze != null) {
        final until = DateTime.tryParse(snooze);
        if (until != null && today.difference(until).inDays < 7) continue;
      }
      await _setSetting('stale_card_day', today.toIso8601String());
      return project;
    }
    return null;
  }

  Future<void> snoozeStaleProject(String projectId) async {
    await _setSetting(
      'stale_snooze_$projectId',
      _dayOnly(DateTime.now()).toIso8601String(),
    );
    await touchProject(projectId);
  }

  // ---------------------------------------------------------------- helpers

  Future<String?> _setting(String key) async {
    final row = await (select(
      appSettings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> _setSetting(String key, String value) {
    return into(appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(key: key, value: value),
    );
  }

  static DateTime _dayOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
