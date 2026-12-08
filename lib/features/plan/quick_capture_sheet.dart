import 'package:material_ui/material_ui.dart';

import '../../core/db/task_dao.dart';
import '../../core/theme/app_theme.dart';
import '../mascot/capi_mood.dart';

/// Captura de uma linha: só o título, direto para a caixa de entrada.
Future<void> showQuickCapture(
  BuildContext context, {
  required TaskDao dao,
}) async {
  final title = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const QuickCaptureSheet(),
  );
  final trimmed = title?.trim() ?? '';
  if (trimmed.isEmpty) return;
  await dao.createTask(title: trimmed, bucket: 'inbox');
  CapiController.instance.think();
  if (!context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(const SnackBar(content: Text('Anotado na caixa de entrada.')));
}

class QuickCaptureSheet extends StatefulWidget {
  const QuickCaptureSheet({super.key});

  @override
  State<QuickCaptureSheet> createState() => _QuickCaptureSheetState();
}

class _QuickCaptureSheetState extends State<QuickCaptureSheet> {
  final TextEditingController _title = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _title.text.trim();
    if (value.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        (bottomInset > 0 ? bottomInset : safeBottom) + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.bolt_rounded, color: t.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Anotar',
                  style: context.type.headlineSmall?.copyWith(color: t.ink),
                ),
              ),
              Text(
                'vai para a caixa',
                style: context.type.bodySmall?.copyWith(color: t.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _title,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            maxLength: 200,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              hintText: 'O que passou pela cabeça?',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.inbox_rounded, size: 18),
            label: const Text('Guardar na caixa'),
          ),
        ],
      ),
    );
  }
}
