import 'package:flutter_test/flutter_test.dart';
import 'package:mascote_rotina/core/db/app_database.dart';
import 'package:mascote_rotina/core/notifications/notification_service.dart';

void main() {
  test('id da notificação é estável e fica na faixa das tarefas', () {
    final first = notificationIdFor('tarefa-123');
    expect(notificationIdFor('tarefa-123'), first);
    expect(first, greaterThanOrEqualTo(1000));
    expect(first, lessThan(9000));
  });

  test('ids diferentes para tarefas diferentes', () {
    final ids = {
      for (final id in ['a', 'b', 'c', 'tarefa-1', 'tarefa-2'])
        notificationIdFor(id),
    };
    expect(ids.length, 5);
  });

  test('avisos antes do horário são 1 h e 30 min', () {
    expect(earlyLeads, const [
      Duration(hours: 1),
      Duration(minutes: 30),
    ]);
  });

  test('aviso antecipado tem id estável e fora das outras faixas', () {
    for (final lead in earlyLeads) {
      final id = earlyNotificationIdFor('tarefa-123', lead);
      expect(earlyNotificationIdFor('tarefa-123', lead), id);
      expect(isEarlyNotificationId(id), isTrue);
      expect(id, isNot(notificationIdFor('tarefa-123')));
    }
  });

  test('1 h e 30 min de uma mesma tarefa não colidem', () {
    final ids = {
      for (final lead in earlyLeads) earlyNotificationIdFor('tarefa-123', lead),
    };
    expect(ids.length, 2);
  });

  test('payload de tarefa abre a tarefa', () {
    final intent = parseNotificationPayload('task:abc-123');
    expect(intent, isA<OpenTaskIntent>());
    expect((intent! as OpenTaskIntent).taskId, 'abc-123');
  });

  test('payload sem id é ignorado', () {
    expect(parseNotificationPayload('task:'), isNull);
    expect(parseNotificationPayload(''), isNull);
    expect(parseNotificationPayload(null), isNull);
  });

  test('atalhos de captura e backup', () {
    expect(parseNotificationPayload('capture'), isA<ShowCaptureIntent>());
    expect(parseNotificationPayload('backup'), isA<ShowBackupIntent>());
    expect(
      parseNotificationPayload('task:abc', actionId: 'capture'),
      isA<ShowCaptureIntent>(),
    );
    expect(
      parseNotificationPayload('backup', actionId: 'openBackup'),
      isA<ShowBackupIntent>(),
    );
  });

  test('adiar usa o id da tarefa e dez minutos', () {
    final payload = parseNotificationPayload('snooze:abc');
    expect(payload, isA<SnoozeTaskIntent>());
    final snooze = payload! as SnoozeTaskIntent;
    expect(snooze.taskId, 'abc');
    expect(snooze.delay, const Duration(minutes: 10));

    final action = parseNotificationPayload('task:xyz', actionId: 'snooze10');
    expect(action, isA<SnoozeTaskIntent>());
    expect((action! as SnoozeTaskIntent).taskId, 'xyz');
  });

  group('resumo do dia', () {
    test('título acompanha as tarefas de hoje', () {
      DailySummary s(int pending, int done) => summaryFor(
        pending: pending,
        done: done,
        overdue: 0,
        pagesRead: 0,
        goal: 20,
      );
      expect(s(0, 0).title, 'Dia livre por aqui');
      expect(s(0, 3).title, 'Tudo feito hoje ✓');
      expect(s(1, 0).title, '1 tarefa para hoje');
      expect(s(4, 0).title, '4 tarefas para hoje');
    });

    test('corpo mostra leitura, atrasadas e meta batida', () {
      final parcial = summaryFor(
        pending: 1,
        done: 0,
        overdue: 0,
        pagesRead: 7,
        goal: 20,
      );
      expect(parcial.body, 'Leitura: 7 de 20 páginas');

      final atrasada = summaryFor(
        pending: 2,
        done: 1,
        overdue: 1,
        pagesRead: 3,
        goal: 20,
      );
      expect(atrasada.body, '1 atrasada · Leitura: 3 de 20 páginas');

      final meta = summaryFor(
        pending: 0,
        done: 2,
        overdue: 2,
        pagesRead: 25,
        goal: 20,
      );
      expect(
        meta.body,
        '2 atrasadas · Leitura: 25 de 20 páginas · meta batida',
      );

      final semMeta = summaryFor(
        pending: 0,
        done: 0,
        overdue: 0,
        pagesRead: 1,
        goal: 0,
      );
      expect(semMeta.body, 'Leitura: 1 página');
    });

    test('conta pendentes, feitas e atrasadas de hoje', () {
      final now = DateTime(2026, 3, 10, 15);
      Task task(String id, {DateTime? due, DateTime? done}) => Task(
        id: id,
        title: id,
        dueAt: due,
        completedAt: done,
        repeatKind: 'none',
        bucket: 'active',
        createdAt: now,
        updatedAt: now,
      );
      final tasks = [
        task('hoje', due: DateTime(2026, 3, 10, 20)),
        task(
          'hoje-feita',
          due: DateTime(2026, 3, 10, 9),
          done: DateTime(2026, 3, 10, 10),
        ),
        task('atrasada', due: DateTime(2026, 3, 8, 9)),
        task('futura', due: DateTime(2026, 3, 12, 9)),
        task(
          'ontem-feira',
          due: DateTime(2026, 3, 9, 9),
          done: DateTime(2026, 3, 9, 10),
        ),
      ];
      final counts = taskCountsFor(tasks, now);
      expect(counts.pending, 1);
      expect(counts.done, 1);
      expect(counts.overdue, 1);
    });

    test('payload do resumo abre as tarefas', () {
      expect(parseNotificationPayload('summary'), isA<ShowTodayIntent>());
    });
  });
}
