import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'core/db/app_database.dart';
import 'core/db/library_dao.dart';
import 'core/db/task_dao.dart';
import 'core/notifications/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/focus/focus_page.dart';
import 'features/library/library_page.dart';
import 'features/mascot/capi_mood.dart';
import 'features/plan/projects_page.dart';
import 'features/plan/quick_capture_sheet.dart';
import 'features/settings/settings_page.dart';
import 'features/tasks/task_editor_sheet.dart';
import 'features/tasks/task_format.dart';
import 'features/tasks/tasks_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.database});

  final AppDatabase database;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _index = 0;
  late final TaskDao _dao = TaskDao(widget.database);
  StreamSubscription<NotificationIntent>? _subscription;
  StreamSubscription<Object?>? _updates;
  Timer? _summaryDebounce;

  /// Impede que um toque duplo na ação abra duas folhas.
  bool _routing = false;

  @override
  void initState() {
    super.initState();
    _subscription = NotificationService.instance.intents.listen(_handleIntent);
    WidgetsBinding.instance.addObserver(this);
    // Qualquer escrita (tarefa, página lida, meta) recompõe o resumo fixo.
    _updates = widget.database.tableUpdates().listen((_) => _queueSummary());
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _summaryDebounce?.cancel();
    _updates?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _queueSummary();
      CapiController.instance.wake();
    }
  }

  /// Junta as escritas em rajada (uma conclusão mexe em várias tabelas).
  void _queueSummary() {
    _summaryDebounce?.cancel();
    _summaryDebounce = Timer(
      const Duration(milliseconds: 900),
      () => NotificationService.instance.refreshSummary(widget.database),
    );
  }

  /// Pede permissão e reancora todos os lembretes a cada abertura.
  Future<void> _bootstrap() async {
    final service = NotificationService.instance;
    await service.ensurePermission();
    if (!mounted) return;
    final capi = CapiController.instance;
    final library = LibraryDao(widget.database);
    capi.playful = await library.reactionsEnabled();
    service.earlyReminders = await library.earlyRemindersEnabled();
    capi.start();
    await service.syncTasks(_dao);
    await service.scheduleBackupReminders();
    await service.refreshSummary(widget.database);
    final launch = service.takeLaunchIntent();
    if (launch != null) await _handleIntent(launch);
  }

  Future<void> _handleIntent(NotificationIntent intent) async {
    if (!mounted || _routing) return;
    _routing = true;
    try {
      switch (intent) {
        case ShowBackupIntent():
          setState(() => _index = 0);
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SettingsPage(database: widget.database),
            ),
          );
        case ShowCaptureIntent():
          setState(() => _index = 0);
          await showQuickCapture(context, dao: _dao);
        case ShowTodayIntent():
          setState(() => _index = 0);
        case OpenTaskIntent(:final taskId):
          final task = await _dao.taskById(taskId);
          if (!mounted) return;
          if (task == null) {
            _snack('Essa tarefa não existe mais.');
            return;
          }
          setState(() => _index = 0);
          await showTaskEditor(context, dao: _dao, task: task);
        case SnoozeTaskIntent(:final taskId, :final delay):
          await _snooze(taskId, delay);
      }
    } finally {
      _routing = false;
    }
  }

  Future<void> _snooze(String taskId, Duration delay) async {
    final task = await _dao.taskById(taskId);
    if (!mounted) return;
    if (task == null) {
      await NotificationService.instance.cancelTaskReminder(taskId);
      _snack('Essa tarefa não existe mais.');
      return;
    }
    if (task.completedAt != null) {
      await NotificationService.instance.cancelTaskReminder(taskId);
      _snack('Essa tarefa já foi concluída.');
      return;
    }

    final due = DateTime.now().add(delay);
    await _dao.setDueAt(taskId, due);
    final updated = await _dao.taskById(taskId);
    if (updated == null) return;
    await NotificationService.instance.scheduleTaskReminder(updated);
    if (!mounted) return;
    setState(() => _index = 0);
    _snack('“${updated.title}” adiada para ${timeLabel(due)}.');
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final fade = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final pages = <Widget>[
      TasksPage(
        database: widget.database,
        onOpenLibrary: () => setState(() => _index = 3),
      ),
      ProjectsPage(database: widget.database),
      LibraryPage(database: widget.database),
      FocusPage(database: widget.database),
    ];

    return Scaffold(
      // As quatro abas ficam montadas: a troca é um cross-fade de 180 ms e
      // cada página guarda rolagem, filtros e formulários. A página escondida
      // não recebe toque, foco de leitor de tela nem tickers.
      body: ColoredBox(
        color: t.bg,
        child: Stack(
          fit: StackFit.expand,
          children: [
            for (var i = 0; i < pages.length; i++)
              AnimatedOpacity(
                opacity: i == _index ? 1 : 0,
                duration: fade,
                curve: Curves.easeOut,
                child: IgnorePointer(
                  ignoring: i != _index,
                  child: ExcludeSemantics(
                    excluding: i != _index,
                    child: TickerMode(
                      enabled: i == _index,
                      child: pages[i],
                    ),
                  ),
                ),
              ),
          ],
        ),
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
