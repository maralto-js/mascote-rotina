import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_shell.dart';
import 'core/db/app_database.dart';
import 'core/theme/app_theme.dart';

class MascoteApp extends StatelessWidget {
  const MascoteApp({super.key, required this.database});

  final AppDatabase database;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mascote',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [
        Locale('pt', 'BR'),
        Locale('pt'),
        Locale('en'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Um único estilo de barra do sistema para todas as rotas: sem isso as
      // abas sem AppBar ficavam com ícones brancos sobre o papel creme.
      builder: (context, child) {
        final theme = Theme.of(context);
        final t = theme.extension<AppColors>()!;
        final dark = theme.brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            statusBarBrightness: dark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: t.bg,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarIconBrightness: dark
                ? Brightness.light
                : Brightness.dark,
            systemStatusBarContrastEnforced: false,
            systemNavigationBarContrastEnforced: false,
          ),
          child: child!,
        );
      },
      home: AppShell(database: database),
    );
  }
}
