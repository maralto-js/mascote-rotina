import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/theme/app_theme.dart';
import 'task_format.dart';

/// Cartão de tarefa com o círculo de conclusão que preenche no verde do Capi.
class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.now,
    required this.onTap,
    required this.onToggle,
  });

  final Task task;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final done = task.completedAt != null;
    final overdue = bucketOf(task, now) == TaskBucket.overdue;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - value)),
            child: child,
          ),
        );
      },
      child: Material(
        color: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: t.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _CheckCircle(
                  checked: done,
                  onTap: onToggle,
                  reduceMotion: reduceMotion,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        task.title,
                        style: type.titleMedium?.copyWith(
                          color: done ? t.done : t.ink,
                          decoration:
                              done ? TextDecoration.lineThrough : null,
                          decorationColor: t.done,
                          decorationThickness: 1.4,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      _MetaLine(
                        task: task,
                        now: now,
                        done: done,
                        overdue: overdue,
                      ),
                      if ((task.notes ?? '').isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          task.notes!.trim(),
                          style: type.bodySmall?.copyWith(color: t.inkSoft),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckCircle extends StatelessWidget {
  const _CheckCircle({
    required this.checked,
    required this.onTap,
    required this.reduceMotion,
  });

  final bool checked;
  final VoidCallback onTap;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 160);

    return Semantics(
      button: true,
      checked: checked,
      label: checked ? 'Reabrir tarefa' : 'Concluir tarefa',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              width: 27,
              height: 27,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: checked ? t.accent : Colors.transparent,
                border: Border.all(
                  color: checked ? t.accent : t.line,
                  width: 1.6,
                ),
              ),
              child: Center(
                child: AnimatedScale(
                  scale: checked ? 1 : 0,
                  duration: duration,
                  curve: Curves.easeOutBack,
                  child: Icon(
                    Icons.check_rounded,
                    size: 17,
                    color: t.onAccent,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({
    required this.task,
    required this.now,
    required this.done,
    required this.overdue,
  });

  final Task task;
  final DateTime now;
  final bool done;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final color = done ? t.done : (overdue ? t.danger : t.inkSoft);
    final style = type.bodySmall?.copyWith(color: color);

    if (done && task.completedAt != null) {
      final when = dayLabel(task.completedAt!, now);
      final phrase = (when == 'Hoje' || when == 'Ontem' || when == 'Amanhã')
          ? 'Concluída ${when.toLowerCase()}'
          : 'Concluída em ${when.toLowerCase()}';
      return Text(
        phrase,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    return Row(
      children: [
        Icon(Icons.schedule_rounded, size: 14, color: color),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            overdue ? 'Atrasada · ${dueLabel(task, now)}' : dueLabel(task, now),
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (task.repeatKind != 'none') ...[
          const SizedBox(width: 10),
          Icon(Icons.repeat_rounded, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              repeatLabel(task.repeatKind, task.repeatDays),
              style: style,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}
