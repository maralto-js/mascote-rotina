import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mascote_rotina/core/db/app_database.dart';
import 'package:mascote_rotina/core/db/task_dao.dart';

void main() {
  late AppDatabase db;
  late TaskDao dao;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dao = TaskDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('cria tarefa, limpa o título e aplica os padrões', () async {
    final created = await dao.createTask(title: '  Ler 20 páginas  ');

    expect(created.title, 'Ler 20 páginas');
    expect(created.repeatKind, 'none');
    expect(created.completedAt, isNull);
    expect(created.notifId, isNull);

    final all = await dao.watchAllTasks().first;
    expect(all, hasLength(1));
    expect(all.single.id, created.id);
  });

  test('notas vazias viram null', () async {
    final created = await dao.createTask(title: 'Sem notas', notes: '   ');
    expect(created.notes, isNull);
  });

  test('atualiza título, notas, prazo e repetição', () async {
    final created = await dao.createTask(title: 'Antiga');
    final due = DateTime(2026, 12, 5, 9, 30);

    await dao.updateTask(
      created.id,
      title: 'Nova',
      notes: '  detalhe  ',
      dueAt: due,
      repeatKind: 'weekly',
      repeatDays: '1,3',
    );

    final updated = (await dao.watchAllTasks().first).single;
    expect(updated.title, 'Nova');
    expect(updated.notes, 'detalhe');
    expect(updated.dueAt, due);
    expect(updated.repeatKind, 'weekly');
    expect(updated.repeatDays, '1,3');
  });

  test('concluir preenche completedAt e reabrir limpa', () async {
    final created = await dao.createTask(title: 'Concluir');

    await dao.setCompleted(created.id, true);
    var task = (await dao.watchAllTasks().first).single;
    expect(task.completedAt, isNotNull);

    await dao.setCompleted(created.id, false);
    task = (await dao.watchAllTasks().first).single;
    expect(task.completedAt, isNull);
  });

  test('excluir remove a tarefa', () async {
    final created = await dao.createTask(title: 'Apagar');

    final removed = await dao.deleteTask(created.id);

    expect(removed, 1);
    expect(await dao.watchAllTasks().first, isEmpty);
  });

  test('diária concluída cria a ocorrência de amanhã', () async {
    final now = DateTime(2026, 12, 14, 10);
    final task = await dao.createTask(
      title: 'Ler 20 páginas',
      notes: 'sem pressa',
      dueAt: DateTime(2026, 12, 14, 9),
      repeatKind: 'daily',
    );

    await dao.setCompleted(task.id, true, now: now);

    final all = await dao.allTasks();
    expect(all, hasLength(2));
    expect(all.firstWhere((t) => t.id == task.id).completedAt, isNotNull);
    final next = all.firstWhere((t) => t.id != task.id);
    expect(next.title, 'Ler 20 páginas');
    expect(next.notes, 'sem pressa');
    expect(next.dueAt, DateTime(2026, 12, 15, 9));
    expect(next.repeatKind, 'daily');
    expect(next.completedAt, isNull);
  });

  test('semanal respeita os dias marcados', () async {
    final now = DateTime(2026, 12, 14, 10); // segunda
    final task = await dao.createTask(
      title: 'Academia',
      dueAt: DateTime(2026, 12, 14, 7),
      repeatKind: 'weekly',
      repeatDays: '1,3,5',
    );

    await dao.setCompleted(task.id, true, now: now);

    final next = (await dao.allTasks()).firstWhere((t) => t.id != task.id);
    expect(next.dueAt, DateTime(2026, 12, 16, 7)); // quarta
  });

  test('semanal sem dias marcados volta em sete dias', () async {
    final now = DateTime(2026, 12, 14, 10);
    final task = await dao.createTask(
      title: 'Revisar metas',
      dueAt: DateTime(2026, 12, 14, 9),
      repeatKind: 'weekly',
    );

    await dao.setCompleted(task.id, true, now: now);

    final next = (await dao.allTasks()).firstWhere((t) => t.id != task.id);
    expect(next.dueAt, DateTime(2026, 12, 21, 9));
  });

  test('mensal mantém o dia e ajusta o mês curto', () async {
    final now = DateTime(2027, 1, 31, 10);
    final task = await dao.createTask(
      title: 'Pagar a fatura',
      dueAt: DateTime(2027, 1, 31, 9),
      repeatKind: 'monthly',
    );

    await dao.setCompleted(task.id, true, now: now);

    final next = (await dao.allTasks()).firstWhere((t) => t.id != task.id);
    expect(next.dueAt, DateTime(2027, 2, 28, 9));
  });

  test('atrasada pula para a próxima data depois de agora', () async {
    final now = DateTime(2026, 12, 14, 10);
    final task = await dao.createTask(
      title: 'Alongar',
      dueAt: DateTime(2026, 12, 10, 9),
      repeatKind: 'daily',
    );

    await dao.setCompleted(task.id, true, now: now);

    final next = (await dao.allTasks()).firstWhere((t) => t.id != task.id);
    expect(next.dueAt, DateTime(2026, 12, 15, 9));
  });

  test('concluir de novo não duplica a próxima ocorrência', () async {
    final now = DateTime(2026, 12, 14, 10);
    final task = await dao.createTask(
      title: 'Beber água',
      dueAt: DateTime(2026, 12, 14, 9),
      repeatKind: 'daily',
    );

    await dao.setCompleted(task.id, true, now: now);
    await dao.setCompleted(task.id, false);
    await dao.setCompleted(task.id, true, now: now);

    expect(await dao.allTasks(), hasLength(2));
  });

  test('não repetir não cria nada', () async {
    final task = await dao.createTask(title: 'Uma vez só');

    await dao.setCompleted(task.id, true, now: DateTime(2026, 12, 14, 10));

    expect(await dao.allTasks(), hasLength(1));
  });
}
