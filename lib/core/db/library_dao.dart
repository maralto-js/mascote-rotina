import 'dart:math' as math;

import 'package:drift/drift.dart';

import 'app_database.dart';
import 'tables.dart';

part 'library_dao.g.dart';

/// Resultado de registrar uma página lida.
class PageReadOutcome {
  const PageReadOutcome({required this.recorded, required this.justCompleted});

  final bool recorded;
  final bool justCompleted;
}

/// Dados de um capítulo prontos para inserir na importação.
class ChapterDraft {
  const ChapterDraft({required this.title, required this.startPage});

  final String title;
  final int startPage;
}

/// Um capítulo com o intervalo já calculado para exibição.
class ChapterView {
  const ChapterView({required this.chapter, required this.endPage});

  final Chapter chapter;
  final int endPage;

  bool isDone(int maxPage) => maxPage >= endPage;
}

@DriftAccessor(
  tables: [Books, Chapters, ReadingSessions, PageReads, BookReads, AppSettings],
)
class LibraryDao extends DatabaseAccessor<AppDatabase> with _$LibraryDaoMixin {
  LibraryDao(super.db);

  // ---------------------------------------------------------------- leitura

  Stream<List<Book>> watchBooks() {
    final query = select(books)
      ..orderBy([
        (b) => OrderingTerm(expression: b.lastReadAt, mode: OrderingMode.desc),
        (b) => OrderingTerm.desc(b.createdAt),
      ]);
    return query.watch();
  }

  Stream<Book?> watchBook(String id) {
    return (select(books)..where((b) => b.id.equals(id)))
        .watchSingleOrNull();
  }

  Future<Book?> bookById(String id) {
    return (select(books)..where((b) => b.id.equals(id))).getSingleOrNull();
  }

  Future<Book?> findByHash(String hash) {
    return (select(books)..where((b) => b.fileHash.equals(hash)))
        .getSingleOrNull();
  }

  Stream<List<Book>> watchShelf(String shelf) {
    final query = select(books)
      ..where((b) => b.shelf.equals(shelf))
      ..orderBy([
        if (shelf == 'done')
          (b) => OrderingTerm(expression: b.finishedAt, mode: OrderingMode.desc)
        else
          (b) => OrderingTerm(expression: b.lastReadAt, mode: OrderingMode.desc),
        (b) => OrderingTerm.desc(b.createdAt),
      ]);
    return query.watch();
  }

  /// Livros que estão sendo lidos agora, mais recentes primeiro.
  Stream<List<Book>> watchReadingNow() {
    final query = select(books)
      ..where((b) => b.shelf.equals('reading'))
      ..orderBy([
        (b) => OrderingTerm(expression: b.lastReadAt, mode: OrderingMode.desc),
        (b) => OrderingTerm.desc(b.createdAt),
      ])
      ..limit(3);
    return query.watch();
  }

  // ------------------------------------------------------------- progresso

  /// Conta páginas distintas lidas hoje (uma linha por página/dia).
  Stream<int> watchPagesReadOn(DateTime day) {
    final target = _dayOnly(day);
    final count = pageReads.bookId.count();
    final query = selectOnly(pageReads)
      ..addColumns([count])
      ..where(pageReads.readOn.equals(target));
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }

  Future<int> pagesReadOn(DateTime day) async {
    final target = _dayOnly(day);
    final count = pageReads.bookId.count();
    final query = selectOnly(pageReads)
      ..addColumns([count])
      ..where(pageReads.readOn.equals(target));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Stream<int> watchTotalPagesRead() {
    final count = pageReads.bookId.count();
    final query = selectOnly(pageReads)..addColumns([count]);
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }

  Stream<int> watchPagesReadInBook(String bookId) {
    final count = pageReads.page.count(distinct: true);
    final query = selectOnly(pageReads)
      ..addColumns([count])
      ..where(pageReads.bookId.equals(bookId));
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }

  /// Páginas já lidas (distintas, qualquer dia) para o mapa do livro.
  Stream<Set<int>> watchReadPages(String bookId) {
    final query = selectOnly(pageReads, distinct: true)
      ..addColumns([pageReads.page])
      ..where(pageReads.bookId.equals(bookId))
      ..orderBy([OrderingTerm(expression: pageReads.page)]);
    return query
        .map((row) => row.read(pageReads.page)!)
        .watch()
        .map((pages) => pages.toSet());
  }

  Future<Set<int>> readPages(String bookId) async {
    final query = selectOnly(pageReads, distinct: true)
      ..addColumns([pageReads.page])
      ..where(pageReads.bookId.equals(bookId));
    final rows = await query.get();
    return rows.map((row) => row.read(pageReads.page)!).toSet();
  }

  /// Marca uma página como lida. Idempotente por (livro, página, dia).
  Future<PageReadOutcome> recordPageRead(String bookId, int page) {
    return transaction(() async {
      final now = DateTime.now();
      final today = _dayOnly(now);

      final existing = await (select(pageReads)
            ..where((p) =>
                p.bookId.equals(bookId) &
                p.page.equals(page) &
                p.readOn.equals(today)))
          .getSingleOrNull();
      final recorded = existing == null;
      if (recorded) {
        await into(pageReads).insert(
          PageReadsCompanion.insert(
            bookId: bookId,
            page: page,
            readOn: today,
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }

      final book = await bookById(bookId);
      if (book == null) {
        return const PageReadOutcome(recorded: false, justCompleted: false);
      }

      final maxPage = math.max(book.maxPage, page).clamp(1, book.pageCount);
      final wasDone = book.shelf == 'done';
      // Sem leitura nova hoje (página já contada), não re-conclui o livro:
      // isso mantém o "desfazer" estável ao reabrir na última página.
      final completed = recorded && !wasDone && maxPage >= book.pageCount;

      await (update(books)..where((b) => b.id.equals(bookId))).write(
        BooksCompanion(
          lastPage: Value(page),
          maxPage: Value(maxPage),
          shelf: Value(wasDone || completed ? 'done' : 'reading'),
          startedAt: Value(book.startedAt ?? now),
          finishedAt: completed && book.finishedAt == null
              ? Value(now)
              : const Value.absent(),
          lastReadAt: Value(now),
        ),
      );

      if (completed) {
        await (update(bookReads)
              ..where((r) => r.bookId.equals(bookId) & r.finishedAt.isNull()))
            .write(BookReadsCompanion(finishedAt: Value(now)));
      }

      return PageReadOutcome(
        recorded: recorded,
        justCompleted: completed,
      );
    });
  }

  /// Grava onde o leitor parou, sem contar página lida.
  Future<void> setLastPage(String bookId, int page) {
    return (update(books)..where((b) => b.id.equals(bookId))).write(
      BooksCompanion(
        lastPage: Value(page),
        lastReadAt: Value(DateTime.now()),
      ),
    );
  }

  /// Abre uma leitura: garante uma linha aberta em BookReads e move
  /// "quero ler" para "lendo". Reler um livro concluído também cria linha nova.
  Future<void> beginReading(String bookId) async {
    final book = await bookById(bookId);
    if (book == null) return;
    final now = DateTime.now();

    final open = await (select(bookReads)
          ..where((r) => r.bookId.equals(bookId) & r.finishedAt.isNull()))
        .getSingleOrNull();
    if (open == null) {
      await into(bookReads).insert(
        BookReadsCompanion.insert(bookId: bookId, startedAt: now),
      );
    }

    // "Lido" só sai da estante por escolha do usuário ou ao recomeçar.
    final shelf = book.shelf == 'want' ? 'reading' : book.shelf;
    await (update(books)..where((b) => b.id.equals(bookId))).write(
      BooksCompanion(
        shelf: Value(shelf),
        startedAt: Value(book.startedAt ?? now),
        lastReadAt: Value(now),
      ),
    );
  }

  Future<void> setShelf(String bookId, String shelf) async {
    final now = DateTime.now();
    final book = await bookById(bookId);
    if (book == null) return;

    if (shelf == 'done') {
      await (update(books)..where((b) => b.id.equals(bookId))).write(
        BooksCompanion(
          shelf: const Value('done'),
          finishedAt: Value(book.finishedAt ?? now),
          lastReadAt: Value(now),
        ),
      );
      await (update(bookReads)
            ..where((r) => r.bookId.equals(bookId) & r.finishedAt.isNull()))
          .write(BookReadsCompanion(finishedAt: Value(now)));
    } else {
      await (update(books)..where((b) => b.id.equals(bookId))).write(
        BooksCompanion(
          shelf: Value(shelf),
          finishedAt: const Value(null),
        ),
      );
    }
  }

  /// Desfaz uma conclusão automática, voltando o livro para "lendo".
  Future<void> undoCompletion(String bookId) async {
    await (update(books)..where((b) => b.id.equals(bookId))).write(
      const BooksCompanion(
        shelf: Value('reading'),
        finishedAt: Value(null),
      ),
    );
    final last = await (select(bookReads)
          ..where((r) => r.bookId.equals(bookId))
          ..orderBy([(r) => OrderingTerm.desc(r.startedAt)])
          ..limit(1))
        .getSingleOrNull();
    if (last != null) {
      await (update(bookReads)..where((r) => r.id.equals(last.id))).write(
        const BookReadsCompanion(finishedAt: Value(null)),
      );
    }
  }

  Future<void> resetProgress(String bookId) {
    return transaction(() async {
      await (delete(pageReads)..where((p) => p.bookId.equals(bookId))).go();
      await (delete(bookReads)..where((r) => r.bookId.equals(bookId))).go();
      await (update(books)..where((b) => b.id.equals(bookId))).write(
        const BooksCompanion(
          lastPage: Value(0),
          maxPage: Value(0),
          startedAt: Value(null),
          finishedAt: Value(null),
          shelf: Value('reading'),
        ),
      );
    });
  }

  Future<void> setPageMode(String bookId, String mode) {
    return (update(books)..where((b) => b.id.equals(bookId))).write(
      BooksCompanion(pageMode: Value(mode)),
    );
  }

  Future<void> updateMetadata(
    String bookId, {
    required String title,
    String? author,
    required String kind,
    required String shelf,
  }) {
    return (update(books)..where((b) => b.id.equals(bookId))).write(
      BooksCompanion(
        title: Value(title.trim()),
        author: Value(_emptyToNull(author)),
        kind: Value(kind),
        shelf: Value(shelf),
      ),
    );
  }

  Future<void> deleteBook(String bookId) {
    return (delete(books)..where((b) => b.id.equals(bookId))).go();
  }

  /// Remove só o arquivo, preservando histórico, mapa e progresso.
  ///
  /// O hash e a capa continuam no banco para que a próxima importação do
  /// mesmo PDF reconecte o arquivo a este livro em vez de criar outro.
  Future<void> removeBookFile(String bookId) {
    return (update(books)..where((b) => b.id.equals(bookId))).write(
      const BooksCompanion(filePath: Value('')),
    );
  }

  /// Recola um PDF já conhecido a um livro que perdeu o arquivo.
  Future<void> reattachBookFile(
    String bookId, {
    required String filePath,
    required String? coverPath,
    required int fileBytes,
    required int pageCount,
  }) {
    return (update(books)..where((b) => b.id.equals(bookId))).write(
      BooksCompanion(
        filePath: Value(filePath),
        coverPath: Value(coverPath),
        fileBytes: Value(fileBytes),
        pageCount: Value(pageCount),
      ),
    );
  }

  Future<List<Chapter>> chaptersOf(String bookId) {
    return (select(chapters)..where((c) => c.bookId.equals(bookId))).get();
  }

  // --------------------------------------------------------------- capítulos

  Stream<List<Chapter>> watchChapters(String bookId) {
    final query = select(chapters)
      ..where((c) => c.bookId.equals(bookId))
      ..orderBy([
        (c) => OrderingTerm(expression: c.startPage),
        (c) => OrderingTerm(expression: c.order),
      ]);
    return query.watch();
  }

  Future<List<ChapterView>> chapterViews(String bookId) async {
    final book = await bookById(bookId);
    if (book == null) return const [];
    final list = await (select(chapters)
          ..where((c) => c.bookId.equals(bookId))
          ..orderBy([(c) => OrderingTerm(expression: c.startPage)]))
        .get();
    return _withEnds(list, book.pageCount);
  }

  static List<ChapterView> _withEnds(List<Chapter> list, int pageCount) {
    final sorted = [...list]..sort((a, b) => a.startPage.compareTo(b.startPage));
    final views = <ChapterView>[];
    for (var i = 0; i < sorted.length; i++) {
      final end = i + 1 < sorted.length
          ? math.max(sorted[i].startPage, sorted[i + 1].startPage - 1)
          : pageCount;
      views.add(ChapterView(chapter: sorted[i], endPage: end));
    }
    return views;
  }

  Future<void> addChapter(String bookId, String title, int startPage) async {
    final existing = await (select(chapters)
          ..where((c) => c.bookId.equals(bookId)))
        .get();
    await into(chapters).insert(
      ChaptersCompanion.insert(
        bookId: bookId,
        order: existing.length,
        title: title.trim(),
        startPage: startPage,
      ),
    );
  }

  Future<void> deleteChapter(String chapterId) {
    return (delete(chapters)..where((c) => c.id.equals(chapterId))).go();
  }

  Future<void> insertChapters(String bookId, List<ChapterDraft> drafts) {
    if (drafts.isEmpty) return Future.value();
    return batch((b) {
      for (var i = 0; i < drafts.length; i++) {
        b.insert(
          chapters,
          ChaptersCompanion.insert(
            bookId: bookId,
            order: i,
            title: drafts[i].title,
            startPage: drafts[i].startPage,
          ),
        );
      }
    });
  }

  // ---------------------------------------------------------------- sessões

  Future<String> startSession(String bookId, int startPage) {
    return into(readingSessions).insertReturning(
      ReadingSessionsCompanion.insert(
        bookId: bookId,
        startedAt: DateTime.now(),
        startPage: startPage,
      ),
    ).then((row) => row.id);
  }

  Future<void> endSession(
    String sessionId, {
    required int endPage,
    required int activeSeconds,
  }) {
    return (update(readingSessions)
          ..where((s) => s.id.equals(sessionId)))
        .write(
      ReadingSessionsCompanion(
        endedAt: Value(DateTime.now()),
        endPage: Value(endPage),
        activeSeconds: Value(activeSeconds),
      ),
    );
  }

  Stream<List<BookRead>> watchBookReads(String bookId) {
    final query = select(bookReads)
      ..where((r) => r.bookId.equals(bookId))
      ..orderBy([(r) => OrderingTerm.desc(r.startedAt)]);
    return query.watch();
  }

  // -------------------------------------------------------------- importação

  Future<Book> insertImportedBook({
    required String id,
    required String title,
    String? author,
    required String kind,
    required String shelf,
    required String filePath,
    required String fileHash,
    required int fileBytes,
    required int pageCount,
    String? coverPath,
    List<ChapterDraft> chapters = const [],
  }) async {
    return transaction(() async {
      final book = await into(books).insertReturning(
        BooksCompanion.insert(
          id: Value(id),
          title: title,
          author: Value(_emptyToNull(author)),
          kind: Value(kind),
          shelf: Value(shelf),
          filePath: filePath,
          fileHash: fileHash,
          fileBytes: fileBytes,
          pageCount: pageCount,
          coverPath: Value(coverPath),
          startedAt: Value(shelf == 'reading' ? DateTime.now() : null),
        ),
      );
      if (chapters.isNotEmpty) {
        await insertChapters(id, chapters);
      }
      return book;
    });
  }

  // --------------------------------------------------------------- ajustes

  Future<String?> setting(String key) async {
    final row = await (select(appSettings)..where((s) => s.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Stream<String?> watchSetting(String key) {
    return (select(appSettings)..where((s) => s.key.equals(key)))
        .watchSingleOrNull()
        .map((row) => row?.value);
  }

  Future<void> setSetting(String key, String value) {
    return into(appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(key: key, value: value),
    );
  }

  Future<int> dailyGoal() async {
    final value = await setting('daily_page_goal');
    return int.tryParse(value ?? '') ?? 20;
  }

  Stream<int> watchDailyGoal() {
    return watchSetting('daily_page_goal')
        .map((value) => int.tryParse(value ?? '') ?? 20);
  }

  Future<bool> keepAwake() async {
    final value = await setting('reader_keep_awake');
    return value != 'false';
  }

  /// A notificação fixa com o resumo do dia vem ligada por padrão.
  Future<bool> summaryEnabled() async {
    final value = await setting('daily_summary');
    return value != 'false';
  }

  Future<void> setSummaryEnabled(bool enabled) =>
      setSetting('daily_summary', enabled ? 'true' : 'false');

  /// O Capi reage a eventos do app; desligar só o deixa em repouso.
  Future<bool> reactionsEnabled() async {
    final value = await setting('capi_reactions');
    return value != 'false';
  }

  Future<void> setReactionsEnabled(bool enabled) =>
      setSetting('capi_reactions', enabled ? 'true' : 'false');

  /// Avisos de 1 h e 30 min antes do horário vêm ligados por padrão.
  Future<bool> earlyRemindersEnabled() async {
    final value = await setting('early_reminders');
    return value != 'false';
  }

  Future<void> setEarlyRemindersEnabled(bool enabled) =>
      setSetting('early_reminders', enabled ? 'true' : 'false');

  static DateTime _dayOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
