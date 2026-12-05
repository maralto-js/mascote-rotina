import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mascote_rotina/core/db/app_database.dart';
import 'package:mascote_rotina/core/db/plan_dao.dart';
import 'package:mascote_rotina/core/db/task_dao.dart';

DateTime startOfWeek(DateTime value) {
  final day = DateTime(value.year, value.month, value.day);
  return day.subtract(Duration(days: day.weekday - 1));
}

void main() {
  late AppDatabase db;
  late PlanDao plan;
  late TaskDao tasks;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    plan = PlanDao(db);
    tasks = TaskDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('projetos', () {
    test('cria projeto com próxima ação e atualiza a atividade', () async {
      final project = await plan.createProject(
        name: '  Quitar cartão  ',
        outcome: '  dívida zerada  ',
      );
      expect(project.name, 'Quitar cartão');
      expect(project.outcome, 'dívida zerada');
      expect(project.status, 'active');
      expect(project.lastActivityAt, isNotNull);

      final task = await tasks.createTask(
        title: 'Ligar para o banco',
        projectId: project.id,
      );
      await plan.setNextAction(project.id, task.id);

      final updated = await plan.projectById(project.id);
      expect(updated!.nextActionId, task.id);

      final open = await plan.watchProjectTasks(project.id).first;
      expect(open.map((t) => t.id), contains(task.id));

      final all = await plan.watchEveryTask().first;
      expect(all.single.projectId, project.id);
    });

    test('excluir projeto mantém as tarefas, só desvincula', () async {
      final project = await plan.createProject(name: 'Mudança');
      final task = await tasks.createTask(
        title: 'Separar caixas',
        projectId: project.id,
      );

      await plan.deleteProject(project.id);

      expect(await plan.projectById(project.id), isNull);
      final all = await plan.watchEveryTask().first;
      expect(all.single.id, task.id);
      expect(all.single.projectId, isNull);
    });

    test('projeto parado aparece uma vez por dia e respeita 7 dias', () async {
      final project = await plan.createProject(name: 'Curso de violão');
      await (db.update(
        db.projects,
      )..where((p) => p.id.equals(project.id))).write(
        ProjectsCompanion(
          lastActivityAt: Value(
            DateTime.now().subtract(const Duration(days: 30)),
          ),
          staleDays: const Value(14),
        ),
      );

      final first = await plan.staleProjectForToday();
      expect(first?.id, project.id);
      expect(await plan.staleProjectForToday(), isNull);

      // Simula outro dia: limpa o marcador diário.
      await db
          .into(db.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(key: 'stale_card_day', value: ''),
          );
      await plan.snoozeStaleProject(project.id);
      // Volta a ficar parado, mas o silêncio de 7 dias ainda vale.
      await (db.update(
        db.projects,
      )..where((p) => p.id.equals(project.id))).write(
        ProjectsCompanion(
          lastActivityAt: Value(
            DateTime.now().subtract(const Duration(days: 30)),
          ),
        ),
      );
      await db
          .into(db.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(key: 'stale_card_day', value: ''),
          );

      expect(await plan.staleProjectForToday(), isNull);
    });
  });

  group('caixa de entrada', () {
    test('captura cai na caixa e não aparece nas tarefas ativas', () async {
      final captured = await tasks.createTask(
        title: 'Comprar pilha',
        bucket: 'inbox',
      );

      expect((await plan.watchInbox().first).map((t) => t.id), [captured.id]);
      expect(await plan.watchInboxCount().first, 1);
      expect(
        (await tasks.watchActiveTasks().first).map((t) => t.id),
        isNot(contains(captured.id)),
      );
    });

    test('triagem decide projeto, tarefa, algum dia e lixo', () async {
      final project = await plan.createProject(name: 'Viagem');
      final toProject = await tasks.createTask(
        title: 'Ver passagens',
        bucket: 'inbox',
      );
      final toTask = await tasks.createTask(
        title: 'Pagar conta',
        bucket: 'inbox',
      );
      final someday = await tasks.createTask(
        title: 'Aprender cerâmica',
        bucket: 'inbox',
      );
      final trash = await tasks.createTask(
        title: 'Ideia solta',
        bucket: 'inbox',
      );

      await plan.triage(toProject.id, action: 'project', projectId: project.id);
      await plan.triage(toTask.id, action: 'task');
      await plan.triage(someday.id, action: 'someday');
      await plan.triage(trash.id, action: 'trash');

      final all = await plan.watchEveryTask().first;
      final byId = {for (final task in all) task.id: task};

      expect(byId[toProject.id]!.bucket, 'active');
      expect(byId[toProject.id]!.projectId, project.id);
      expect(byId[toTask.id]!.bucket, 'active');
      expect(byId[toTask.id]!.projectId, isNull);
      expect(byId[someday.id]!.bucket, 'someday');
      expect(byId.containsKey(trash.id), isFalse);
      expect(await plan.watchInboxCount().first, 0);
    });
  });

  group('revisão semanal', () {
    test('uma revisão por semana, retomando no passo salvo', () async {
      final week = startOfWeek(DateTime.now());

      final first = await plan.reviewForWeek(week);
      final second = await plan.reviewForWeek(
        week.add(const Duration(hours: 2)),
      );
      expect(second.id, first.id);

      await plan.saveReviewStep(first.id, 2, mood: 4, notes: '  calma  ');
      final resumed = await plan.reviewForWeek(week);
      expect(resumed.currentStep, 2);
      expect(resumed.mood, 4);
      expect(resumed.notes, 'calma');
    });

    test('fechar grava o retrato e ele não muda ao apagar tarefas', () async {
      final week = startOfWeek(DateTime.now());
      final review = await plan.reviewForWeek(week);
      final task = await tasks.createTask(title: 'Terminar relatório');
      await tasks.setCompleted(task.id, true);

      final snapshot = await plan.snapshotFor(week);
      expect(snapshot.tasksDone, 1);

      await plan.completeReview(review.id, snapshot: snapshot, mood: 5);
      final closed = await plan.reviewForWeek(week);
      expect(closed.completedAt, isNotNull);
      expect(closed.currentStep, 4);
      expect(closed.tasksDoneSnapshot, 1);
      expect(closed.mood, 5);

      await tasks.deleteTask(task.id);

      final history = await plan.watchReviews().first;
      expect(history.single.tasksDoneSnapshot, 1);
    });

    test('prioridades da revisão param em três e viram as da home', () async {
      final week = startOfWeek(DateTime.now());
      final review = await plan.reviewForWeek(week);

      expect(await plan.addFocus(review.id, title: 'Saúde'), isTrue);
      expect(await plan.addFocus(review.id, title: 'Dinheiro'), isTrue);
      expect(await plan.addFocus(review.id, title: 'Casa'), isTrue);
      expect(await plan.addFocus(review.id, title: 'Quarta'), isFalse);

      await plan.completeReview(
        review.id,
        snapshot: const WeekSnapshot(tasksDone: 0, tasksOpen: 0, pagesRead: 0),
      );

      final focus = await plan.watchLatestFocus().first;
      expect(focus.map((f) => f.title), ['Saúde', 'Dinheiro', 'Casa']);
      expect(focus.map((f) => f.rank), [1, 2, 3]);

      await plan.removeFocus(focus.first.id);
      expect((await plan.watchLatestFocus().first).length, 2);
    });
  });
}
