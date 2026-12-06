import 'package:material_ui/material_ui.dart';

import 'core/db/app_database.dart';
import 'features/focus/focus_page.dart';
import 'features/library/library_page.dart';
import 'features/plan/projects_page.dart';
import 'features/tasks/tasks_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.database});

  final AppDatabase database;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          TasksPage(
            database: widget.database,
            onOpenLibrary: () => setState(() => _index = 3),
          ),
          ProjectsPage(database: widget.database),
          LibraryPage(database: widget.database),
          FocusPage(database: widget.database),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.checklist_rounded),
            selectedIcon: Icon(Icons.checklist_rounded),
            label: 'Tarefas',
          ),
          NavigationDestination(
            icon: Icon(Icons.folder_outlined),
            selectedIcon: Icon(Icons.folder_rounded),
            label: 'Projetos',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_stories_outlined),
            selectedIcon: Icon(Icons.auto_stories_rounded),
            label: 'Biblioteca',
          ),
          NavigationDestination(
            icon: Icon(Icons.center_focus_strong_outlined),
            selectedIcon: Icon(Icons.center_focus_strong_rounded),
            label: 'Foco',
          ),
        ],
      ),
    );
  }
}
