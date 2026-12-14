import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/task_dao.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../mascot/capi_mood.dart';
import 'task_format.dart';

Future<Task?> showTaskEditor(
  BuildContext context, {
  required TaskDao dao,
  Task? task,
  String? projectId,
  DateTime? initialDueAt,
}) {
  return showModalBottomSheet<Task>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      // Sobe a folha inteira quando o teclado aparece, em vez de deixar o
      // teclado cobrir as opções e o botão de salvar.
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: TaskEditorSheet(
        dao: dao,
        task: task,
        projectId: projectId,
        initialDueAt: initialDueAt,
      ),
    ),
  );
}

class TaskEditorSheet extends StatefulWidget {
  const TaskEditorSheet({
    super.key,
    required this.dao,
    this.task,
    this.projectId,
    this.initialDueAt,
  });

  final TaskDao dao;
  final Task? task;

  /// Projeto onde a tarefa nova nasce. Ignorado ao editar.
  final String? projectId;

  /// Data de partida de uma tarefa nova (ex.: planejar amanhã). Ignorada ao
  /// editar.
  final DateTime? initialDueAt;

  @override
  State<TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<TaskEditorSheet> {
  late final TextEditingController _title;
  late final TextEditingController _notes;
  DateTime? _dueAt;
  late String _repeatKind;
  late Set<int> _weekdays;
  bool _saving = false;
  String? _titleError;

  bool get _isNew => widget.task == null;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _title = TextEditingController(text: task?.title ?? '');
    _notes = TextEditingController(text: task?.notes ?? '');
    _dueAt = task?.dueAt ?? (task == null ? widget.initialDueAt : null);
    _repeatKind = task?.repeatKind ?? 'none';
    _weekdays = (task?.repeatDays ?? '')
        .split(',')
        .where((s) => s.isNotEmpty)
        .map(int.tryParse)
        .whereType<int>()
        .where((d) => d >= 1 && d <= 7)
        .toSet();
    if (_weekdays.isEmpty) {
      _weekdays = {(_dueAt ?? DateTime.now()).weekday};
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _setDay(DateTime day) {
    final current = _dueAt;
    final base = DateTime(day.year, day.month, day.day);
    setState(() {
      _dueAt = current == null
          ? DateTime(base.year, base.month, base.day, 9)
          : DateTime(
              base.year,
              base.month,
              base.day,
              current.hour,
              current.minute,
            );
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueAt ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 10, 12, 31),
      helpText: 'Escolher data',
    );
    if (picked != null) _setDay(picked);
  }

  Future<void> _pickTime() async {
    final current = _dueAt ?? DateTime.now();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      helpText: 'Escolher horário',
    );
    if (picked == null) return;
    final day = _dueAt ?? DateTime.now();
    setState(() {
      _dueAt = DateTime(
        day.year,
        day.month,
        day.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'Dê um nome à tarefa');
      return;
    }

    setState(() {
      _saving = true;
      _titleError = null;
    });

    final days = _repeatKind == 'weekly'
        ? (_weekdays.toList()..sort()).join(',')
        : null;

    try {
      if (_isNew) {
        final created = await widget.dao.createTask(
          title: title,
          notes: _notes.text,
          dueAt: _dueAt,
          repeatKind: _repeatKind,
          repeatDays: days,
          projectId: widget.projectId,
        );
        unawaited(NotificationService.instance.scheduleTaskReminder(created));
        CapiController.instance.think();
        if (!mounted) return;
        Navigator.of(context).pop(created);
      } else {
        final updated = await widget.dao.updateTask(
          widget.task!.id,
          title: title,
          notes: _notes.text,
          dueAt: _dueAt,
          repeatKind: _repeatKind,
          repeatDays: days,
        );
        // Data nova (ou removida) significa lembrete novo (ou cancelado).
        unawaited(
          updated == null
              ? NotificationService.instance.cancelTaskReminder(widget.task!.id)
              : NotificationService.instance.scheduleTaskReminder(updated),
        );
        if (!mounted) return;
        Navigator.of(context).pop(updated ?? widget.task);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível salvar a tarefa.')),
      );
    }
  }

  /// Exclusão com confirmação e desfazer. Devolve a tarefa com o mesmo
  /// conteúdo (o id novo é aceitável: nada externo guarda o id antigo).
  Future<void> _delete() async {
    final task = widget.task;
    if (task == null) return;
    final t = context.tokens;
    final dao = widget.dao;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir tarefa?'),
        content: Text(
          '“${task.title}” será removida da lista.',
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(color: t.inkSoft),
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
    await dao.deleteTask(task.id);
    await NotificationService.instance.cancelTaskReminder(task.id);
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text('“${task.title}” excluída.'),
        action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () async {
            final restored = await dao.createTask(
              title: task.title,
              notes: task.notes,
              dueAt: task.dueAt,
              repeatKind: task.repeatKind,
              repeatDays: task.repeatDays,
              bucket: task.bucket,
              projectId: task.projectId,
            );
            if (task.completedAt != null) {
              await dao.setCompleted(restored.id, true);
            }
            await NotificationService.instance.scheduleTaskReminder(restored);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final now = DateTime.now();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // O teclado é descontado pela folha (AnimatedPadding em showTaskEditor),
    // então o rodapé só paga a borda segura.
    final footerBottom = 12 + safeBottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final maxHeight = (screenHeight * 0.92 - bottomInset).clamp(
      260.0,
      screenHeight,
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: t.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _isNew ? 'Nova tarefa' : 'Editar tarefa',
                        style: type.headlineSmall?.copyWith(color: t.ink),
                      ),
                    ),
                    if (!_isNew)
                      IconButton(
                        onPressed: _delete,
                        icon: const Icon(Icons.delete_outline_rounded),
                        tooltip: 'Excluir tarefa',
                        color: t.danger,
                      ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Fechar',
                      color: t.inkSoft,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _title,
                    autofocus: _isNew,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    maxLength: 200,
                    decoration: InputDecoration(
                      labelText: 'O que precisa ser feito?',
                      hintText: 'Ex.: Ler 20 páginas do livro atual',
                      errorText: _titleError,
                      counterText: '',
                    ),
                    onChanged: (_) {
                      if (_titleError != null) {
                        setState(() => _titleError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notes,
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 1,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Notas (opcional)',
                      hintText: 'Detalhes, links, o que lembrar',
                    ),
                  ),
                  const SizedBox(height: 24),
                  const _SectionLabel('Quando'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Sem data'),
                        selected: _dueAt == null,
                        onSelected: (_) => setState(() => _dueAt = null),
                      ),
                      ChoiceChip(
                        label: const Text('Hoje'),
                        selected:
                            _dueAt != null &&
                            dateOnly(_dueAt!) == dateOnly(now),
                        onSelected: (_) => _setDay(now),
                      ),
                      ChoiceChip(
                        label: const Text('Amanhã'),
                        selected:
                            _dueAt != null &&
                            dateOnly(_dueAt!) ==
                                dateOnly(now.add(const Duration(days: 1))),
                        onSelected: (_) =>
                            _setDay(now.add(const Duration(days: 1))),
                      ),
                    ],
                  ),
                  if (_dueAt != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickDate,
                            icon: const Icon(
                              Icons.calendar_today_rounded,
                              size: 18,
                            ),
                            label: Text(
                              dayLabel(_dueAt!, now),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickTime,
                            icon: const Icon(Icons.schedule_rounded, size: 18),
                            label: Text(timeLabel(_dueAt!)),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  const _SectionLabel('Repetir'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in _repeatOptions)
                        ChoiceChip(
                          label: Text(option.label),
                          selected: _repeatKind == option.kind,
                          onSelected: (_) =>
                              setState(() => _repeatKind = option.kind),
                        ),
                    ],
                  ),
                  if (_repeatKind == 'weekly') ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var day = 1; day <= 7; day++)
                          FilterChip(
                            label: Text(weekdayShort(day)),
                            selected: _weekdays.contains(day),
                            onSelected: (selected) {
                              setState(() {
                                if (selected) {
                                  _weekdays.add(day);
                                } else if (_weekdays.length > 1) {
                                  _weekdays.remove(day);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(20, 12, 20, footerBottom),
            decoration: BoxDecoration(
              color: t.surface,
              border: Border(top: BorderSide(color: t.line)),
            ),
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: t.onAccent,
                      ),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(_isNew ? 'Adicionar tarefa' : 'Salvar alterações'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: context.type.labelSmall?.copyWith(
        color: context.tokens.inkSoft,
        letterSpacing: 1.1,
      ),
    );
  }
}

class _RepeatOption {
  const _RepeatOption(this.kind, this.label);
  final String kind;
  final String label;
}

const _repeatOptions = [
  _RepeatOption('none', 'Nunca'),
  _RepeatOption('daily', 'Diária'),
  _RepeatOption('weekly', 'Semanal'),
  _RepeatOption('monthly', 'Mensal'),
];
