import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/plan_dao.dart';
import '../../core/db/task_dao.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../mascot/capi_mood.dart';
import '../mascot/capi_portrait.dart';
import '../tasks/task_editor_sheet.dart';
import '../tasks/task_tile.dart';
import 'next_action_picker.dart';
import 'plan_format.dart';
import 'project_editor_sheet.dart';

class ProjectDetailPage extends StatefulWidget {
  const ProjectDetailPage({
    super.key,
    required this.database,
    required this.projectId,
  });

  final AppDatabase database;
  final String projectId;

  @override
  State<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends State<ProjectDetailPage> {
  late final PlanDao _planDao = PlanDao(widget.database);
  late final TaskDao _taskDao = TaskDao(widget.database);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Project?>(
      stream: _planDao.watchProject(widget.projectId),
      builder: (context, projectSnapshot) {
        final project = projectSnapshot.data;
        if (projectSnapshot.connectionState == ConnectionState.waiting &&
            project == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (project == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Projeto')),
            body: const Center(child: Text('Este projeto não existe mais.')),
          );
        }

        return StreamBuilder<List<Task>>(
          stream: _planDao.watchEveryTask(),
          builder: (context, tasksSnapshot) {
            final tasks = tasksSnapshot.data ?? const <Task>[];
            final open =
                tasks
                    .where(
                      (task) =>
                          task.projectId == project.id &&
                          task.completedAt == null,
                    )
                    .toList()
                  ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
            final next = _nextAction(project, tasks);
            final now = DateTime.now();

            return Scaffold(
              appBar: AppBar(
                title: Text('Projeto', style: context.type.titleMedium),
                actions: [
                  IconButton(
                    onPressed: () => showProjectEditor(
                      context,
                      dao: _planDao,
                      project: project,
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Editar projeto',
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Mais opções do projeto',
                    onSelected: (value) => _onMenu(value, project),
                    itemBuilder: (context) => _menuItems(project),
                  ),
                ],
              ),
              body: ListView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
                children: [
                  _ProjectHeader(project: project, now: now),
                  const SizedBox(height: 16),
                  _NextActionCard(
                    project: project,
                    nextAction: next,
                    onChoose: () => _pickNextAction(project, open),
                    onCreate: () => _createNextAction(project),
                    onToggle: next == null
                        ? null
                        : () async {
                            HapticFeedback.lightImpact();
                            await _taskDao.setCompleted(next.id, true);
                            CapiController.instance.react(CapiMood.happy);
                            _syncNotifications();
                          },
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'TAREFAS DO PROJETO',
                          style: context.type.labelSmall?.copyWith(
                            color: context.tokens.inkSoft,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      if (open.isNotEmpty)
                        Text(
                          '${open.length}',
                          style: context.type.labelSmall?.copyWith(
                            color: context.tokens.inkSoft,
                            letterSpacing: 0,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (open.isEmpty)
                    const _EmptyTasks()
                  else
                    for (final task in open) ...[
                      _TaskRow(
                        task: task,
                        now: now,
                        isNext: task.id == project.nextActionId,
                        onTap: () =>
                            showTaskEditor(context, dao: _taskDao, task: task),
                        onToggle: () async {
                          HapticFeedback.lightImpact();
                          await _taskDao.setCompleted(task.id, true);
                          CapiController.instance.react(CapiMood.happy);
                          _syncNotifications();
                        },
                        onDelete: () => _deleteTask(task),
                      ),
                      const SizedBox(height: 8),
                    ],
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: () => _addTask(project),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('Adicionar tarefa'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Task? _nextAction(Project project, List<Task> tasks) {
    final id = project.nextActionId;
    if (id == null) return null;
    for (final task in tasks) {
      if (task.id == id && task.completedAt == null) return task;
    }
    return null;
  }

  List<PopupMenuEntry<String>> _menuItems(Project project) {
    final t = context.tokens;
    final delete = PopupMenuItem(
      value: 'delete',
      child: Text('Excluir projeto', style: TextStyle(color: t.danger)),
    );
    switch (project.status) {
      case 'active':
        return [
          const PopupMenuItem(value: 'pause', child: Text('Pausar projeto')),
          const PopupMenuItem(
            value: 'complete',
            child: Text('Concluir projeto'),
          ),
          const PopupMenuItem(
            value: 'archive',
            child: Text('Arquivar projeto'),
          ),
          delete,
        ];
      case 'paused':
        return [
          const PopupMenuItem(value: 'resume', child: Text('Retomar projeto')),
          const PopupMenuItem(
            value: 'complete',
            child: Text('Concluir projeto'),
          ),
          const PopupMenuItem(
            value: 'archive',
            child: Text('Arquivar projeto'),
          ),
          delete,
        ];
      case 'done':
        return [
          const PopupMenuItem(value: 'resume', child: Text('Reabrir projeto')),
          const PopupMenuItem(
            value: 'archive',
            child: Text('Arquivar projeto'),
          ),
          delete,
        ];
      default:
        return [
          const PopupMenuItem(
            value: 'resume',
            child: Text('Restaurar projeto'),
          ),
          delete,
        ];
    }
  }

  Future<void> _onMenu(String value, Project project) async {
    switch (value) {
      case 'edit':
        await showProjectEditor(context, dao: _planDao, project: project);
      case 'pause':
        await _planDao.setProjectStatus(project.id, 'paused');
      case 'resume':
        await _planDao.setProjectStatus(project.id, 'active');
        await _planDao.touchProject(project.id);
      case 'complete':
        await _planDao.setProjectStatus(project.id, 'done');
      case 'archive':
        await _planDao.setProjectStatus(project.id, 'archived');
      case 'delete':
        await _confirmDelete(project);
    }
  }

  Future<void> _confirmDelete(Project project) async {
    final t = context.tokens;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir projeto?'),
        content: Text(
          '“${project.name}” será removido. As tarefas continuam existindo, '
          'sem projeto.',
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
    if (confirmed != true) return;
    await _planDao.deleteProject(project.id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _pickNextAction(Project project, List<Task> open) async {
    final choice = await showNextActionPicker(
      context,
      project: project,
      open: open,
    );
    if (choice == null) return;
    if (choice == '__new__') {
      await _createNextAction(project);
      return;
    }
    await _planDao.setNextAction(project.id, choice.isEmpty ? null : choice);
    await _planDao.touchProject(project.id);
  }

  Future<void> _createNextAction(Project project) async {
    final created = await showTaskEditor(
      context,
      dao: _taskDao,
      projectId: project.id,
    );
    if (created == null) return;
    await _planDao.setNextAction(project.id, created.id);
    await _planDao.touchProject(project.id);
  }

  Future<void> _addTask(Project project) async {
    await showTaskEditor(context, dao: _taskDao, projectId: project.id);
  }

  Future<bool> _deleteTask(Task task) async {
    final t = context.tokens;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir tarefa?'),
        content: Text(
          '“${task.title}” será removida.',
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
    await _taskDao.deleteTask(task.id);
    _syncNotifications();
    return true;
  }

  /// Reancora os lembretes depois de concluir ou excluir.
  void _syncNotifications() {
    unawaited(NotificationService.instance.syncTasks(_taskDao));
  }
}

class _ProjectHeader extends StatelessWidget {
  const _ProjectHeader({required this.project, required this.now});

  final Project project;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final stale = _isStale(project, now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                project.name,
                style: type.headlineMedium?.copyWith(color: t.ink),
              ),
            ),
            const SizedBox(width: 10),
            _StatusPill(status: project.status, stale: stale),
          ],
        ),
        if ((project.outcome ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            project.outcome!,
            style: type.bodyLarge?.copyWith(color: t.inkSoft),
          ),
        ],
        const SizedBox(height: 10),
        Text(
          stale
              ? 'Sem atividade ${sinceLabel(project.lastActivityAt, now)} — o '
                    'Capi vai perguntar se vale continuar.'
              : 'Última atividade ${sinceLabel(project.lastActivityAt, now)}.',
          style: type.bodySmall?.copyWith(color: stale ? t.amber : t.inkSoft),
        ),
      ],
    );
  }

  static bool _isStale(Project project, DateTime now) {
    final last = project.lastActivityAt;
    if (last == null || project.status != 'active') return false;
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(last.year, last.month, last.day)).inDays;
    return days > project.staleDays;
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.stale});

  final String status;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (label, color, background) = switch (status) {
      'paused' => ('pausado', t.inkSoft, t.surfaceAlt),
      'done' => ('concluído', t.done, t.accentSoft),
      'archived' => ('arquivado', t.inkSoft, t.surfaceAlt),
      _ =>
        stale
            ? ('parado', t.amber, t.amber.withValues(alpha: 0.14))
            : ('ativo', t.accent, t.accentSoft),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: context.type.labelSmall?.copyWith(
          color: color,
          letterSpacing: 0.2,
          fontVariations: const [FontVariation('wght', 650)],
        ),
      ),
    );
  }
}

class _NextActionCard extends StatelessWidget {
  const _NextActionCard({
    required this.project,
    required this.nextAction,
    required this.onChoose,
    required this.onCreate,
    required this.onToggle,
  });

  final Project project;
  final Task? nextAction;
  final VoidCallback onChoose;
  final VoidCallback onCreate;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final hasNext = nextAction != null;
    final editable = project.status == 'active';

    return Container(
      decoration: BoxDecoration(
        color: hasNext ? t.surface : t.amber.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: hasNext ? t.line : t.amber.withValues(alpha: 0.32),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: PlanLabel(
                  'Próxima ação',
                  color: hasNext ? t.accent : t.amber,
                ),
              ),
              if (editable && hasNext)
                TextButton(onPressed: onChoose, child: const Text('Trocar')),
            ],
          ),
          const SizedBox(height: 4),
          if (hasNext)
            Row(
              children: [
                IconButton(
                  onPressed: onToggle,
                  icon: const Icon(Icons.radio_button_unchecked_rounded),
                  color: t.accent,
                  tooltip: 'Concluir próxima ação',
                ),
                Expanded(
                  child: Text(
                    nextAction!.title,
                    style: type.titleMedium?.copyWith(color: t.ink),
                  ),
                ),
                if (editable)
                  IconButton(
                    onPressed: onChoose,
                    icon: const Icon(Icons.swap_horiz_rounded),
                    tooltip: 'Escolher outra',
                    color: t.inkSoft,
                  ),
              ],
            )
          else ...[
            Text(
              'Um projeto sem próxima ação vira intenção parada. Escolha o '
              'próximo passo concreto.',
              style: type.bodyMedium?.copyWith(color: t.inkSoft),
            ),
            if (editable) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: onChoose,
                    icon: const Icon(Icons.checklist_rounded, size: 18),
                    label: const Text('Escolher tarefa'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onCreate,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Criar'),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.task,
    required this.now,
    required this.isNext,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });

  final Task task;
  final DateTime now;
  final bool isNext;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final Future<bool> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: t.danger,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Icon(Icons.delete_outline_rounded, color: t.onAccent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isNext)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
              child: Text(
                'PRÓXIMA AÇÃO',
                style: context.type.labelSmall?.copyWith(
                  color: t.accent,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          TaskTile(task: task, now: now, onTap: onTap, onToggle: onToggle),
        ],
      ),
    );
  }
}

class _EmptyTasks extends StatelessWidget {
  const _EmptyTasks();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return PlanCard(
      child: Column(
        children: [
          const CapiPortrait(size: 76),
          const SizedBox(height: 10),
          Text(
            'Nenhuma tarefa aberta.',
            style: context.type.titleMedium?.copyWith(color: t.ink),
          ),
          const SizedBox(height: 4),
          Text(
            'Que tal escrever o próximo passo?',
            style: context.type.bodySmall?.copyWith(color: t.inkSoft),
          ),
        ],
      ),
    );
  }
}
