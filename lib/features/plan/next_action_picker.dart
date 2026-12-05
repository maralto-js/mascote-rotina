import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/theme/app_theme.dart';

/// Devolve o id da tarefa escolhida, `''` para limpar, `__new__` para criar
/// uma tarefa nova, ou `null` se o usuário fechar a folha.
Future<String?> showNextActionPicker(
  BuildContext context, {
  required Project project,
  required List<Task> open,
  bool allowClear = true,
}) {
  return showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      final t = sheetContext.tokens;
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
              child: Text(
                'Próxima ação',
                style: sheetContext.type.titleLarge?.copyWith(color: t.ink),
              ),
            ),
            if (allowClear && project.nextActionId != null)
              ListTile(
                leading: Icon(Icons.clear_rounded, color: t.inkSoft),
                title: const Text('Deixar sem próxima ação'),
                onTap: () => Navigator.of(sheetContext).pop(''),
              ),
            if (open.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text(
                  'Nenhuma tarefa aberta neste projeto.',
                  style: sheetContext.type.bodySmall?.copyWith(
                    color: t.inkSoft,
                  ),
                ),
              ),
            for (final task in open)
              ListTile(
                leading: Icon(
                  task.id == project.nextActionId
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: task.id == project.nextActionId ? t.accent : t.inkSoft,
                ),
                title: Text(task.title),
                onTap: () => Navigator.of(sheetContext).pop(task.id),
              ),
            const Divider(),
            ListTile(
              leading: Icon(Icons.add_rounded, color: t.accent),
              title: const Text('Criar tarefa nova'),
              onTap: () => Navigator.of(sheetContext).pop('__new__'),
            ),
          ],
        ),
      );
    },
  );
}
