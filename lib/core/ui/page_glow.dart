import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum PageGlowTone { accent, amber }

/// Brilho radial de papel usado atrás das abas.
///
/// É o mesmo desenho nas quatro telas: muda só o tom e o canto, para cada
/// área ter uma temperatura própria sem parecer outro app.
class PageGlow extends StatelessWidget {
  const PageGlow({super.key, this.tone = PageGlowTone.accent});

  final PageGlowTone tone;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final amber = tone == PageGlowTone.amber;
    final color = amber ? t.amber : t.accent;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.bg,
        gradient: RadialGradient(
          center: amber
              ? const Alignment(-0.9, -0.9)
              : const Alignment(0.85, -0.95),
          radius: amber ? 1.3 : 1.25,
          colors: [
            color.withValues(alpha: amber ? (dark ? 0.12 : 0.07) : (dark ? 0.17 : 0.10)),
            t.bg.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}
