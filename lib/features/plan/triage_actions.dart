import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// As quatro decisões de triagem de um item da caixa de entrada.
class TriageActions extends StatelessWidget {
  const TriageActions({
    super.key,
    required this.onProject,
    required this.onTask,
    required this.onSomeday,
    required this.onTrash,
  });

  final VoidCallback onProject;
  final VoidCallback onTask;
  final VoidCallback onSomeday;
  final VoidCallback onTrash;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        TriageAction(
          icon: Icons.folder_outlined,
          label: 'Projeto',
          color: t.accent,
          onTap: onProject,
        ),
        TriageAction(
          icon: Icons.checklist_rounded,
          label: 'Tarefa',
          color: t.ink,
          onTap: onTask,
        ),
        TriageAction(
          icon: Icons.nights_stay_outlined,
          label: 'Algum dia',
          color: t.inkSoft,
          onTap: onSomeday,
        ),
        TriageAction(
          icon: Icons.delete_outline_rounded,
          label: 'Lixo',
          color: t.danger,
          onTap: onTrash,
        ),
      ],
    );
  }
}

class TriageAction extends StatelessWidget {
  const TriageAction({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.surfaceAlt,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: context.type.labelMedium?.copyWith(
                  color: color,
                  fontVariations: const [FontVariation('wght', 600)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
