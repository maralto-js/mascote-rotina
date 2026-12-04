import 'package:material_ui/material_ui.dart';

import 'core/db/app_database.dart';
import 'core/theme/app_theme.dart';
import 'features/tasks/tasks_page.dart';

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
      home: TasksPage(database: database),
    );
  }
}
