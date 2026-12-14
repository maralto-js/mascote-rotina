import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/task_dao.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/page_glow.dart';
import '../../core/ui/page_header.dart';
import '../focus/focus_home_card.dart';
import '../library/reading_home_card.dart';
import '../mascot/capi_lines.dart';
import '../mascot/capi_mood.dart';
import '../mascot/capi_portrait.dart';
import '../mascot/capi_speech.dart';
import '../plan/plan_home_cards.dart';
import '../plan/quick_capture_sheet.dart';
import '../settings/settings_page.dart';
import 'task_editor_sheet.dart';
import 'task_format.dart';
import 'task_tile.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key, required this.database, this.onOpenLibrary});

  final AppDatabase database;
  final VoidCallback? onOpenLibrary;

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  late final TaskDao _dao = TaskDao(widget.database);
  bool _showDone = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: t.bg,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: isDark
            ? Brightness.light
            : Brightness.dark,
        systemStatusBarContrastEnforced: false,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(child: PageGlow()),
            SafeArea(
              bottom: false,
              child: StreamBuilder<List<Task>>(
                stream: _dao.watchActiveTasks(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final tasks = snapshot.data!;
                  final now = DateTime.now();
                  final stats = _DayStats.from(tasks, now);

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 170),
                    children: [
                      PageHeader(
                        eyebrow: greeting(now),
                        title: 'Tarefas',
                        subtitle: longDate(now),
                        actions: [
                          IconButton(
                            onPressed: _openSettings,
                            icon: const Icon(Icons.settings_outlined),
                            tooltip: 'Ajustes e backup',
                            color: t.inkSoft,
                          ),
                          IconButton(
                            onPressed: _openEditor,
                            icon: const Icon(Icons.add_rounded),
                            tooltip: 'Nova tarefa com data',
                            style: IconButton.styleFrom(
                              backgroundColor: t.surface,
                              side: BorderSide(color: t.line),
                            ),
                            color: t.ink,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _TodayCard(
                        stats: stats,
                        showMascot: tasks.isNotEmpty,
                        onPlanTomorrow: _planTomorrow,
                      ),
                      WeeklyFocusCard(database: widget.database),
                      const SizedBox(height: 14),
                      ReadingHomeCard(
                        database: widget.database,
                        onOpenLibrary: widget.onOpenLibrary,
                      ),
                      PlanHomeCard(database: widget.database),
                      FocusHomeCard(database: widget.database),
                      StaleProjectCard(database: widget.database),
                      const SizedBox(height: 26),
                      if (tasks.isEmpty)
                        _EmptyState(onCreate: _openEditor)
                      else
                        ..._buildSections(tasks, now),
                    ],
                  );
                },
              ),
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 132,
              child: IgnorePointer(child: _BottomScrim()),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => showQuickCapture(context, dao: _dao),
          icon: const Icon(Icons.bolt_rounded),
          label: const Text('Anotar'),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(database: widget.database),
      ),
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
          return (b.completedAt ?? b.updatedAt).compareTo(
            a.completedAt ?? a.updatedAt,
          );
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

      final dotColor = _bucketColor(bucket, t);

      if (bucket == TaskBucket.done) {
        children.add(
          _SectionHeader(
            label: labels[bucket]!,
            count: items.length,
            dotColor: dotColor,
            expanded: _showDone,
            onTap: () => setState(() => _showDone = !_showDone),
          ),
        );
        if (_showDone) {
          children.add(const SizedBox(height: 8));
          children.addAll(items.map((task) => _taskItem(task, now)));
        }
      } else {
        children.add(
          _SectionHeader(
            label: labels[bucket]!,
            count: items.length,
            dotColor: dotColor,
          ),
        );
        children.add(const SizedBox(height: 8));
        children.addAll(items.map((task) => _taskItem(task, now)));
      }
      children.add(const SizedBox(height: 16));
    }

    return children;
  }

  Color _bucketColor(TaskBucket bucket, AppColors t) {
    switch (bucket) {
      case TaskBucket.overdue:
        return t.danger;
      case TaskBucket.today:
        return t.accent;
      case TaskBucket.tomorrow:
        return t.amber;
      case TaskBucket.later:
        return t.inkSoft.withValues(alpha: 0.55);
      case TaskBucket.noDate:
        return t.inkSoft.withValues(alpha: 0.28);
      case TaskBucket.done:
        return t.done;
    }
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
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            color: t.danger,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Icon(Icons.delete_outline_rounded, color: t.onAccent, size: 20),
              const SizedBox(width: 6),
              Text(
                'Excluir',
                style: context.type.labelLarge?.copyWith(color: t.onAccent),
              ),
            ],
          ),
        ),
        child: TaskTile(
          task: task,
          now: now,
          onTap: () => showTaskEditor(context, dao: _dao, task: task),
          onToggle: () async {
            HapticFeedback.lightImpact();
            final completing = task.completedAt == null;
            await _dao.setCompleted(task.id, completing);
            if (completing) {
              CapiController.instance.react(CapiMood.happy);
              CapiController.instance.say(CapiLines.taskDone);
            }
            _syncNotifications();
          },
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
          style: Theme.of(dialogContext).textTheme.bodyMedium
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
    // Exclui aqui e devolve false: o stream remove o cartão sozinho.
    await _dao.deleteTask(task.id);
    _syncNotifications();
    return false;
  }

  void _openEditor() => showTaskEditor(context, dao: _dao);

  /// O dia fechado aponta para a frente: a primeira tarefa de amanhã.
  void _planTomorrow() {
    final now = DateTime.now();
    showTaskEditor(
      context,
      dao: _dao,
      initialDueAt: DateTime(now.year, now.month, now.day + 1, 9),
    );
  }

  /// Reancora os lembretes depois de concluir, excluir ou editar.
  void _syncNotifications() {
    unawaited(NotificationService.instance.syncTasks(_dao));
  }
}

class _DayStats {
  const _DayStats({
    required this.doneToday,
    required this.totalToday,
    required this.pending,
    required this.overdue,
  });

  final int doneToday;
  final int totalToday;
  final int pending;
  final int overdue;

  double get progress =>
      totalToday == 0 ? 0 : (doneToday / totalToday).clamp(0.0, 1.0);

  factory _DayStats.from(List<Task> tasks, DateTime now) {
    final today = dateOnly(now);
    var doneToday = 0;
    var todayPending = 0;
    var pending = 0;
    var overdue = 0;

    for (final task in tasks) {
      if (task.completedAt != null) {
        if (dateOnly(task.completedAt!) == today) doneToday++;
        continue;
      }
      pending++;
      final due = task.dueAt;
      if (due == null) continue;
      final dueDay = dateOnly(due);
      if (dueDay == today) todayPending++;
      if (dueDay.isBefore(today)) overdue++;
    }

    return _DayStats(
      doneToday: doneToday,
      totalToday: doneToday + todayPending,
      pending: pending,
      overdue: overdue,
    );
  }
}

/// Tempo do balão de fala; zero quando o sistema pede menos animação.
Duration _fadeLength(BuildContext context) =>
    (MediaQuery.maybeOf(context)?.disableAnimations ?? false)
    ? Duration.zero
    : const Duration(milliseconds: 240);

class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.stats,
    required this.showMascot,
    required this.onPlanTomorrow,
  });

  final _DayStats stats;
  final bool showMascot;
  final VoidCallback onPlanTomorrow;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final empty = stats.totalToday == 0;
    final closed = !empty && stats.doneToday == stats.totalToday;

    final headline = empty
        ? 'Dia livre'
        : closed
        ? 'Tudo feito'
        : '${stats.doneToday} de ${stats.totalToday}';
    final caption = empty
        ? 'nada marcado para hoje'
        : closed
        ? '${stats.doneToday} de ${stats.totalToday} · concluídas hoje'
        : 'concluídas hoje';
    final support = empty
        ? 'Aproveite o dia.'
        : stats.overdue > 0
        ? '${stats.overdue} ${stats.overdue == 1 ? 'atrasada' : 'atrasadas'}'
        : stats.pending > 0
        ? '${stats.pending} ${stats.pending == 1 ? 'pendente' : 'pendentes'} no total'
        : closed
        ? 'Dia fechado. Amanhã tem mais.'
        : 'Tudo concluído';

    return Semantics(
      label: empty
          ? 'Dia livre, nada marcado para hoje'
          : closed
          ? 'Dia concluído: ${stats.doneToday} de ${stats.totalToday} '
                'concluídas hoje.'
          : '${stats.doneToday} de ${stats.totalToday} concluídas hoje. '
                '${stats.pending} pendentes no total.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final heroSize = constraints.maxWidth < 320 ? 132.0 : 152.0;
          // O texto termina antes do rosto, não embaixo dele.
          final inset = showMascot ? heroSize * 0.7 : 0.0;

          return Container(
            decoration: BoxDecoration(
              color: t.accentSoft,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: t.accent.withValues(alpha: 0.18)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                  child: Padding(
                    padding: EdgeInsets.only(right: inset),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SEU DIA',
                          style: type.labelSmall?.copyWith(
                            color: t.inkSoft,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          headline,
                          style: tabular(
                            closed
                                ? (type.headlineMedium?.copyWith(color: t.ink))
                                : (type.displaySmall?.copyWith(
                                    fontSize: 32,
                                    height: 1.05,
                                    color: t.ink,
                                  )),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          caption,
                          style: type.bodySmall?.copyWith(color: t.inkSoft),
                        ),
                        const SizedBox(height: 14),
                        if (!empty) ...[
                          _ProgressBar(
                            value: stats.progress,
                            color: closed ? t.amber : t.accent,
                          ),
                          const SizedBox(height: 10),
                        ],
                        AnimatedSize(
                          duration: _fadeLength(context),
                          alignment: Alignment.centerLeft,
                          // Largura cheia: o balão entra sem ser recortado
                          // enquanto a altura anima da linha de apoio para o
                          // cartão de fala.
                          child: SizedBox(
                            width: double.infinity,
                            child: ListenableBuilder(
                              listenable: CapiController.instance,
                              builder: (context, _) {
                                final line = CapiController.instance.line;
                                return AnimatedSwitcher(
                                  duration: _fadeLength(context),
                                  switchInCurve: Curves.easeOut,
                                  switchOutCurve: Curves.easeIn,
                                  layoutBuilder:
                                      (currentChild, previousChildren) => Stack(
                                        alignment: Alignment.centerLeft,
                                        children: [
                                          ...previousChildren,
                                          ?currentChild,
                                        ],
                                      ),
                                  child: line == null
                                      ? Text(
                                          support,
                                          key: ValueKey('apoio:$support'),
                                          style: type.bodySmall?.copyWith(
                                            color: stats.overdue > 0
                                                ? t.danger
                                                : t.inkSoft,
                                            fontVariations: const [
                                              FontVariation('wght', 600),
                                            ],
                                          ),
                                        )
                                      : CapiSpeechBubble(
                                          key: ValueKey('fala:$line'),
                                          text: line,
                                        ),
                                );
                              },
                            ),
                          ),
                        ),
                        if (closed) ...[
                          const SizedBox(height: 12),
                          _PlanTomorrowButton(onTap: onPlanTomorrow),
                        ],
                      ],
                    ),
                  ),
                ),
                if (showMascot)
                  Positioned(
                    right: -heroSize * 0.06,
                    bottom: -heroSize * 0.06,
                    child: CapiPortrait(
                      size: heroSize,
                      framed: false,
                      mood: closed ? CapiMood.happy : null,
                      label: closed
                          ? 'Capi, dia concluído'
                          : 'Capi, ${stats.doneToday} de '
                                '${stats.totalToday} concluídas hoje',
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Um CTA só no fim do dia; largura do texto acompanha a fonte do sistema.
class _PlanTomorrowButton extends StatelessWidget {
  const _PlanTomorrowButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Material(
      color: t.accent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Icon(Icons.edit_calendar_rounded, size: 18, color: t.onAccent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Planejar amanhã',
                  style: type.labelLarge?.copyWith(color: t.onAccent),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value, this.color});

  final double value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, animated, child) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: animated,
            minHeight: 6,
            backgroundColor: t.surface.withValues(alpha: 0.66),
            color: color ?? t.accent,
          ),
        );
      },
    );
  }
}

class _BottomScrim extends StatelessWidget {
  const _BottomScrim();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.bg.withValues(alpha: 0), t.bg],
          stops: const [0, 0.62],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.label,
    required this.count,
    required this.dotColor,
    this.expanded,
    this.onTap,
  });

  final String label;
  final int count;
  final Color dotColor;
  final bool? expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    final content = Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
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
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: t.line),
      ),
      child: Column(
        children: [
          const CapiPortrait(size: 136, framed: false),
          const SizedBox(height: 18),
          Text(
            'Nada marcado por aqui.',
            style: type.headlineSmall?.copyWith(color: t.ink),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Uma coisa de cada vez. Adicione a primeira e o Capi acompanha '
            'o ritmo com você.',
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
