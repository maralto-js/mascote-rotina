import 'package:flutter_test/flutter_test.dart';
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
}
