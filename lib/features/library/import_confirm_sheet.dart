import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import 'import_service.dart';
import 'library_format.dart';

class ImportDecision {
  const ImportDecision({
    required this.title,
    required this.author,
    required this.kind,
    required this.shelf,
  });

  final String title;
  final String? author;
  final String kind;
  final String shelf;
}

Future<ImportDecision?> showImportConfirmSheet(
  BuildContext context,
  ImportDraft draft,
) {
  return showModalBottomSheet<ImportDecision>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _ImportConfirmSheet(draft: draft),
  );
}

class _ImportConfirmSheet extends StatefulWidget {
  const _ImportConfirmSheet({required this.draft});

  final ImportDraft draft;

  @override
  State<_ImportConfirmSheet> createState() => _ImportConfirmSheetState();
}

class _ImportConfirmSheetState extends State<_ImportConfirmSheet> {
  late final TextEditingController _title =
      TextEditingController(text: widget.draft.title);
  late final TextEditingController _author =
      TextEditingController(text: widget.draft.author ?? '');
  String _kind = 'comic';
  String _shelf = 'reading';

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final draft = widget.draft;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).padding.bottom +
            20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: t.line,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              draft.isReattach ? 'Reconectar arquivo' : 'Adicionar à biblioteca',
              style: type.headlineSmall?.copyWith(color: t.ink),
            ),
            const SizedBox(height: 4),
            Text(
              draft.isReattach
                  ? 'Este PDF já tem histórico neste livro. O arquivo volta '
                      'sem apagar o mapa de páginas nem as datas.'
                  : 'Confira os dados antes de salvar. Nada entra sem sua '
                      'confirmação.',
              style: type.bodyMedium?.copyWith(color: t.inkSoft),
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CoverPreview(bytes: draft.coverBytes),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _MetaLine(
                        icon: Icons.description_outlined,
                        label: '${draft.pageCount} páginas · '
                            '${formatBytes(draft.bytes)}',
                      ),
                      const SizedBox(height: 6),
                      _MetaLine(
                        icon: Icons.bookmark_border_rounded,
                        label: draft.chapters.isEmpty
                            ? 'Sem sumário no PDF'
                            : '${plural(draft.chapters.length, 'capítulo', 'capítulos')} no sumário',
                      ),
                      const SizedBox(height: 6),
                      _MetaLine(
                        icon: Icons.folder_open_rounded,
                        label: draft.fileName,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _author,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Autor (opcional)',
              ),
            ),
            const SizedBox(height: 18),
            Text('TIPO', style: type.labelSmall?.copyWith(letterSpacing: 1.2)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in const {
                  'comic': 'HQ',
                  'book': 'Livro',
                  'manga': 'Mangá',
                }.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _kind == entry.key,
                    onSelected: (_) => setState(() => _kind = entry.key),
                  ),
              ],
            ),
            if (!draft.isReattach) ...[
              const SizedBox(height: 18),
              Text('ESTANTE',
                  style: type.labelSmall?.copyWith(letterSpacing: 1.2)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const {
                    'reading': 'Lendo agora',
                    'want': 'Quero ler',
                  }.entries)
                    ChoiceChip(
                      label: Text(entry.value),
                      selected: _shelf == entry.key,
                      onSelected: (_) => setState(() => _shelf = entry.key),
                    ),
                ],
              ),
            ],
            if (draft.spaceWarning != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.amber.withValues(alpha: 0.35)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.sd_storage_outlined, color: t.amber, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        draft.spaceWarning!,
                        style: type.bodySmall?.copyWith(color: t.ink),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _confirm,
              icon: Icon(
                draft.isReattach
                    ? Icons.link_rounded
                    : Icons.library_add_rounded,
                size: 20,
              ),
              label: Text(
                draft.isReattach
                    ? 'Reconectar arquivo'
                    : 'Adicionar à biblioteca',
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Agora não'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirm() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dê um título ao livro.')),
      );
      return;
    }
    Navigator.of(context).pop(
      ImportDecision(
        title: title,
        author: _author.text.trim().isEmpty ? null : _author.text.trim(),
        kind: _kind,
        shelf: _shelf,
      ),
    );
  }
}

class _CoverPreview extends StatelessWidget {
  const _CoverPreview({required this.bytes});

  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: 84,
      height: 116,
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: bytes == null
          ? Icon(Icons.auto_stories_rounded, color: t.inkSoft)
          : Image.memory(bytes!, fit: BoxFit.cover),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: t.inkSoft),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.type.bodySmall?.copyWith(color: t.inkSoft),
          ),
        ),
      ],
    );
  }
}
