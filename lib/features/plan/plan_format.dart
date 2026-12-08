import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

const _months = [
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez',
];

/// Segunda-feira às 00:00 locais.
DateTime startOfWeek(DateTime value) {
  final day = DateTime(value.year, value.month, value.day);
  return day.subtract(Duration(days: day.weekday - 1));
}

String dayMonth(DateTime value) => '${value.day} ${_months[value.month - 1]}';

String weekRangeLabel(DateTime start) {
  final end = start.add(const Duration(days: 6));
  if (start.month == end.month) {
    return '${start.day}–${end.day} de ${_months[start.month - 1]}';
  }
  return '${dayMonth(start)} – ${dayMonth(end)}';
}

String monthLabel(DateTime value) =>
    '${_months[value.month - 1]} de ${value.year}';

/// "há 12 dias", "hoje", "ontem".
String sinceLabel(DateTime? value, DateTime now) {
  if (value == null) return 'sem atividade';
  final days = DateTime(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime(value.year, value.month, value.day)).inDays;
  if (days <= 0) return 'hoje';
  if (days == 1) return 'ontem';
  return 'há $days dias';
}

const moodLabels = {
  1: 'Pesada',
  2: 'Difícil',
  3: 'Neutra',
  4: 'Boa',
  5: 'Ótima',
};

/// Rosto redondo para cada nota de humor — o app não usa emoji na interface.
IconData moodIcon(int mood) => switch (mood) {
  1 => Icons.sentiment_very_dissatisfied_rounded,
  2 => Icons.sentiment_dissatisfied_rounded,
  3 => Icons.sentiment_neutral_rounded,
  4 => Icons.sentiment_satisfied_rounded,
  _ => Icons.sentiment_very_satisfied_rounded,
};

/// Cartão de papel usado nas telas de projeto e revisão.
class PlanCard extends StatelessWidget {
  const PlanCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.color,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(24);
    return Material(
      color: color ?? t.surface,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: t.line),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Rótulo em caixa alta com espaçamento, como nas outras telas.
class PlanLabel extends StatelessWidget {
  const PlanLabel(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Text(
      text.toUpperCase(),
      style: context.type.labelSmall?.copyWith(
        color: color ?? t.inkSoft,
        letterSpacing: 1.3,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
