import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/library_dao.dart';
import '../../core/theme/app_theme.dart';
import '../mascot/capi_mood.dart';
import '../mascot/capi_portrait.dart';
import 'book_cover.dart';
import 'book_detail_page.dart';
import 'library_format.dart';
import 'reader_page.dart';

/// Bloco da home: o que está sendo lido agora e a meta do dia.
class ReadingHomeCard extends StatelessWidget {
  const ReadingHomeCard({
    super.key,
    required this.database,
    this.onOpenLibrary,
  });

  final AppDatabase database;
  final VoidCallback? onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    final dao = LibraryDao(database);
    final t = context.tokens;
    final type = context.type;

    return StreamBuilder<List<Book>>(
      stream: dao.watchReadingNow(),
      builder: (context, booksSnapshot) {
        final books = booksSnapshot.data ?? const <Book>[];
        return StreamBuilder<int>(
          stream: dao.watchPagesReadOn(DateTime.now()),
          builder: (context, pagesSnapshot) {
            final pages = pagesSnapshot.data ?? 0;
            return StreamBuilder<int>(
              stream: dao.watchDailyGoal(),
              builder: (context, goalSnapshot) {
                final goal = goalSnapshot.data ?? 20;
                final progress =
                    goal <= 0 ? 0.0 : (pages / goal).clamp(0.0, 1.0);
                final done = pages >= goal;
                final book = books.isEmpty ? null : books.first;

                if (book == null && pages == 0) {
                  return _LibraryPrompt(
                    goal: goal,
                    onOpenLibrary: onOpenLibrary,
                  );
                }

                return Semantics(
                  label: book == null
                      ? 'Meta de hoje: $pages de $goal páginas.'
                      : 'Lendo ${book.title}, página ${book.lastPage} de '
                          '${book.pageCount}. Meta de hoje: $pages de $goal.',
                  child: Container(
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: t.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        if (book != null)
                          InkWell(
                            onTap: () => _openDetail(context, book),
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 14, 14, 12),
                              child: Row(
                                children: [
                                  BookCover(
                                    book: book,
                                    width: 52,
                                    height: 72,
                                    radius: 10,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'LENDO AGORA',
                                          style: type.labelSmall?.copyWith(
                                            color: t.accent,
                                            letterSpacing: 1.2,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          book.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: type.titleMedium
                                              ?.copyWith(color: t.ink),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${pageLabel(book.lastPage > 0 ? book.lastPage : 1, book.pageCount)} · ${(bookProgress(book) * 100).round()}%',
                                          style: type.bodySmall
                                              ?.copyWith(color: t.inkSoft),
                                        ),
                                        const SizedBox(height: 6),
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(99),
                                          child: LinearProgressIndicator(
                                            value: bookProgress(book),
                                            minHeight: 4,
                                            backgroundColor: t.surfaceAlt,
                                            color: t.accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton.filled(
                                    onPressed: () => _openReader(context, book),
                                    tooltip: 'Continuar lendo',
                                    style: IconButton.styleFrom(
                                      backgroundColor: t.accent,
                                      foregroundColor: t.onAccent,
                                    ),
                                    icon: const Icon(
                                      Icons.play_arrow_rounded,
                                      size: 22,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (book != null)
                          Divider(color: t.line, height: 1),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (done)
                                    const CapiPortrait(
                                      size: 44,
                                      framed: false,
                                      interactive: false,
                                      mood: CapiMood.happy,
                                      label: 'Capi, meta de leitura batida',
                                    )
                                  else
                                    Icon(
                                      Icons.local_fire_department_outlined,
                                      size: 17,
                                      color: t.amber,
                                    ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      done
                                          ? 'Meta de hoje batida'
                                          : 'Meta de hoje',
                                      style: (done
                                              ? type.titleLarge
                                              : type.labelLarge)
                                          ?.copyWith(color: t.ink),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '$pages / $goal páginas',
                                    textAlign: TextAlign.end,
                                    style: tabular(
                                      type.bodySmall
                                          ?.copyWith(color: t.inkSoft),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 5,
                                  backgroundColor: t.surfaceAlt,
                                  color: done ? t.amber : t.accent,
                                ),
                              ),
                              if (books.length > 1) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'mais ${books.length - 1} ${books.length - 1 == 1 ? 'livro' : 'livros'} em andamento',
                                  style: type.bodySmall
                                      ?.copyWith(color: t.inkSoft),
                                ),
                              ],
                            ],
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
      },
    );
  }

  void _openReader(BuildContext context, Book book) {
    if (book.filePath.isEmpty) {
      _openDetail(context, book);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderPage(
          book: book,
          database: database,
          initialPage: resumePage(book),
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, Book book) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookDetailPage(book: book, database: database),
      ),
    );
  }
}

class _LibraryPrompt extends StatelessWidget {
  const _LibraryPrompt({required this.goal, required this.onOpenLibrary});

  final int goal;
  final VoidCallback? onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: t.line),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: t.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.auto_stories_rounded, color: t.accent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sua meta de leitura',
                  style: type.titleSmall?.copyWith(color: t.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  '$goal páginas por dia. Comece um livro na biblioteca.',
                  style: type.bodySmall?.copyWith(color: t.inkSoft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            onPressed: onOpenLibrary,
            child: const Text('Abrir'),
          ),
        ],
      ),
    );
  }
}
