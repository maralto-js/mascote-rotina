import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// As quatro decisões de triagem, na ordem em que aparecem na tela.
enum TriageChoice { project, task, someday, trash }

/// Tecla `1`–`4` (ou do teclado numérico) que corresponde a cada decisão.
///
/// Null quando a tecla não é um atalho de triagem.
TriageChoice? triageChoiceFor(LogicalKeyboardKey key) {
  if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
    return TriageChoice.project;
  }
  if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
    return TriageChoice.task;
  }
  if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
    return TriageChoice.someday;
  }
  if (key == LogicalKeyboardKey.digit4 || key == LogicalKeyboardKey.numpad4) {
    return TriageChoice.trash;
  }
  return null;
}

/// Liga as teclas `1`–`4` às decisões de triagem do item do topo.
///
/// É conveniência para quem usa teclado físico (tablet, desktop ou celular com
/// teclado): o toque continua sendo o caminho principal. Sem decisões, o filho
/// não ganha foco nenhum.
class TriageShortcutScope extends StatelessWidget {
  const TriageShortcutScope({
    super.key,
    required this.onChoice,
    required this.child,
  });

  final ValueChanged<TriageChoice>? onChoice;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onChoice = this.onChoice;
    if (onChoice == null) return child;

    final bindings = <ShortcutActivator, VoidCallback>{};
    for (final choice in TriageChoice.values) {
      for (final key in _keysFor(choice)) {
        bindings[SingleActivator(key)] = () => onChoice(choice);
      }
    }

    return CallbackShortcuts(
      bindings: bindings,
      child: Focus(autofocus: true, child: child),
    );
  }

  Iterable<LogicalKeyboardKey> _keysFor(TriageChoice choice) => switch (choice) {
    TriageChoice.project => const [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.numpad1,
    ],
    TriageChoice.task => const [
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.numpad2,
    ],
    TriageChoice.someday => const [
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.numpad3,
    ],
    TriageChoice.trash => const [
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.numpad4,
    ],
  };
}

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
