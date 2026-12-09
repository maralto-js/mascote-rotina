import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Balão de fala do Capi: uma linha curta, alinhado sob o mascote.
///
/// O canto superior direito é quase reto para encostar no medalhão; o resto
/// arredondado como o papel dos cartões. Quem decide a fala e o tempo é o
/// [CapiController] — aqui só entra o texto, sem áudio.
class CapiSpeechBubble extends StatelessWidget {
  const CapiSpeechBubble({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Semantics(
      liveRegion: true,
      label: 'Capi diz: $text',
      child: ExcludeSemantics(
        child: Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 330),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(4),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
                border: Border.all(color: t.accent.withValues(alpha: 0.22)),
                boxShadow: [
                  BoxShadow(
                    color: t.ink.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Text(
                text,
                style: type.bodyMedium?.copyWith(
                  color: t.ink,
                  height: 1.3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
