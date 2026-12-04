import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/task_dao.dart';
import '../../core/theme/app_theme.dart';
import 'task_editor_sheet.dart';
import 'task_format.dart';
import 'task_tile.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key, required this.database});

  final AppDatabase database;

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  late final TaskDao _dao = TaskDao(widget.database);
  bool _showDone = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: StreamBuilder<List<Task>>(
          stream: _dao.watchAllTasks(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final tasks = snapshot.data!;
            final now = DateTime.now();
            final today = dateOnly(now);
            final todayTasks = tasks
                .where((task) =>
                    task.completedAt == null &&
                    task.dueAt != null &&
                    dateOnly(task.dueAt!) == today)
                .toList();
            final todayDone = tasks
                .where((task) =>
                    task.completedAt != null &&
                    dateOnly(task.completedAt!) == today)
                .toList();
            final pending = tasks.where((task) => task.completedAt == null).length;

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 140),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            greeting(now).toUpperCase(),
                            style: type.labelSmall?.copyWith(
                              color: t.inkSoft,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tarefas',
                            style: type.displaySmall?.copyWith(color: t.ink),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            longDate(now),
                            style: type.bodyMedium?.copyWith(color: t.inkSoft),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _ProgressRing(
                      done: todayDone.length,
                      total: todayTasks.length + todayDone.length,
                      pending: pending,
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                if (tasks.isEmpty)
                  _EmptyState(onCreate: _openEditor)
                else
                  ..._buildSections(tasks, now),
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openEditor,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nova tarefa'),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  List<Widget> _buildSections(List<Task> tasks, DateTime now) {
    final t = context.tokens;
    final buckets = <TaskBucket, List<Task>>{};
    for (final task in tasks) {
      buckets.putIfAbsent(bucketOf(task, now), () => []).add(task);
    }
    for (final entry in buckets.entries) {
      entry.value.sort((a, b) {
        if (entry.key == TaskBucket.done) {
          return (b.completedAt ?? b.updatedAt)
              .compareTo(a.completedAt ?? a.updatedAt);
        }
        final da = a.dueAt;
        final db = b.dueAt;
        if (da == null && db == null) {
          return b.createdAt.compareTo(a.createdAt);
        }
        if (da == null) return 1;
        if (db == null) return -1;
        return da.compareTo(db);
      });
    }

    const order = [
      TaskBucket.overdue,
      TaskBucket.today,
      TaskBucket.tomorrow,
      TaskBucket.later,
      TaskBucket.noDate,
      TaskBucket.done,
    ];

    const labels = {
      TaskBucket.overdue: 'Atrasadas',
      TaskBucket.today: 'Hoje',
      TaskBucket.tomorrow: 'Amanhã',
      TaskBucket.later: 'Depois',
      TaskBucket.noDate: 'Sem data',
      TaskBucket.done: 'Concluídas',
    };

    final children = <Widget>[];
    for (final bucket in order) {
      final items = buckets[bucket];
      if (items == null || items.isEmpty) continue;

      if (bucket == TaskBucket.done) {
        children.add(_SectionHeader(
          label: labels[bucket]!,
          count: items.length,
          expanded: _showDone,
          onTap: () => setState(() => _showDone = !_showDone),
        ));
        if (_showDone) {
          children.add(const SizedBox(height: 8));
          children.addAll(items.map((task) => _taskItem(task, now)));
        }
      } else {
        children.add(_SectionHeader(
          label: labels[bucket]!,
          count: items.length,
        ));
        children.add(const SizedBox(height: 8));
        children.addAll(items.map((task) => _taskItem(task, now)));
      }
      children.add(const SizedBox(height: 16));
    }

    if (_showDone && (buckets[TaskBucket.done]?.isEmpty ?? true)) {
      children.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'Nenhuma tarefa concluída ainda.',
          style: context.type.bodySmall?.copyWith(color: t.inkSoft),
        ),
      ));
    }

    return children;
  }

  Widget _taskItem(Task task, DateTime now) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: ValueKey(task.id),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => _confirmDelete(task),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(
            color: t.danger.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(Icons.delete_outline_rounded, color: t.danger),
        ),
        child: TaskTile(
          task: task,
          now: now,
          onTap: () => showTaskEditor(context, dao: _dao, task: task),
          onToggle: () => _dao.setCompleted(task.id, task.completedAt == null),
        ),
      ),
    );
  }

  Future<bool> _confirmDelete(Task task) async {
    final t = context.tokens;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir tarefa?'),
        content: Text(
          '“${task.title}” será removida da lista.',
          style: Theme.of(dialogContext)
              .textTheme
              .bodyMedium
              ?.copyWith(color: t.inkSoft),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: t.danger),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;
    // Exclui aqui e devolve false: o próprio stream remove o cartão.
    // Isso evita o estado inconsistente do Dismissible durante o delete.
    await _dao.deleteTask(task.id);
    return false;
  }

  void _openEditor() => showTaskEditor(context, dao: _dao);
}

class _ProgressRing extends StatelessWidget {
  const _ProgressRing({
    required this.done,
    required this.total,
    required this.pending,
  });

  final int done;
  final int total;
  final int pending;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final progress = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);

    return Semantics(
      label: total == 0
          ? 'Nenhuma tarefa para hoje'
          : '$done de $total tarefas de hoje concluídas. $pending pendentes no total.',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progress),
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          return SizedBox(
            width: 58,
            height: 58,
            child: CustomPaint(
              painter: _RingPainter(
                progress: value,
                track: t.line,
                accent: t.accent,
              ),
              child: Center(
                child: total == 0
                    ? Icon(Icons.eco_rounded, size: 20, color: t.accent)
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$done/$total',
                            style: type.labelMedium?.copyWith(
                              color: t.ink,
                              fontVariations: const [
                                FontVariation('wght', 700),
                              ],
                            ),
                          ),
                          Text(
                            'hoje',
                            style: type.labelSmall?.copyWith(
                              color: t.inkSoft,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.track,
    required this.accent,
  });

  final double progress;
  final Color track;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - 6) / 2;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = track;

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = accent;

    canvas.drawCircle(center, radius, trackPaint);
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.track != track ||
        oldDelegate.accent != accent;
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.label,
    required this.count,
    this.expanded,
    this.onTap,
  });

  final String label;
  final int count;
  final bool? expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    final content = Row(
      children: [
        Text(
          label.toUpperCase(),
          style: type.labelSmall?.copyWith(
            color: t.inkSoft,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: t.surfaceAlt,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count',
            style: type.labelSmall?.copyWith(
              color: t.inkSoft,
              letterSpacing: 0,
              fontVariations: const [FontVariation('wght', 700)],
            ),
          ),
        ),
        if (expanded != null) ...[
          const Spacer(),
          AnimatedRotation(
            turns: expanded! ? 0.5 : 0,
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 180),
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: t.inkSoft,
            ),
          ),
        ],
      ],
    );

    if (onTap == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: content,
      );
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: content,
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: t.line),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: t.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.eco_rounded, color: t.accent, size: 28),
          ),
          const SizedBox(height: 16),
          Text(
            'Tudo tranquilo por aqui.',
            style: type.headlineSmall?.copyWith(color: t.ink),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Uma coisa de cada vez. Adicione a primeira tarefa e o Capi '
            'ajuda a manter o ritmo.',
            style: type.bodyMedium?.copyWith(color: t.inkSoft),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Adicionar tarefa'),
          ),
        ],
      ),
    );
  }
}
