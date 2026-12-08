import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/plan_dao.dart';
import '../../core/theme/app_theme.dart';
import '../mascot/capi_portrait.dart';
import 'plan_format.dart';
import 'review_page.dart';

class ReviewHistoryPage extends StatelessWidget {
  const ReviewHistoryPage({super.key, required this.database});

  final AppDatabase database;

  @override
  Widget build(BuildContext context) {
    final dao = PlanDao(database);
    final t = context.tokens;

    return Scaffold(
      appBar: AppBar(
        title: Text('Histórico de revisões', style: context.type.titleMedium),
        actions: [
          IconButton(
            onPressed: () => _openReview(context, null),
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Revisão desta semana',
          ),
        ],
      ),
      body: StreamBuilder<List<WeeklyReview>>(
        stream: dao.watchReviews(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final reviews = snapshot.data!;
          if (reviews.isEmpty) {
            return _EmptyHistory(onStart: () => _openReview(context, null));
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Text(
                '${reviews.length} ${reviews.length == 1 ? 'semana fechada' : 'semanas fechadas'}. '
                'Cada retrato fica como estava no dia.',
                style: context.type.bodyMedium?.copyWith(color: t.inkSoft),
              ),
              const SizedBox(height: 16),
              for (final review in reviews) ...[
                _ReviewCard(
                  review: review,
                  onTap: () => _openReview(context, review.weekStart),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    );
  }

  void _openReview(BuildContext context, DateTime? weekStart) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewPage(database: database, weekStart: weekStart),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review, required this.onTap});

  final WeeklyReview review;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final mood = review.mood;

    return PlanCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(18, 14, 16, 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.accentSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              mood == null ? Icons.check_rounded : moodIcon(mood),
              size: 22,
              color: t.accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  weekRangeLabel(review.weekStart),
                  style: type.titleMedium?.copyWith(color: t.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  '${review.tasksDoneSnapshot} concluídas · '
                  '${review.tasksOpenSnapshot} abertas · '
                  '${review.pagesReadSnapshot} páginas',
                  style: type.bodySmall?.copyWith(color: t.inkSoft),
                ),
                if (mood != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    moodLabels[mood] ?? '',
                    style: type.bodySmall?.copyWith(color: t.inkSoft),
                  ),
                ],
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: t.inkSoft),
        ],
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: PlanCard(
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
          child: Column(
            children: [
              const CapiPortrait(size: 108),
              const SizedBox(height: 16),
              Text(
                'Nenhuma revisão ainda.',
                style: type.headlineSmall?.copyWith(color: t.ink),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Cinco minutos por semana bastam para a lista não virar '
                'cemitério.',
                style: type.bodyMedium?.copyWith(color: t.inkSoft),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onStart,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Fazer a revisão'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
