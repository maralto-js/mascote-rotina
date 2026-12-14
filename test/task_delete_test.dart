import 'package:drift/native.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mascote_rotina/core/db/app_database.dart';
import 'package:mascote_rotina/core/db/task_dao.dart';
import 'package:mascote_rotina/core/theme/app_theme.dart';
import 'package:mascote_rotina/features/tasks/task_editor_sheet.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  late AppDatabase db;
  late TaskDao dao;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dao = TaskDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> openEditor(WidgetTester tester, Task task) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showTaskEditor(context, dao: dao, task: task),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('editar tarefa tem botão de excluir com confirmação', (
    tester,
  ) async {
    final task = await dao.createTask(
      title: 'Ligar para o cartório',
      dueAt: DateTime.now().add(const Duration(days: 1)),
    );
    await openEditor(tester, task);

    expect(find.byTooltip('Excluir tarefa'), findsOneWidget);
    await tester.tap(find.byTooltip('Excluir tarefa'));
    await tester.pumpAndSettle();

    expect(find.text('Excluir tarefa?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Excluir'));
    await tester.pumpAndSettle();

    expect(await dao.taskById(task.id), isNull);
    expect(find.text('Desfazer'), findsOneWidget);
  });

  testWidgets('desfazer devolve a tarefa com o mesmo conteúdo', (
    tester,
  ) async {
    final now = DateTime.now();
    final due = DateTime(now.year, now.month, now.day + 2, 18, 30);
    final task = await dao.createTask(
      title: 'Pagar a conta de luz',
      notes: 'Vence sexta',
      dueAt: due,
    );
    await openEditor(tester, task);

    await tester.tap(find.byTooltip('Excluir tarefa'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Excluir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();

    final restored = (await dao.allTasks()).single;
    expect(restored.title, 'Pagar a conta de luz');
    expect(restored.notes, 'Vence sexta');
    expect(restored.dueAt, due);
    expect(restored.completedAt, isNull);
  });

  testWidgets('tarefa nova não mostra o botão de excluir', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showTaskEditor(context, dao: dao),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Excluir tarefa'), findsNothing);
  });
}
