import 'package:material_ui/material_ui.dart';

import '../../core/db/plan_dao.dart';
import '../../core/theme/app_theme.dart';
import 'project_editor_sheet.dart';

/// Escolhe um projeto ativo/pausado. Devolve `null` se o usuário desistir.
Future<String?> pickProject(
  BuildContext context, {
  required PlanDao dao,
}) async {
  final projects = await dao.watchProjects().first;
  final available = projects.where(
    (p) => p.status == 'active' || p.status == 'paused',
  );
  if (!context.mounted) return null;

  final choice = await showModalBottomSheet<String>(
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
                'Mandar para um projeto',
                style: sheetContext.type.titleLarge?.copyWith(color: t.ink),
              ),
            ),
            if (available.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text(
                  'Nenhum projeto ativo ainda.',
                  style: sheetContext.type.bodySmall?.copyWith(
                    color: t.inkSoft,
                  ),
                ),
              ),
            for (final project in available)
              ListTile(
                leading: Icon(Icons.folder_outlined, color: t.accent),
                title: Text(project.name),
                onTap: () => Navigator.of(sheetContext).pop(project.id),
              ),
            const Divider(),
            ListTile(
              leading: Icon(Icons.add_rounded, color: t.accent),
              title: const Text('Novo projeto'),
              onTap: () => Navigator.of(sheetContext).pop('__new__'),
            ),
          ],
        ),
      );
    },
  );

  if (choice == null) return null;
  if (!context.mounted) return null;
  if (choice == '__new__') {
    final project = await showProjectEditor(context, dao: dao);
    return project?.id;
  }
  return choice;
}
