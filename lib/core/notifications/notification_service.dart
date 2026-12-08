import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../db/app_database.dart';
import '../db/library_dao.dart';
import '../db/task_dao.dart';

/// Intenção disparada por uma notificação.
sealed class NotificationIntent {
  const NotificationIntent();
}

class ShowBackupIntent extends NotificationIntent {
  const ShowBackupIntent();
}

class ShowCaptureIntent extends NotificationIntent {
  const ShowCaptureIntent();
}

/// Toque no resumo do dia: abre a lista de tarefas.
class ShowTodayIntent extends NotificationIntent {
  const ShowTodayIntent();
}

class OpenTaskIntent extends NotificationIntent {
  const OpenTaskIntent(this.taskId);

  final String taskId;
}

class SnoozeTaskIntent extends NotificationIntent {
  const SnoozeTaskIntent(this.taskId, this.delay);

  final String taskId;
  final Duration delay;
}

/// Id estável da notificação de uma tarefa, na faixa 1000..8999.
int notificationIdFor(String taskId) {
  var hash = 0x811c9dc5;
  for (final unit in taskId.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return 1000 + (hash % 8000);
}

NotificationIntent? parseNotificationPayload(
  String? payload, {
  String? actionId,
}) {
  final raw = payload ?? '';
  final parts = raw.split(':');
  final kind = raw.isEmpty ? '' : parts.first;

  // A ação tocada manda mais que o payload da notificação.
  if (actionId == 'snooze10' || kind == 'snooze') {
    final id = kind == 'snooze' && parts.length > 1 ? parts[1] : parts.last;
    if (id.isEmpty || id == 'snooze' || id == 'task') return null;
    return SnoozeTaskIntent(id, const Duration(minutes: 10));
  }
  if (actionId == 'capture' || kind == 'capture') {
    return const ShowCaptureIntent();
  }
  if (actionId == 'openBackup' || kind == 'backup') {
    return const ShowBackupIntent();
  }
  if (kind == 'summary') {
    return const ShowTodayIntent();
  }
  if (kind == 'task' && parts.length > 1 && parts[1].isNotEmpty) {
    return OpenTaskIntent(parts[1]);
  }
  return null;
}

/// Id fixo do resumo do dia, fora da faixa das tarefas (1000..8999).
const int dailySummaryId = 9000;

/// Texto pronto do resumo diário.
class DailySummary {
  const DailySummary({required this.title, required this.body});

  final String title;
  final String body;
}

/// Panorama das tarefas para o resumo: pendentes e feitas hoje, atrasadas.
({int pending, int done, int overdue}) taskCountsFor(
  List<Task> tasks,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  var pending = 0;
  var done = 0;
  var overdue = 0;
  for (final task in tasks) {
    final due = task.dueAt;
    final completed = task.completedAt;
    if (due != null && completed == null && due.isBefore(today)) {
      overdue++;
    }
    if (due != null && !due.isBefore(today) && due.isBefore(tomorrow)) {
      if (completed == null) {
        pending++;
      } else {
        done++;
      }
    } else if (completed != null &&
        !completed.isBefore(today) &&
        completed.isBefore(tomorrow)) {
      done++;
    }
  }
  return (pending: pending, done: done, overdue: overdue);
}

/// Monta o texto do resumo diário. Função pura, testável sem o plugin.
DailySummary summaryFor({
  required int pending,
  required int done,
  required int overdue,
  required int pagesRead,
  required int goal,
}) {
  final String title;
  if (pending > 0) {
    title = pending == 1 ? '1 tarefa para hoje' : '$pending tarefas para hoje';
  } else if (done > 0) {
    title = 'Tudo feito hoje ✓';
  } else {
    title = 'Dia livre por aqui';
  }

  final met = goal > 0 && pagesRead >= goal;
  final reading = goal > 0
      ? 'Leitura: $pagesRead de $goal páginas'
      : 'Leitura: $pagesRead ${pagesRead == 1 ? 'página' : 'páginas'}';
  final body = [
    if (overdue > 0) overdue == 1 ? '1 atrasada' : '$overdue atrasadas',
    if (met) '$reading · meta batida' else reading,
  ].join(' · ');

  return DailySummary(title: title, body: body);
}

/// Notificações locais: lembretes de tarefa e backup mensal.
///
/// Tudo é agendado de novo a cada abertura do app, então reiniciar o celular
/// não perde lembrete. Nenhuma notificação usa a rede.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final StreamController<NotificationIntent> _intents =
      StreamController<NotificationIntent>.broadcast();

  NotificationIntent? _launchIntent;
  bool _ready = false;

  Stream<NotificationIntent> get intents => _intents.stream;

  /// Intenção que abriu o app (consumida uma vez).
  NotificationIntent? takeLaunchIntent() {
    final intent = _launchIntent;
    _launchIntent = null;
    return intent;
  }

  Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      );
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          final intent = parseNotificationPayload(
            response.payload,
            actionId: response.actionId,
          );
          if (intent != null) _intents.add(intent);
        },
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _launchIntent = parseNotificationPayload(
          launch?.notificationResponse?.payload,
          actionId: launch?.notificationResponse?.actionId,
        );
      }
      _ready = true;
    } catch (error, stack) {
      // Sem canal de notificações (teste/desktop): o app segue funcionando.
      debugPrint('[notificacoes] init: $error\n$stack');
    }
  }

  /// Pede a permissão do Android 13+. Retorna `true` quando pode notificar.
  Future<bool> ensurePermission() async {
    if (!_ready) return false;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) return false;
      return await android.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Se o app pode mostrar notificações agora (permissão e canal ligados).
  Future<bool> areEnabled() async {
    if (!_ready) return false;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) return false;
      return await android.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> scheduleTaskReminder(Task task) async {
    if (!_ready) return;
    final due = task.dueAt;
    final id = notificationIdFor(task.id);
    if (due == null ||
        task.completedAt != null ||
        !due.isAfter(DateTime.now())) {
      await _plugin.cancel(id: id);
      return;
    }
    final notes = (task.notes ?? '').trim();
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: _clip(task.title, 120),
        body: notes.isEmpty ? 'Toque para abrir a tarefa.' : _clip(notes, 160),
        payload: 'task:${task.id}',
        scheduledDate: _instant(due),
        notificationDetails: _taskDetails(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (error, stack) {
      // Agendamento falhou (permissão/serviço): não bloqueia a tarefa.
      debugPrint('[notificacoes] agendar: $error\n$stack');
    }
  }

  Future<void> cancelTaskReminder(String taskId) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: notificationIdFor(taskId));
    } catch (_) {
      // Sem canal: nada a cancelar.
    }
  }

  /// Reagenda os lembretes de tarefas e remove os que não existem mais.
  Future<void> syncTasks(TaskDao dao) async {
    if (!_ready) return;
    try {
      final tasks = await dao.allTasks();
      final future = <int, Task>{};
      for (final task in tasks) {
        final due = task.dueAt;
        if (task.completedAt != null || due == null) continue;
        if (!due.isAfter(DateTime.now())) continue;
        future[notificationIdFor(task.id)] = task;
      }

      final pending = await _plugin.pendingNotificationRequests();
      for (final request in pending) {
        if (request.id < 1000 || request.id >= 9000) continue;
        if (!future.containsKey(request.id)) {
          await _plugin.cancel(id: request.id);
        }
      }
      for (final task in future.values) {
        await scheduleTaskReminder(task);
      }
    } catch (_) {
      // Sem serviço de notificação: o app continua.
    }
  }

  /// Um lembrete no dia 1 de cada mês, 10h, para os próximos seis meses.
  Future<void> scheduleBackupReminders() async {
    if (!_ready) return;
    final now = DateTime.now();
    for (var index = 0; index < 6; index++) {
      final target = DateTime(now.year, now.month + index, 1, 10);
      if (!target.isAfter(now)) continue;
      try {
        await _plugin.zonedSchedule(
          id: 9001 + index,
          title: 'Backup dos dados',
          body: 'Um mês de tarefas e leituras. Salve uma cópia.',
          payload: 'backup',
          scheduledDate: _instant(target),
          notificationDetails: _backupDetails(),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (_) {
        // Segue para o próximo mês.
      }
    }
  }

  /// Mantém a notificação fixa com o dia de hoje: tarefas e leitura.
  Future<void> refreshSummary(AppDatabase database) async {
    if (!_ready) return;
    try {
      final library = LibraryDao(database);
      if (!await library.summaryEnabled()) {
        await cancelSummary();
        return;
      }
      final now = DateTime.now();
      final tasks = await TaskDao(database).allTasks();
      final counts = taskCountsFor(tasks, now);
      final pages = await library.pagesReadOn(now);
      final goal = await library.dailyGoal();
      final summary = summaryFor(
        pending: counts.pending,
        done: counts.done,
        overdue: counts.overdue,
        pagesRead: pages,
        goal: goal,
      );
      await _plugin.show(
        id: dailySummaryId,
        title: summary.title,
        body: summary.body,
        payload: 'summary',
        notificationDetails: _summaryDetails(),
      );
    } catch (error, stack) {
      // Sem canal: o app continua sem o resumo.
      debugPrint('[notificacoes] resumo: $error\n$stack');
    }
  }

  Future<void> cancelSummary() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: dailySummaryId);
    } catch (_) {
      // Sem canal: nada a cancelar.
    }
  }

  NotificationDetails _summaryDetails() => NotificationDetails(
    android: AndroidNotificationDetails(
      'daily',
      'Resumo do dia',
      channelDescription: 'Tarefas de hoje e meta de leitura, sempre à mão.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      ongoing: true,
      autoCancel: false,
      // FLAG_NO_CLEAR: sobrevive ao "Limpar tudo" de launchers que ignoram
      // o ONGOING_EVENT. Sem isso o resumo sumia com o app fechado.
      additionalFlags: Int32List.fromList([0x20]),
      onlyAlertOnce: true,
      showWhen: false,
      silent: true,
      playSound: false,
      enableVibration: false,
      category: AndroidNotificationCategory.status,
      icon: 'ic_notification',
      actions: [
        AndroidNotificationAction(
          'capture',
          'Anotar',
          showsUserInterface: true,
          cancelNotification: false,
        ),
      ],
    ),
  );
  NotificationDetails _taskDetails() => const NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Lembretes',
      channelDescription: 'Avisos de tarefas com data e hora.',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      icon: 'ic_notification',
      actions: [
        AndroidNotificationAction(
          'snooze10',
          'Adiar 10 min',
          showsUserInterface: true,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          'capture',
          'Anotar',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ],
    ),
  );

  NotificationDetails _backupDetails() => const NotificationDetails(
    android: AndroidNotificationDetails(
      'backup',
      'Backup',
      channelDescription: 'Lembrete mensal para salvar o banco de dados.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      icon: 'ic_notification',
      actions: [
        AndroidNotificationAction(
          'openBackup',
          'Fazer backup',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ],
    ),
  );

  /// Instante absoluto: converte a hora local para UTC e agenda no mesmo ponto.
  tz.TZDateTime _instant(DateTime local) =>
      tz.TZDateTime.from(local.toUtc(), tz.UTC);

  static String _clip(String value, int max) =>
      value.length <= max ? value : '${value.substring(0, max - 1)}…';
}
