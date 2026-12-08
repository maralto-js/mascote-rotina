import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Paleta quente de papel: creme, tinta, verde-lenço e âmbar.
/// Tudo que a UI pinta sai daqui — nenhuma cor literal nas telas.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.ink,
    required this.inkSoft,
    required this.line,
    required this.accent,
    required this.accentSoft,
    required this.amber,
    required this.danger,
    required this.done,
    required this.onAccent,
    required this.readerBg,
    required this.readerFg,
  });

  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color ink;
  final Color inkSoft;
  final Color line;
  final Color accent;
  final Color accentSoft;
  final Color amber;
  final Color danger;
  final Color done;
  final Color onAccent;
  final Color readerBg;
  final Color readerFg;

  static const light = AppColors(
    bg: Color(0xFFFBF6EE),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF3EADB),
    ink: Color(0xFF2A1F1A),
    inkSoft: Color(0xFF6B5A4E),
    line: Color(0xFFE7DCCB),
    accent: Color(0xFF2F6F6A),
    accentSoft: Color(0xFFDDEBE7),
    amber: Color(0xFF8A5720),
    danger: Color(0xFFA6462F),
    done: Color(0xFF6F5E4F),
    onAccent: Color(0xFFFFFFFF),
    readerBg: Color(0xFF1C1512),
    readerFg: Color(0xFFF4EBE1),
  );

  static const dark = AppColors(
    bg: Color(0xFF17120F),
    surface: Color(0xFF211A15),
    surfaceAlt: Color(0xFF2A211B),
    ink: Color(0xFFF4EBE1),
    inkSoft: Color(0xFFB9A899),
    line: Color(0xFF3A2F27),
    accent: Color(0xFF7CC0B7),
    accentSoft: Color(0xFF233D39),
    amber: Color(0xFFD9A05B),
    danger: Color(0xFFF2A48D),
    done: Color(0xFFB3A294),
    onAccent: Color(0xFF08211E),
    readerBg: Color(0xFF0C0907),
    readerFg: Color(0xFFF4EBE1),
  );

  @override
  AppColors copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceAlt,
    Color? ink,
    Color? inkSoft,
    Color? line,
    Color? accent,
    Color? accentSoft,
    Color? amber,
    Color? danger,
    Color? done,
    Color? onAccent,
    Color? readerBg,
    Color? readerFg,
  }) {
    return AppColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      ink: ink ?? this.ink,
      inkSoft: inkSoft ?? this.inkSoft,
      line: line ?? this.line,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      amber: amber ?? this.amber,
      danger: danger ?? this.danger,
      done: done ?? this.done,
      onAccent: onAccent ?? this.onAccent,
      readerBg: readerBg ?? this.readerBg,
      readerFg: readerFg ?? this.readerFg,
    );
  }

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      bg: mix(bg, other.bg),
      surface: mix(surface, other.surface),
      surfaceAlt: mix(surfaceAlt, other.surfaceAlt),
      ink: mix(ink, other.ink),
      inkSoft: mix(inkSoft, other.inkSoft),
      line: mix(line, other.line),
      accent: mix(accent, other.accent),
      accentSoft: mix(accentSoft, other.accentSoft),
      amber: mix(amber, other.amber),
      danger: mix(danger, other.danger),
      done: mix(done, other.done),
      onAccent: mix(onAccent, other.onAccent),
      readerBg: mix(readerBg, other.readerBg),
      readerFg: mix(readerFg, other.readerFg),
    );
  }
}

extension AppTokens on BuildContext {
  AppColors get tokens => Theme.of(this).extension<AppColors>()!;
  TextTheme get type => Theme.of(this).textTheme;
}

/// Números tabulares: contadores como `14 / 20` não "pulam" ao atualizar.
TextStyle? tabular(TextStyle? style) =>
    style?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

abstract final class AppTheme {
  static const _sansFamily = 'PublicSans';
  static const _serifFamily = 'Fraunces';

  static ThemeData light() => _build(AppColors.light, Brightness.light);
  static ThemeData dark() => _build(AppColors.dark, Brightness.dark);

  static ThemeData _build(AppColors t, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: t.accent,
      brightness: brightness,
    ).copyWith(
      primary: t.accent,
      onPrimary: t.onAccent,
      secondary: t.amber,
      onSecondary: t.onAccent,
      surface: t.surface,
      onSurface: t.ink,
      error: t.danger,
      onError: t.onAccent,
      outline: t.line,
      outlineVariant: t.line,
      surfaceContainer: t.surface,
      surfaceContainerHigh: t.surfaceAlt,
      surfaceContainerHighest: t.surfaceAlt,
    );

    final text = _textTheme(t);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: t.bg,
      canvasColor: t.bg,
      fontFamily: _sansFamily,
      textTheme: text,
      extensions: [t],
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: t.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: brightness == Brightness.dark
            ? SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
              )
            : SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
              ),
      ),
      cardTheme: CardThemeData(
        color: t.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: t.line),
        ),
      ),
      dividerTheme: DividerThemeData(color: t.line, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: t.surfaceAlt,
        hintStyle: text.bodyMedium?.copyWith(color: t.inkSoft),
        labelStyle: text.bodyMedium?.copyWith(color: t.inkSoft),
        floatingLabelStyle: text.labelLarge?.copyWith(color: t.accent),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: t.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: t.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: t.accent, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: t.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: t.danger, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.accent,
          foregroundColor: t.onAccent,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          textStyle: text.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.accent,
          textStyle: text.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.ink,
          minimumSize: const Size(0, 48),
          side: BorderSide(color: t.line),
          textStyle: text.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: t.surface,
        selectedColor: t.accentSoft,
        disabledColor: t.surfaceAlt,
        labelStyle: text.labelLarge,
        secondaryLabelStyle: text.labelLarge?.copyWith(color: t.accent),
        side: BorderSide(color: t.line),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        showCheckmark: false,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.accent,
        foregroundColor: t.onAccent,
        elevation: 1,
        focusElevation: 2,
        hoverElevation: 2,
        highlightElevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: t.accentSoft,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(
          text.labelSmall?.copyWith(color: t.inkSoft, letterSpacing: 0.2),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 23,
            color: selected ? t.accent : t.inkSoft,
          );
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: t.surface,
        modalBarrierColor: t.ink.withValues(alpha: 0.34),
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: t.ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: t.bg),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: t.inkSoft,
        textColor: t.ink,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: t.accent),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: t.accent,
        headerForegroundColor: t.onAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: t.surface,
        dialBackgroundColor: t.surfaceAlt,
        hourMinuteColor: t.surfaceAlt,
        hourMinuteTextColor: t.ink,
        dialHandColor: t.accent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
    );
  }

  static TextTheme _textTheme(AppColors t) {
    return TextTheme(
      // Fraunces: serifa quente, com o eixo WONK ligado nos títulos.
      displaySmall: _serif(34, 600, height: 1.08, tracking: -0.6, color: t.ink),
      headlineMedium:
          _serif(26, 600, height: 1.15, tracking: -0.4, color: t.ink),
      headlineSmall:
          _serif(22, 600, height: 1.2, tracking: -0.2, color: t.ink),
      titleLarge: _serif(19, 600, height: 1.25, color: t.ink),
      // Public Sans: grotesca neutra, boa em tamanho pequeno.
      titleMedium: _sans(16, 600, color: t.ink),
      titleSmall: _sans(14, 600, color: t.ink),
      bodyLarge: _sans(16, 400, height: 1.5, color: t.ink),
      bodyMedium: _sans(14, 400, height: 1.45, color: t.ink),
      bodySmall: _sans(12, 400, height: 1.4, color: t.inkSoft),
      labelLarge: _sans(14, 600, tracking: 0.1, color: t.ink),
      labelMedium: _sans(12, 600, tracking: 0.2, color: t.inkSoft),
      labelSmall: _sans(11, 700, tracking: 1.0, color: t.inkSoft),
    );
  }

  static TextStyle _sans(
    double size,
    double weight, {
    double height = 1.45,
    double tracking = 0,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: _sansFamily,
      fontSize: size,
      height: height,
      letterSpacing: tracking,
      color: color,
      fontVariations: [FontVariation('wght', weight)],
    );
  }

  static TextStyle _serif(
    double size,
    double weight, {
    double height = 1.2,
    double tracking = 0,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: _serifFamily,
      fontSize: size,
      height: height,
      letterSpacing: tracking,
      color: color,
      fontVariations: [
        FontVariation('wght', weight),
        FontVariation('opsz', size.clamp(9, 144)),
        FontVariation('SOFT', 40),
        FontVariation('WONK', 1),
      ],
    );
  }
}
