import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/plan_dao.dart';
import '../../core/db/task_dao.dart';
import '../../core/theme/app_theme.dart';
import '../mascot/capi_portrait.dart';
import '../tasks/task_editor_sheet.dart';
import 'next_action_picker.dart';
import 'plan_format.dart';
import 'project_picker.dart';
import 'triage_actions.dart';

const _stepTitles = ['Fechar', 'Esvaziar', 'Revisar projetos', 'Escolher'];

class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key, required this.database, this.weekStart});

  final AppDatabase database;
  final DateTime? weekStart;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  late final PlanDao _dao = PlanDao(widget.database);
  late final TaskDao _taskDao = TaskDao(widget.database);

  late DateTime _weekStart;
  final TextEditingController _notes = TextEditingController();
  final TextEditingController _focusTitle = TextEditingController();

  WeeklyReview? _review;
  WeekSnapshot? _snapshot;
  int _step = 0;
  int? _mood;
  bool _loading = true;
  bool _busy = false;

  bool get _completed => _review?.completedAt != null;

  @override
  void initState() {
    super.initState();
    _weekStart = startOfWeek(widget.weekStart ?? DateTime.now());
    _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    _focusTitle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final review = await _dao.reviewForWeek(_weekStart);
    final snapshot = await _dao.snapshotFor(_weekStart);
    if (!mounted) return;
    setState(() {
      _review = review;
      _snapshot = snapshot;
      _mood = review.mood;
      _notes.text = review.notes ?? '';
      _step = review.completedAt != null
          ? 4
          : review.currentStep.clamp(0, 3).toInt();
      _loading = false;
      _busy = false;
    });
  }

  bool get _canGoNextWeek => _weekStart.isBefore(startOfWeek(DateTime.now()));

  void _shiftWeek(int weeks) {
    final next = _weekStart.add(Duration(days: 7 * weeks));
    if (next.isAfter(startOfWeek(DateTime.now()))) return;
    setState(() => _weekStart = next);
    _load();
  }

  Future<void> _advance() async {
    final review = _review;
    if (review == null || _busy) return;
    if (_step == 3) {
      await _finish();
      return;
    }
    final next = (_step + 1).clamp(0, 4);
    setState(() => _busy = true);
    await _dao.saveReviewStep(
      review.id,
      next,
      mood: _step == 0 ? _mood : null,
      notes: _notes.text,
    );
    if (!mounted) return;
    setState(() {
      _step = next;
      _busy = false;
    });
  }

  Future<void> _goBack() async {
    final review = _review;
    if (review == null || _busy) return;
    if (_step == 0) {
      Navigator.of(context).pop();
      return;
    }
    final previous = _step - 1;
    setState(() => _busy = true);
    await _dao.saveReviewStep(review.id, previous, notes: _notes.text);
    if (!mounted) return;
    setState(() {
      _step = previous;
      _busy = false;
    });
  }

  Future<void> _finish() async {
    final review = _review;
    if (review == null || _busy) return;
    setState(() => _busy = true);
    final snapshot = await _dao.snapshotFor(_weekStart);
    await _dao.completeReview(
      review.id,
      snapshot: snapshot,
      mood: _mood,
      notes: _notes.text,
    );
    if (!mounted) return;
    await _load();
  }

  Future<void> _reopen() async {
    final review = _review;
    if (review == null) return;
    await _dao.reopenReview(review.id);
    await _load();
  }

  Future<void> _addFocus({String? title, String? taskId}) async {
    final review = _review;
    if (review == null) return;
    final text = (title ?? _focusTitle.text).trim();
    if (text.isEmpty) return;
    final added = await _dao.addFocus(review.id, title: text, taskId: taskId);
    if (!mounted) return;
    if (!added) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Só três prioridades por semana.')),
      );
      return;
    }
    HapticFeedback.selectionClick();
    _focusTitle.clear();
    FocusScope.of(context).unfocus();
  }

  Future<void> _triage(Task task, String action) async {
    HapticFeedback.selectionClick();
    await _dao.triage(task.id, action: action);
  }

  Future<void> _triageToProject(Task task) async {
    final projectId = await pickProject(context, dao: _dao);
    if (projectId == null) return;
    await _dao.triage(task.id, action: 'project', projectId: projectId);
  }

  Future<void> _trash(Task task) async {
    final title = task.title;
    final notes = task.notes;
    await _dao.triage(task.id, action: 'trash');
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

  Future<void> _defineNextAction(Project project, List<Task> open) async {
    final choice = await showNextActionPicker(
      context,
      project: project,
      open: open,
    );
    if (choice == null) return;
    if (!mounted) return;
    if (choice == '__new__') {
      final created = await showTaskEditor(
        context,
        dao: _taskDao,
        projectId: project.id,
      );
      if (created == null) return;
      await _dao.setNextAction(project.id, created.id);
      await _dao.touchProject(project.id);
      return;
    }
    await _dao.setNextAction(project.id, choice.isEmpty ? null : choice);
    await _dao.touchProject(project.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final review = _review;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Fechar revisão',
        ),
        title: Text('Revisão semanal', style: context.type.titleMedium),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: _ReviewHeader(
                weekStart: _weekStart,
                step: _step,
                completed: _completed,
                canGoNext: _canGoNextWeek,
                onPrevious: () => _shiftWeek(-1),
                onNext: () => _shiftWeek(1),
              ),
            ),
            Expanded(
              child: _loading || review == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                      children: [_buildStep(review)],
                    ),
            ),
            if (!_loading && review != null)
              Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  12 + MediaQuery.paddingOf(context).bottom,
                ),
                decoration: BoxDecoration(
                  color: t.surface,
                  border: Border(top: BorderSide(color: t.line)),
                ),
                child: _buildFooter(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep(WeeklyReview review) {
    switch (_step) {
      case 0:
        return _CloseStep(
          snapshot: _snapshot,
          mood: _mood,
          notes: _notes,
          onMood: (value) => setState(() => _mood = value),
        );
      case 1:
        return _EmptyStep(
          dao: _dao,
          now: DateTime.now(),
          onTriage: _triage,
          onProject: _triageToProject,
          onTrash: _trash,
        );
      case 2:
        return _ProjectsStep(
          dao: _dao,
          now: DateTime.now(),
          onDefine: _defineNextAction,
        );
      case 3:
        return _ChooseStep(
          dao: _dao,
          reviewId: review.id,
          controller: _focusTitle,
          onAdd: _addFocus,
          onRemove: (id) => _dao.removeFocus(id),
        );
      default:
        return _DoneStep(review: review, dao: _dao, now: DateTime.now());
    }
  }

  Widget _buildFooter() {
    if (_step == 4) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _reopen,
              child: const Text('Editar revisão'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Voltar ao início'),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        if (_step > 0) ...[
          TextButton(
            onPressed: _busy ? null : _goBack,
            child: const Text('Voltar'),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: FilledButton.icon(
            onPressed: _busy ? null : _advance,
            icon: _busy
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.tokens.onAccent,
                    ),
                  )
                : Icon(
                    _step == 3
                        ? Icons.check_rounded
                        : Icons.arrow_forward_rounded,
                  ),
            label: Text(_step == 3 ? 'Concluir revisão' : 'Continuar'),
          ),
        ),
      ],
    );
  }
}

class _ReviewHeader extends StatelessWidget {
  const _ReviewHeader({
    required this.weekStart,
    required this.step,
    required this.completed,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime weekStart;
  final int step;
  final bool completed;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final currentWeek = startOfWeek(DateTime.now());
    final late = weekStart.isBefore(currentWeek) && !completed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left_rounded),
              tooltip: 'Semana anterior',
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    weekRangeLabel(weekStart),
                    style: type.titleMedium?.copyWith(color: t.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    completed
                        ? 'revisão concluída'
                        : late
                        ? 'revisão atrasada'
                        : 'semana em curso',
                    style: type.bodySmall?.copyWith(
                      color: late ? t.amber : t.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: canGoNext ? onNext : null,
              icon: const Icon(Icons.chevron_right_rounded),
              tooltip: 'Próxima semana',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                completed
                    ? 'REVISÃO'
                    : 'PASSO ${step + 1} DE 4 · ${_stepTitles[step]}',
                style: type.labelSmall?.copyWith(
                  color: t.inkSoft,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            Text(
              completed ? '✓' : '${step + 1}/4',
              style: type.labelSmall?.copyWith(
                color: completed ? t.accent : t.inkSoft,
                letterSpacing: 0,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: completed ? 1 : step / 4,
            minHeight: 5,
            backgroundColor: t.surfaceAlt,
            color: t.accent,
          ),
        ),
      ],
    );
  }
}

class _CloseStep extends StatelessWidget {
  const _CloseStep({
    required this.snapshot,
    required this.mood,
    required this.notes,
    required this.onMood,
  });

  final WeekSnapshot? snapshot;
  final int? mood;
  final TextEditingController notes;
  final ValueChanged<int> onMood;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final data = snapshot;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'O que a semana deixou pronto',
          style: type.headlineSmall?.copyWith(color: t.ink),
        ),
        const SizedBox(height: 6),
        Text(
          'Só um retrato. Nada aqui precisa ser consertado agora.',
          style: type.bodyMedium?.copyWith(color: t.inkSoft),
        ),
        const SizedBox(height: 16),
        PlanCard(
          child: _WeekStats(
            done: '${data?.tasksDone ?? 0}',
            open: '${data?.tasksOpen ?? 0}',
            pages: '${data?.pagesRead ?? 0}',
          ),
        ),
        const SizedBox(height: 22),
        PlanLabel('Como foi a semana?'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in moodLabels.entries)
              ChoiceChip(
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(moodIcon(entry.key), size: 16),
                    const SizedBox(width: 5),
                    Text(entry.value),
                  ],
                ),
                selected: mood == entry.key,
                onSelected: (_) => onMood(entry.key),
              ),
          ],
        ),
        const SizedBox(height: 22),
        TextField(
          controller: notes,
          textCapitalization: TextCapitalization.sentences,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Notas da semana (opcional)',
            hintText: 'O que vale lembrar quando a próxima começar?',
          ),
        ),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 44, color: context.tokens.line);
  }
}

/// Os três números da semana. Em fonte grande (200%) três colunas não cabem,
/// então cada número ganha a própria linha.
class _WeekStats extends StatelessWidget {
  const _WeekStats({
    required this.done,
    required this.open,
    required this.pages,
  });

  final String done;
  final String open;
  final String pages;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final stats = [
      (done, 'tarefas\nconcluídas', t.accent),
      (open, 'tarefas\nabertas', t.ink),
      (pages, 'páginas\nlidas', t.amber),
    ];

    final large = MediaQuery.textScalerOf(context).scale(14) > 20;
    if (!large) {
      return Row(
        children: [
          for (var index = 0; index < stats.length; index++) ...[
            if (index > 0) _Divider(),
            Expanded(
              child: _Stat(
                value: stats[index].$1,
                label: stats[index].$2,
                color: stats[index].$3,
              ),
            ),
          ],
        ],
      );
    }

    return Column(
      children: [
        for (var index = 0; index < stats.length; index++) ...[
          if (index > 0) const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 64,
                child: Text(
                  stats[index].$1,
                  style: context.type.headlineMedium?.copyWith(
                    color: stats[index].$3,
                    fontVariations: const [FontVariation('wght', 700)],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  stats[index].$2.replaceAll('\n', ' '),
                  style: context.type.bodySmall?.copyWith(color: t.inkSoft),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color});

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return Column(
      children: [
        Text(
          value,
          style: type.headlineMedium?.copyWith(
            color: color,
            fontVariations: const [FontVariation('wght', 700)],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: type.bodySmall?.copyWith(color: context.tokens.inkSoft),
        ),
      ],
    );
  }
}

class _EmptyStep extends StatelessWidget {
  const _EmptyStep({
    required this.dao,
    required this.now,
    required this.onTriage,
    required this.onProject,
    required this.onTrash,
  });

  final PlanDao dao;
  final DateTime now;
  final Future<void> Function(Task task, String action) onTriage;
  final Future<void> Function(Task task) onProject;
  final Future<void> Function(Task task) onTrash;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return StreamBuilder<List<Task>>(
      stream: dao.watchInbox(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <Task>[];
        final first = items.isEmpty ? null : items.first;
        final onChoice = first == null
            ? null
            : (TriageChoice choice) => switch (choice) {
                TriageChoice.project => onProject(first),
                TriageChoice.task => onTriage(first, 'task'),
                TriageChoice.someday => onTriage(first, 'someday'),
                TriageChoice.trash => onTrash(first),
              };
        final list = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Esvaziar a caixa',
              style: type.headlineSmall?.copyWith(color: t.ink),
            ),
            const SizedBox(height: 6),
            Text(
              items.isEmpty
                  ? 'Nada esperando. A caixa está limpa.'
                  : '${items.length} ${items.length == 1 ? 'item espera' : 'itens esperam'} '
                        'uma decisão. Projeto, tarefa, algum dia ou lixo.',
              style: type.bodyMedium?.copyWith(color: t.inkSoft),
            ),
            const SizedBox(height: 16),
            if (items.isEmpty)
              PlanCard(
                child: Column(
                  children: [
                    const CapiPortrait(size: 88),
                    const SizedBox(height: 10),
                    Text(
                      'Caixa vazia. Pode seguir.',
                      style: type.titleMedium?.copyWith(color: t.ink),
                    ),
                  ],
                ),
              )
            else
              for (final task in items) ...[
                PlanCard(
                  padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: type.titleMedium?.copyWith(color: t.ink),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'capturado ${sinceLabel(task.createdAt, now)}',
                        style: type.bodySmall?.copyWith(color: t.inkSoft),
                      ),
                      const SizedBox(height: 10),
                      TriageActions(
                        onProject: () => onProject(task),
                        onTask: () => onTriage(task, 'task'),
                        onSomeday: () => onTriage(task, 'someday'),
                        onTrash: () => onTrash(task),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
          ],
        );
        return TriageShortcutScope(onChoice: onChoice, child: list);
      },
    );
  }
}

class _ProjectsStep extends StatelessWidget {
  const _ProjectsStep({
    required this.dao,
    required this.now,
    required this.onDefine,
  });

  final PlanDao dao;
  final DateTime now;
  final Future<void> Function(Project project, List<Task> open) onDefine;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return StreamBuilder<List<Project>>(
      stream: dao.watchProjects(),
      builder: (context, projectsSnapshot) {
        final projects = (projectsSnapshot.data ?? const <Project>[])
            .where((project) => project.status == 'active')
            .toList();
        return StreamBuilder<List<Task>>(
          stream: dao.watchEveryTask(),
          builder: (context, tasksSnapshot) {
            final tasks = tasksSnapshot.data ?? const <Task>[];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Revisar projetos',
                  style: type.headlineSmall?.copyWith(color: t.ink),
                ),
                const SizedBox(height: 6),
                Text(
                  projects.isEmpty
                      ? 'Nenhum projeto ativo. Menos coisa para carregar.'
                      : 'Todo projeto vivo precisa de uma próxima ação. '
                            'Parados pedem uma decisão.',
                  style: type.bodyMedium?.copyWith(color: t.inkSoft),
                ),
                const SizedBox(height: 16),
                for (final project in projects) ...[
                  _ProjectReviewCard(
                    project: project,
                    tasks: tasks,
                    now: now,
                    onDefine: onDefine,
                    dao: dao,
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _ProjectReviewCard extends StatelessWidget {
  const _ProjectReviewCard({
    required this.project,
    required this.tasks,
    required this.now,
    required this.onDefine,
    required this.dao,
  });

  final Project project;
  final List<Task> tasks;
  final DateTime now;
  final Future<void> Function(Project project, List<Task> open) onDefine;
  final PlanDao dao;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final open = tasks
        .where(
          (task) => task.projectId == project.id && task.completedAt == null,
        )
        .toList();
    final next = _nextAction(open);
    final stale = _isStale(project, now);

    return PlanCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  project.name,
                  style: type.titleMedium?.copyWith(color: t.ink),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (stale)
                Text(
                  'parado',
                  style: type.labelSmall?.copyWith(
                    color: t.amber,
                    letterSpacing: 0.2,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                next == null
                    ? Icons.error_outline_rounded
                    : Icons.arrow_forward_rounded,
                size: 16,
                color: next == null ? t.amber : t.accent,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  next?.title ?? 'Sem próxima ação',
                  style: type.bodySmall?.copyWith(
                    color: next == null ? t.ink : t.inkSoft,
                    fontVariations: next == null
                        ? const [FontVariation('wght', 650)]
                        : null,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (next == null)
                TextButton(
                  onPressed: () => onDefine(project, open),
                  child: const Text('Definir'),
                ),
            ],
          ),
          if (stale) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                TextButton(
                  onPressed: () => dao.snoozeStaleProject(project.id),
                  child: const Text('Continuar'),
                ),
                TextButton(
                  onPressed: () => dao.setProjectStatus(project.id, 'paused'),
                  child: const Text('Pausar'),
                ),
                TextButton(
                  onPressed: () => dao.setProjectStatus(project.id, 'archived'),
                  child: Text('Arquivar', style: TextStyle(color: t.inkSoft)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Task? _nextAction(List<Task> open) {
    final id = project.nextActionId;
    if (id == null) return null;
    for (final task in open) {
      if (task.id == id) return task;
    }
    return null;
  }

  static bool _isStale(Project project, DateTime now) {
    final last = project.lastActivityAt;
    if (last == null) return false;
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(last.year, last.month, last.day)).inDays;
    return days > project.staleDays;
  }
}

class _ChooseStep extends StatelessWidget {
  const _ChooseStep({
    required this.dao,
    required this.reviewId,
    required this.controller,
    required this.onAdd,
    required this.onRemove,
  });

  final PlanDao dao;
  final String reviewId;
  final TextEditingController controller;
  final Future<void> Function({String? title, String? taskId}) onAdd;
  final Future<void> Function(String id) onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return StreamBuilder<List<ReviewFocusData>>(
      stream: dao.watchReviewFocus(reviewId),
      builder: (context, focusSnapshot) {
        final focus = focusSnapshot.data ?? const <ReviewFocusData>[];
        final selectedTaskIds = focus
            .map((f) => f.taskId)
            .whereType<String>()
            .toSet();

        return StreamBuilder<List<Task>>(
          stream: dao.watchEveryTask(),
          builder: (context, tasksSnapshot) {
            final open =
                (tasksSnapshot.data ?? const <Task>[])
                    .where(
                      (task) =>
                          task.completedAt == null &&
                          task.bucket == 'active' &&
                          !selectedTaskIds.contains(task.id),
                    )
                    .toList()
                  ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Escolher a semana',
                  style: type.headlineSmall?.copyWith(color: t.ink),
                ),
                const SizedBox(height: 6),
                Text(
                  'Até três prioridades. O resto pode esperar sem culpa.',
                  style: type.bodyMedium?.copyWith(color: t.inkSoft),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.done,
                        maxLength: 120,
                        onSubmitted: (_) => onAdd(),
                        decoration: const InputDecoration(
                          hintText: 'Uma prioridade em palavras',
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: focus.length >= 3 ? null : () => onAdd(),
                      icon: const Icon(Icons.add_rounded),
                      tooltip: 'Adicionar prioridade',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${focus.length} de 3 escolhidas',
                  style: type.labelSmall?.copyWith(
                    color: focus.length >= 3 ? t.accent : t.inkSoft,
                    letterSpacing: 0.2,
                  ),
                ),
                if (focus.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  for (final item in focus) ...[
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                      decoration: BoxDecoration(
                        color: t.accentSoft,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: t.accent.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: t.accent,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${item.rank}',
                              style: type.labelSmall?.copyWith(
                                color: t.onAccent,
                                fontVariations: const [
                                  FontVariation('wght', 700),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.title,
                              style: type.bodyMedium?.copyWith(color: t.ink),
                            ),
                          ),
                          IconButton(
                            onPressed: () => onRemove(item.id),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            tooltip: 'Remover',
                            color: t.inkSoft,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                ],
                const SizedBox(height: 18),
                PlanLabel('Ou puxe uma tarefa aberta'),
                const SizedBox(height: 8),
                if (open.isEmpty)
                  Text(
                    'Nenhuma tarefa aberta para puxar.',
                    style: type.bodySmall?.copyWith(color: t.inkSoft),
                  )
                else
                  for (final task in open)
                    Material(
                      color: t.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: t.line),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: focus.length >= 3
                            ? null
                            : () => onAdd(title: task.title, taskId: task.id),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  task.title,
                                  style: type.bodyMedium?.copyWith(
                                    color: focus.length >= 3
                                        ? t.inkSoft
                                        : t.ink,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Icon(
                                Icons.add_circle_outline_rounded,
                                size: 20,
                                color: focus.length >= 3
                                    ? t.inkSoft.withValues(alpha: 0.4)
                                    : t.accent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
              ],
            );
          },
        );
      },
    );
  }
}

class _DoneStep extends StatelessWidget {
  const _DoneStep({required this.review, required this.dao, required this.now});

  final WeeklyReview review;
  final PlanDao dao;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final mood = review.mood;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const CapiPortrait(size: 76),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Semana fechada.',
                    style: type.headlineSmall?.copyWith(color: t.ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    mood == null
                        ? 'Com o retrato salvo, ele não muda depois.'
                        : 'Humor: ${moodLabels[mood]}.',
                    style: type.bodySmall?.copyWith(color: t.inkSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        PlanCard(
          child: _WeekStats(
            done: '${review.tasksDoneSnapshot}',
            open: '${review.tasksOpenSnapshot}',
            pages: '${review.pagesReadSnapshot}',
          ),
        ),
        if (review.focusMinutesSnapshot > 0) ...[
          const SizedBox(height: 10),
          Text(
            '${review.focusMinutesSnapshot} min de foco nesta semana.',
            style: type.bodySmall?.copyWith(color: t.inkSoft),
          ),
        ],
        if ((review.notes ?? '').isNotEmpty) ...[
          const SizedBox(height: 14),
          PlanCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PlanLabel('Notas da semana'),
                const SizedBox(height: 6),
                Text(
                  review.notes!,
                  style: type.bodyMedium?.copyWith(color: t.ink),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        PlanLabel('Prioridades da semana'),
        const SizedBox(height: 8),
        StreamBuilder<List<ReviewFocusData>>(
          stream: dao.watchReviewFocus(review.id),
          builder: (context, snapshot) {
            final focus = snapshot.data ?? const <ReviewFocusData>[];
            if (focus.isEmpty) {
              return Text(
                'Nenhuma prioridade fixada. Sem problema.',
                style: type.bodySmall?.copyWith(color: t.inkSoft),
              );
            }
            return Column(
              children: [
                for (final item in focus)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: t.accentSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${item.rank}',
                            style: type.labelSmall?.copyWith(
                              color: t.accent,
                              fontVariations: const [
                                FontVariation('wght', 700),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.title,
                            style: type.bodyMedium?.copyWith(color: t.ink),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          'Guardada para ${weekRangeLabel(review.weekStart)} · '
          '${dayMonth(review.completedAt ?? now)}',
          style: type.bodySmall?.copyWith(color: t.inkSoft),
        ),
      ],
    );
  }
}
