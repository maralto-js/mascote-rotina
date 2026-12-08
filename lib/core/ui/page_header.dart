import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Cabeçalho editorial das abas: etiqueta, título em serifa e uma linha de
/// apoio. As ações ficam alinhadas à direita, no mesmo lugar em todo o app.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String eyebrow;
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: type.labelSmall?.copyWith(
                  color: t.inkSoft,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(title, style: type.displaySmall?.copyWith(color: t.ink)),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: type.bodyMedium?.copyWith(color: t.inkSoft),
                ),
              ],
            ],
          ),
        ),
        if (actions.isNotEmpty) ...[
          const SizedBox(width: 8),
          Row(mainAxisSize: MainAxisSize.min, children: actions),
        ],
      ],
    );
  }
}
