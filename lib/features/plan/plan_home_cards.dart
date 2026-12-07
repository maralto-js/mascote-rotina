import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/plan_dao.dart';
import '../../core/theme/app_theme.dart';
import '../mascot/capi_portrait.dart';
import 'inbox_page.dart';
import 'plan_format.dart';
import 'project_detail_page.dart';
import 'review_page.dart';

/// As três prioridades escolhidas na última revisão concluída.
class WeeklyFocusCard extends StatelessWidget {
  const WeeklyFocusCard({super.key, required this.database});

  final AppDatabase database;

  @override
  Widget build(BuildContext context) {
    final dao = PlanDao(database);
    final t = context.tokens;
    final type = context.type;

    return StreamBuilder<List<ReviewFocusData>>(
      stream: dao.watchLatestFocus(),
      builder: (context, snapshot) {
        final focus = snapshot.data ?? const <ReviewFocusData>[];
        if (focus.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: PlanCard(
            padding: const EdgeInsets.fromLTRB(18, 16, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.flag_rounded, size: 17, color: t.accent),
                    const SizedBox(width: 7),
                    PlanLabel('Prioridades da semana', color: t.accent),
                  ],
                ),
                const SizedBox(height: 10),
                for (final item in focus)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: t.accentSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${item.rank}',
                            style: type.labelSmall?.copyWith(
                              color: t.accent,
                              fontVariations: const [
                                FontVariation('wght', 700),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            item.title,
                            style: type.bodyMedium?.copyWith(color: t.ink),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Caixa de entrada e revisão da semana: o convite para manter o sistema vivo.
class PlanHomeCard extends StatelessWidget {
  const PlanHomeCard({super.key, required this.database});

  final AppDatabase database;

  @override
  Widget build(BuildContext context) {
    final dao = PlanDao(database);
    final t = context.tokens;
    final weekStart = startOfWeek(DateTime.now());

    return StreamBuilder<int>(
      stream: dao.watchInboxCount(),
      builder: (context, inboxSnapshot) {
        final inbox = inboxSnapshot.data ?? 0;
        return StreamBuilder<WeeklyReview?>(
          stream: dao.watchReviewForWeek(weekStart),
          builder: (context, reviewSnapshot) {
            final review = reviewSnapshot.data;
            final completed = review?.completedAt != null;
            final pending = !completed;
            final mood = review?.mood;
            final moodText = mood == null
                ? ''
                : ' · ${moodEmoji[mood]} ${moodLabels[mood]}';

            return Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Container(
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: t.line),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    _HomeRow(
                      icon: Icons.inbox_rounded,
                      title: 'Caixa de entrada',
                      subtitle: inbox == 0
                          ? 'vazia — nada esperando'
                          : '$inbox ${inbox == 1 ? 'item esperando' : 'itens esperando'} triagem',
                      highlight: inbox > 0,
                      badge: inbox > 0 ? '$inbox' : null,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => InboxPage(database: database),
                        ),
                      ),
                    ),
                    Divider(height: 1, thickness: 1, color: t.line),
                    _HomeRow(
                      icon: completed
                          ? Icons.task_alt_rounded
                          : Icons.rate_review_outlined,
                      title: 'Revisão da semana',
                      subtitle: completed
                          ? 'concluída$moodText'
                          : review == null
                          ? '4 passos · uns 5 minutos'
                          : 'em andamento · passo ${(review.currentStep + 1).clamp(1, 4)}',
                      highlight: pending,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ReviewPage(
                            database: database,
                            weekStart: weekStart,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _HomeRow extends StatelessWidget {
  const _HomeRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.highlight,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool highlight;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 10, 13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: highlight ? t.accentSoft : t.surfaceAlt,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: highlight ? t.accent : t.inkSoft,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: type.titleSmall?.copyWith(
                        color: t.ink,
                        fontVariations: const [FontVariation('wght', 600)],
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: type.bodySmall?.copyWith(color: t.inkSoft),
                    ),
                  ],
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: t.accent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    badge!,
                    style: type.labelSmall?.copyWith(
                      color: t.onAccent,
                      letterSpacing: 0,
                      fontVariations: const [FontVariation('wght', 700)],
                    ),
                  ),
                ),
              Icon(Icons.chevron_right_rounded, color: t.inkSoft),
            ],
          ),
        ),
      ),
    );
  }
}

/// Um projeto parado por vez, no máximo uma vez por dia.
class StaleProjectCard extends StatefulWidget {
  const StaleProjectCard({super.key, required this.database});

  final AppDatabase database;

  @override
  State<StaleProjectCard> createState() => _StaleProjectCardState();
}

class _StaleProjectCardState extends State<StaleProjectCard> {
  late final PlanDao _dao = PlanDao(widget.database);
  Project? _project;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  Future<void> _resolve() async {
    try {
      final project = await _dao.staleProjectForToday();
      if (!mounted) return;
      setState(() => _project = project);
    } catch (_) {
      if (!mounted) return;
      setState(() => _project = null);
    }
  }

  Future<void> _act(Future<void> Function() action, String message) async {
    final project = _project;
    if (project == null || _busy) return;
    setState(() => _busy = true);
    await action();
    if (!mounted) return;
    setState(() {
      _project = null;
      _busy = false;
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final project = _project;
    if (project == null) return const SizedBox.shrink();

    final t = context.tokens;
    final type = context.type;
    final days = project.lastActivityAt == null
        ? project.staleDays
        : DateTime.now()
              .difference(project.lastActivityAt!)
              .inDays
              .clamp(0, 9999);

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        decoration: BoxDecoration(
          color: t.amber.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: t.amber.withValues(alpha: 0.32)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const CapiPortrait(size: 72),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PlanLabel('O Capi reparou', color: t.amber),
                      const SizedBox(height: 4),
                      Text(
                        '“${project.name}” está parado há $days dias.',
                        style: type.titleSmall?.copyWith(color: t.ink),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Quer continuar, pausar ou arquivar?',
                        style: type.bodySmall?.copyWith(color: t.inkSoft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    children: [
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _act(
                                () => _dao.snoozeStaleProject(project.id),
                                '“${project.name}” segue ativo por mais 7 dias.',
                              ),
                        child: const Text('Continuar'),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _act(
                                () => _dao.setProjectStatus(
                                  project.id,
                                  'paused',
                                ),
                                '“${project.name}” pausado.',
                              ),
                        child: const Text('Pausar'),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _act(
                                () => _dao.setProjectStatus(
                                  project.id,
                                  'archived',
                                ),
                                '“${project.name}” arquivado.',
                              ),
                        child: Text(
                          'Arquivar',
                          style: TextStyle(color: t.inkSoft),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ProjectDetailPage(
                        database: widget.database,
                        projectId: project.id,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  tooltip: 'Abrir projeto',
                  color: t.inkSoft,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
