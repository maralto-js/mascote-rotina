import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/plan_dao.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/page_glow.dart';
import '../../core/ui/page_header.dart';
import '../mascot/capi_portrait.dart';
import 'inbox_page.dart';
import 'plan_format.dart';
import 'project_detail_page.dart';
import 'project_editor_sheet.dart';
import 'review_history_page.dart';

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key, required this.database});

  final AppDatabase database;

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  late final PlanDao _dao = PlanDao(widget.database);
  String _status = 'active';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: PageGlow()),
          SafeArea(
          bottom: false,
          child: StreamBuilder<List<Project>>(
            stream: _dao.watchProjects(),
            builder: (context, projectsSnapshot) {
              if (!projectsSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final projects = projectsSnapshot.data!;
              return StreamBuilder<List<Task>>(
                stream: _dao.watchEveryTask(),
                builder: (context, tasksSnapshot) {
                  final tasks = tasksSnapshot.data ?? const <Task>[];
                  final now = DateTime.now();
                  final visible =
                      projects
                          .where((project) => _matchesFilter(project, now))
                          .toList()
                        ..sort(
                          (a, b) => a.name.toLowerCase().compareTo(
                            b.name.toLowerCase(),
                          ),
                        );

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 130),
                    children: [
                      PageHeader(
                        eyebrow: 'Seu plano',
                        title: 'Projetos',
                        subtitle:
                            'Um resultado por vez. Cada projeto vivo tem uma '
                            'próxima ação escrita.',
                        actions: [
                          IconButton(
                            onPressed: () => _openInbox(context),
                            icon: const Icon(Icons.inbox_rounded),
                            tooltip: 'Caixa de entrada',
                            color: t.inkSoft,
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ReviewHistoryPage(
                                  database: widget.database,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.history_rounded),
                            tooltip: 'Histórico de revisões',
                            color: t.inkSoft,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _StatusFilters(
                        selected: _status,
                        counts: _counts(projects, now),
                        onSelected: (status) => setState(() => _status = status),
                      ),
                      const SizedBox(height: 18),
                      if (visible.isEmpty)
                        _EmptyProjects(status: _status)
                      else
                        for (final project in visible) ...[
                          _ProjectCard(
                            project: project,
                            tasks: tasks,
                            now: now,
                            onTap: () => _openDetail(context, project.id),
                          ),
                          const SizedBox(height: 10),
                        ],
                    ],
                  );
                },
              );
            },
          ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Novo projeto'),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Map<String, int> _counts(List<Project> projects, DateTime now) {
    final counts = <String, int>{};
    for (final project in projects) {
      final key = project.status == 'active' && _isStale(project, now)
          ? 'stale'
          : project.status;
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return counts;
  }

  bool _matchesFilter(Project project, DateTime now) {
    if (_status == 'stale') {
      return project.status == 'active' && _isStale(project, now);
    }
    return project.status == _status;
  }

  static bool _isStale(Project project, DateTime now) {
    final last = project.lastActivityAt;
    if (last == null) return false;
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(last.year, last.month, last.day)).inDays;
    return days > project.staleDays;
  }

  void _openEditor(BuildContext context) {
    showProjectEditor(context, dao: _dao);
  }

  void _openDetail(BuildContext context, String id) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ProjectDetailPage(database: widget.database, projectId: id),
      ),
    );
  }

  Future<void> _openInbox(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InboxPage(database: widget.database),
      ),
    );
  }
}

class _StatusFilters extends StatelessWidget {
  const _StatusFilters({
    required this.selected,
    required this.counts,
    required this.onSelected,
  });

  final String selected;
  final Map<String, int> counts;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    const options = [
      ('active', 'Ativos'),
      ('stale', 'Parados'),
      ('paused', 'Pausados'),
      ('done', 'Concluídos'),
      ('archived', 'Arquivados'),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (status, label) in options)
          ChoiceChip(
            label: Text(
              (counts[status] ?? 0) == 0 ? label : '$label · ${counts[status]}',
            ),
            selected: selected == status,
            onSelected: (_) => onSelected(status),
          ),
      ],
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.tasks,
    required this.now,
    required this.onTap,
  });

  final Project project;
  final List<Task> tasks;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final stale = _ProjectsPageState._isStale(project, now);
    final open = tasks
        .where(
          (task) => task.projectId == project.id && task.completedAt == null,
        )
        .toList();
    final nextAction = _nextAction();

    return PlanCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  project.name,
                  style: type.titleMedium?.copyWith(color: t.ink),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              if (stale)
                _Pill(
                  label: 'parado',
                  color: t.amber,
                  background: t.amber.withValues(alpha: 0.14),
                )
              else
                _Pill(
                  label: _statusLabel(project.status),
                  color: t.inkSoft,
                  background: t.surfaceAlt,
                ),
            ],
          ),
          if ((project.outcome ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              project.outcome!,
              style: type.bodySmall?.copyWith(color: t.inkSoft),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                nextAction == null
                    ? Icons.error_outline_rounded
                    : Icons.arrow_forward_rounded,
                size: 17,
                color: nextAction == null ? t.amber : t.accent,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  nextAction?.title ?? 'Sem próxima ação',
                  style: type.bodyMedium?.copyWith(
                    color: nextAction == null ? t.ink : t.inkSoft,
                    fontVariations: nextAction == null
                        ? const [FontVariation('wght', 650)]
                        : null,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            [
              open.length == 1
                  ? '1 tarefa aberta'
                  : '${open.length} tarefas abertas',
              'ativo ${sinceLabel(project.lastActivityAt, now)}',
            ].join(' · '),
            style: type.bodySmall?.copyWith(
              color: t.inkSoft.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  Task? _nextAction() {
    final id = project.nextActionId;
    if (id == null) return null;
    for (final task in tasks) {
      if (task.id == id && task.completedAt == null) return task;
    }
    return null;
  }

  static String _statusLabel(String status) {
    switch (status) {
      case 'paused':
        return 'pausado';
      case 'done':
        return 'concluído';
      case 'archived':
        return 'arquivado';
      default:
        return 'ativo';
    }
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: context.type.labelSmall?.copyWith(
          color: color,
          letterSpacing: 0.2,
          fontVariations: const [FontVariation('wght', 650)],
        ),
      ),
    );
  }
}

class _EmptyProjects extends StatelessWidget {
  const _EmptyProjects({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final isDefault = status == 'active';

    return PlanCard(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
      child: Column(
        children: [
          const CapiPortrait(size: 104),
          const SizedBox(height: 16),
          Text(
            isDefault ? 'Nenhum projeto ainda.' : 'Nada por aqui.',
            style: type.headlineSmall?.copyWith(color: t.ink),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            isDefault
                ? 'Projeto é um resultado com uma próxima ação. '
                      'Comece pelo que você quer terminar.'
                : 'Nenhum projeto neste estado.',
            style: type.bodyMedium?.copyWith(color: t.inkSoft),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
