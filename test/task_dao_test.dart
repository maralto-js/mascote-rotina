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
}
