import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/plan_dao.dart';
import '../../core/db/task_dao.dart';
import '../../core/theme/app_theme.dart';
import '../mascot/capi_portrait.dart';
import 'plan_format.dart';
import 'project_picker.dart';
import 'quick_capture_sheet.dart';
import 'review_page.dart';
import 'triage_actions.dart';

class InboxPage extends StatefulWidget {
  const InboxPage({super.key, required this.database});

  final AppDatabase database;

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  late final PlanDao _planDao = PlanDao(widget.database);
  late final TaskDao _taskDao = TaskDao(widget.database);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Scaffold(
      appBar: AppBar(
        title: Text('Caixa de entrada', style: context.type.titleMedium),
        actions: [
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ReviewPage(database: widget.database),
              ),
            ),
            icon: const Icon(Icons.rate_review_outlined),
            tooltip: 'Revisão semanal',
          ),
        ],
      ),
      body: StreamBuilder<List<Task>>(
        stream: _planDao.watchInbox(),
        builder: (context, inboxSnapshot) {
          if (!inboxSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final inbox = inboxSnapshot.data!;
          return StreamBuilder<List<Task>>(
            stream: _taskDao.watchBucket('someday'),
            builder: (context, somedaySnapshot) {
              final someday = somedaySnapshot.data ?? const <Task>[];
              final now = DateTime.now();
              final first = inbox.isEmpty ? null : inbox.first;
              final onChoice = first == null
                  ? null
                  : (TriageChoice choice) => switch (choice) {
                      TriageChoice.project => _triageToProject(first),
                      TriageChoice.task => _triage(first, 'task'),
                      TriageChoice.someday => _triage(first, 'someday'),
                      TriageChoice.trash => _trash(first),
                    };

              final list = ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 130),
                children: [
                  Text(
                    inbox.isEmpty
                        ? 'Nada esperando triagem.'
                        : 'Capture sem organizar. Aqui cada coisa recebe um '
                              'destino — sem pressa.',
                    style: context.type.bodyMedium?.copyWith(color: t.inkSoft),
                  ),
                  const SizedBox(height: 16),
                  if (inbox.isEmpty)
                    _EmptyInbox(
                      onCapture: () => showQuickCapture(context, dao: _taskDao),
                    )
                  else
                    for (final task in inbox) ...[
                      _InboxCard(
                        task: task,
                        now: now,
                        onProject: () => _triageToProject(task),
                        onTask: () => _triage(task, 'task'),
                        onSomeday: () => _triage(task, 'someday'),
                        onTrash: () => _trash(task),
                      ),
                      const SizedBox(height: 10),
                    ],
                  if (someday.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: PlanLabel('Algum dia · ${someday.length}'),
                        ),
                        Text(
                          'fora do caminho',
                          style: context.type.bodySmall?.copyWith(
                            color: t.inkSoft,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final task in someday) ...[
                      _SomedayCard(
                        task: task,
                        onActivate: () => _taskDao.setBucket(task.id, 'active'),
                        onInbox: () => _taskDao.setBucket(task.id, 'inbox'),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ],
              );
              return TriageShortcutScope(onChoice: onChoice, child: list);
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showQuickCapture(context, dao: _taskDao),
        icon: const Icon(Icons.bolt_rounded),
        label: const Text('Anotar'),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Future<void> _triage(Task task, String action) async {
    HapticFeedback.selectionClick();
    await _planDao.triage(task.id, action: action);
  }

  Future<void> _trash(Task task) async {
    final title = task.title;
    final notes = task.notes;
    await _planDao.triage(task.id, action: 'trash');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('“$title” descartado.'),
        action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () =>
              _taskDao.createTask(title: title, notes: notes, bucket: 'inbox'),
        ),
      ),
    );
  }

  Future<void> _triageToProject(Task task) async {
    final projectId = await _pickProject();
    if (projectId == null) return;
    HapticFeedback.selectionClick();
    await _planDao.triage(task.id, action: 'project', projectId: projectId);
  }

  Future<String?> _pickProject() => pickProject(context, dao: _planDao);
}

class _InboxCard extends StatelessWidget {
  const _InboxCard({
    required this.task,
    required this.now,
    required this.onProject,
    required this.onTask,
    required this.onSomeday,
    required this.onTrash,
  });

  final Task task;
  final DateTime now;
  final VoidCallback onProject;
  final VoidCallback onTask;
  final VoidCallback onSomeday;
  final VoidCallback onTrash;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return PlanCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(task.title, style: type.titleMedium?.copyWith(color: t.ink)),
          if ((task.notes ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              task.notes!,
              style: type.bodySmall?.copyWith(color: t.inkSoft),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 4),
          Text(
            'capturado ${sinceLabel(task.createdAt, now)}',
            style: type.bodySmall?.copyWith(color: t.inkSoft),
          ),
          const SizedBox(height: 8),
          TriageActions(
            onProject: onProject,
            onTask: onTask,
            onSomeday: onSomeday,
            onTrash: onTrash,
          ),
        ],
      ),
    );
  }
}

class _SomedayCard extends StatelessWidget {
  const _SomedayCard({
    required this.task,
    required this.onActivate,
    required this.onInbox,
  });

  final Task task;
  final VoidCallback onActivate;
  final VoidCallback onInbox;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: t.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              task.title,
              style: context.type.bodyMedium?.copyWith(color: t.inkSoft),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            onPressed: onInbox,
            icon: const Icon(Icons.inbox_outlined, size: 20),
            tooltip: 'Voltar para a caixa',
            color: t.inkSoft,
          ),
          IconButton(
            onPressed: onActivate,
            icon: const Icon(Icons.check_circle_outline_rounded, size: 20),
            tooltip: 'Virar tarefa',
            color: t.accent,
          ),
        ],
      ),
    );
  }
}

class _EmptyInbox extends StatelessWidget {
  const _EmptyInbox({required this.onCapture});

  final VoidCallback onCapture;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return PlanCard(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
      child: Column(
        children: [
          const CapiPortrait(size: 108),
          const SizedBox(height: 16),
          Text(
            'Caixa vazia.',
            style: type.headlineSmall?.copyWith(color: t.ink),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Tudo que passar pela sua cabeça pode cair aqui. A organização '
            'fica para a revisão.',
            style: type.bodyMedium?.copyWith(color: t.inkSoft),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: onCapture,
            icon: const Icon(Icons.bolt_rounded, size: 20),
            label: const Text('Anotar algo'),
          ),
        ],
      ),
    );
  }
}
