import 'package:intl/intl.dart';

import '../../core/db/app_database.dart';

enum TaskBucket { overdue, today, tomorrow, later, noDate, done }

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

TaskBucket bucketOf(Task task, DateTime now) {
  if (task.completedAt != null) return TaskBucket.done;
  final due = task.dueAt;
  if (due == null) return TaskBucket.noDate;

  final today = dateOnly(now);
  final dueDay = dateOnly(due);
  if (dueDay.isBefore(today)) return TaskBucket.overdue;
  if (dueDay == today) return TaskBucket.today;
  if (dueDay == today.add(const Duration(days: 1))) return TaskBucket.tomorrow;
  return TaskBucket.later;
}

String capitalize(String value) {
  if (value.isEmpty) return value;
  return value[0].toUpperCase() + value.substring(1);
}

String greeting(DateTime now) {
  final hour = now.hour;
  if (hour < 12) return 'Bom dia';
  if (hour < 18) return 'Boa tarde';
  return 'Boa noite';
}

/// Ex.: "Quinta-feira, 4 de dezembro".
String longDate(DateTime date) {
  final formatted =
      DateFormat("EEEE, d 'de' MMMM", 'pt_BR').format(date);
  return capitalize(formatted);
}

/// Ex.: "Hoje", "Amanhã", "seg, 8 dez".
String dayLabel(DateTime date, DateTime now) {
  final today = dateOnly(now);
  final day = dateOnly(date);
  if (day == today) return 'Hoje';
  if (day == today.add(const Duration(days: 1))) return 'Amanhã';
  if (day == today.subtract(const Duration(days: 1))) return 'Ontem';
  return DateFormat('EEE, d MMM', 'pt_BR').format(date);
}

String timeLabel(DateTime date) => DateFormat('HH:mm').format(date);

String weekdayShort(int weekday) {
  const names = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];
  final index = weekday.clamp(1, 7) - 1;
  return names[index];
}

String repeatLabel(String kind, String? days) {
  switch (kind) {
    case 'daily':
      return 'Diária';
    case 'weekly':
      final parsed = (days ?? '')
          .split(',')
          .where((s) => s.isNotEmpty)
          .map(int.tryParse)
          .whereType<int>()
          .toList()
        ..sort();
      if (parsed.isEmpty) return 'Semanal';
      return parsed.map(weekdayShort).join(' · ');
    case 'monthly':
      return 'Mensal';
    default:
      return 'Nunca';
  }
}

/// Texto curto do prazo, usado na linha de meta do cartão.
String dueLabel(Task task, DateTime now) {
  final due = task.dueAt;
  if (due == null) return 'Sem data';
  return '${dayLabel(due, now).toLowerCase()} · ${timeLabel(due)}';
}
