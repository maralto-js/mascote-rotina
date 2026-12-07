import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/theme/app_theme.dart';

/// Grade de páginas: lida, não lida e a página atual.
class PageMapGrid extends StatelessWidget {
  const PageMapGrid({
    super.key,
    required this.pageCount,
    required this.readPages,
    required this.onTapPage,
    this.currentPage,
    this.cell = 22,
  });

  final int pageCount;
  final Set<int> readPages;
  final ValueChanged<int> onTapPage;
  final int? currentPage;
  final double cell;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final perRow = ((width + 4) / (cell + 4)).floor().clamp(4, 40);
        return GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: pageCount,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: perRow,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: 1,
          ),
          itemBuilder: (context, index) {
            final page = index + 1;
            final read = readPages.contains(page);
            final current = currentPage == page;
            return Semantics(
              label: 'Página $page, ${read ? 'lida' : 'não lida'}',
              button: true,
              child: InkWell(
                onTap: () => onTapPage(page),
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  decoration: BoxDecoration(
                    color: read ? t.accent : t.surfaceAlt,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: current
                          ? t.amber
                          : read
                          ? t.accent
                          : t.line,
                      width: current ? 2 : 1,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class PageMapCard extends StatelessWidget {
  const PageMapCard({
    super.key,
    required this.book,
    required this.readPages,
    required this.onOpenPage,
  });

  final Book book;
  final Set<int> readPages;
  final ValueChanged<int> onOpenPage;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final distinct = readPages.length;
    final progress = book.pageCount <= 0
        ? 0.0
        : (distinct / book.pageCount).clamp(0.0, 1.0);
    final percent = (progress * 100).round();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: t.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Em fonte grande (200%) o rótulo e a contagem não cabem lado a lado.
          if (MediaQuery.textScalerOf(context).scale(12) > 18)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MAPA DO LIVRO',
                  style: type.labelSmall?.copyWith(letterSpacing: 1.2),
                ),
                const SizedBox(height: 2),
                Text(
                  '$distinct de ${book.pageCount} páginas · $percent%',
                  style: type.bodySmall?.copyWith(color: t.inkSoft),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    'MAPA DO LIVRO',
                    style: type.labelSmall?.copyWith(letterSpacing: 1.2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$distinct de ${book.pageCount} páginas · $percent%',
                  style: type.bodySmall?.copyWith(color: t.inkSoft),
                ),
              ],
            ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: t.surfaceAlt,
              color: t.accent,
            ),
          ),
          const SizedBox(height: 14),
          if (book.pageCount <= 120) ...[
            PageMapGrid(
              pageCount: book.pageCount,
              readPages: readPages,
              currentPage: book.lastPage,
              onTapPage: onOpenPage,
            ),
          ] else ...[
            Text(
              'Livro grande: abra o mapa completo para ver página por página.',
              style: type.bodySmall?.copyWith(color: t.inkSoft),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _openFullMap(context),
              icon: const Icon(Icons.grid_view_rounded, size: 18),
              label: const Text('Ver mapa completo'),
            ),
          ],
        ],
      ),
    );
  }

  void _openFullMap(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        final t = sheetContext.tokens;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.82,
          maxChildSize: 0.95,
          builder: (context, scrollController) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: t.line,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Mapa de ${book.title}',
                    style: sheetContext.type.headlineSmall?.copyWith(
                      color: t.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Toque numa página para abrir o leitor nela.',
                    style: sheetContext.type.bodySmall?.copyWith(
                      color: t.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: scrollController,
                      child: PageMapGrid(
                        pageCount: book.pageCount,
                        readPages: readPages,
                        currentPage: book.lastPage,
                        onTapPage: (page) {
                          Navigator.of(sheetContext).pop();
                          onOpenPage(page);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
