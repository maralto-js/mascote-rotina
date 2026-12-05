import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/plan_dao.dart';
import '../../core/theme/app_theme.dart';

Future<Project?> showProjectEditor(
  BuildContext context, {
  required PlanDao dao,
  Project? project,
}) {
  return showModalBottomSheet<Project>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ProjectEditorSheet(dao: dao, project: project),
  );
}

class ProjectEditorSheet extends StatefulWidget {
  const ProjectEditorSheet({super.key, required this.dao, this.project});

  final PlanDao dao;
  final Project? project;

  @override
  State<ProjectEditorSheet> createState() => _ProjectEditorSheetState();
}

class _ProjectEditorSheetState extends State<ProjectEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _outcome;
  late int _staleDays;
  bool _saving = false;
  String? _nameError;

  bool get _isNew => widget.project == null;

  @override
  void initState() {
    super.initState();
    final project = widget.project;
    _name = TextEditingController(text: project?.name ?? '');
    _outcome = TextEditingController(text: project?.outcome ?? '');
    _staleDays = project?.staleDays ?? 14;
  }

  @override
  void dispose() {
    _name.dispose();
    _outcome.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Dê um nome ao projeto');
      return;
    }

    setState(() {
      _saving = true;
      _nameError = null;
    });

    try {
      if (_isNew) {
        final created = await widget.dao.createProject(
          name: name,
          outcome: _outcome.text,
          staleDays: _staleDays,
        );
        if (!mounted) return;
        Navigator.of(context).pop(created);
      } else {
        await widget.dao.updateProject(
          widget.project!.id,
          name: name,
          outcome: _outcome.text,
          staleDays: _staleDays,
        );
        if (!mounted) return;
        Navigator.of(context).pop(widget.project);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível salvar o projeto.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final footerBottom = 16 + (bottomInset > 0 ? bottomInset : safeBottom);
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
                        _isNew ? 'Novo projeto' : 'Editar projeto',
                        style: type.headlineSmall?.copyWith(color: t.ink),
                      ),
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
                    controller: _name,
                    autofocus: _isNew,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: 'Nome do projeto',
                      hintText: 'Ex.: Organizar a mudança',
                      errorText: _nameError,
                      counterText: '',
                    ),
                    onChanged: (_) {
                      if (_nameError != null) {
                        setState(() => _nameError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _outcome,
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 1,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Resultado (opcional)',
                      hintText: 'O que é estar pronto?',
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'AVISAR SE FICAR PARADO',
                    style: type.labelSmall?.copyWith(
                      color: t.inkSoft,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final days in const [7, 14, 30])
                        ChoiceChip(
                          label: Text(days == 7 ? '7 dias' : '$days dias'),
                          selected: _staleDays == days,
                          onSelected: (_) => setState(() => _staleDays = days),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'O Capi mostra um lembrete na home quando o projeto passa '
                    'desse tempo sem atividade.',
                    style: type.bodySmall?.copyWith(color: t.inkSoft),
                  ),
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
              label: Text(_isNew ? 'Criar projeto' : 'Salvar alterações'),
            ),
          ),
        ],
      ),
    );
  }
}
