import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/library_dao.dart';
import '../../core/theme/app_theme.dart';
import 'book_cover.dart';
import 'library_format.dart';
import 'page_map.dart';
import 'reader_page.dart';

class BookDetailPage extends StatefulWidget {
  const BookDetailPage({
    super.key,
    required this.book,
    required this.database,
  });

  final Book book;
  final AppDatabase database;

  @override
  State<BookDetailPage> createState() => _BookDetailPageState();
}

class _BookDetailPageState extends State<BookDetailPage> {
  late final LibraryDao _dao = LibraryDao(widget.database);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return StreamBuilder<Book?>(
      stream: _dao.watchBook(widget.book.id),
      builder: (context, snapshot) {
        final book = snapshot.data ?? widget.book;
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Voltar',
            ),
            title: Text(
              'Detalhes',
              style: context.type.titleMedium,
            ),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Mais opções do livro',
                onSelected: (value) => _onMenu(value, book),
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Editar dados'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'mode',
                    child: ListTile(
                      leading: Icon(Icons.auto_stories_outlined),
                      title: Text(
                        book.pageMode == 'spread'
                            ? 'Ler uma página'
                            : 'Ler duas páginas',
                      ),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'reset',
                    child: ListTile(
                      leading: Icon(Icons.restart_alt_rounded),
                      title: Text('Recomeçar do zero'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'removeFile',
                    child: ListTile(
                      leading: Icon(Icons.folder_off_outlined),
                      title: Text('Remover só o arquivo'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      leading: Icon(Icons.delete_outline_rounded, color: t.danger),
                      title: Text('Excluir livro',
                          style: TextStyle(color: t.danger)),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
            children: [
              _Hero(book: book),
              const SizedBox(height: 18),
              if (book.shelf == 'done') ...[
                _DoneBanner(book: book, onUndo: () => _undoCompletion(book)),
                const SizedBox(height: 14),
              ],
              _ProgressCard(
                book: book,
                onContinue: () => _openReader(
                  book,
                  book.shelf == 'done' ? 1 : resumePage(book),
                ),
                onReset: book.maxPage > 0 ? () => _confirmReset(book) : null,
              ),
              const SizedBox(height: 14),
              StreamBuilder<Set<int>>(
                stream: _dao.watchReadPages(book.id),
                builder: (context, snapshot) {
                  final readPages = snapshot.data ?? const <int>{};
                  return Column(
                    children: [
                      PageMapCard(
                        book: book,
                        readPages: readPages,
                        onOpenPage: (page) => _openReader(book, page),
                      ),
                      const SizedBox(height: 14),
                      _ChaptersSection(
                        book: book,
                        dao: _dao,
                        readPages: readPages,
                        onOpen: (page) => _openReader(book, page),
                        onAdd: () => _addChapter(book),
                        onDelete: (chapter) => _deleteChapter(chapter),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              _HistorySection(book: book, dao: _dao),
            ],
          ),
        );
      },
    );
  }

  Future<void> _onMenu(String value, Book book) async {
    switch (value) {
      case 'edit':
        await _editBook(book);
      case 'mode':
        await _dao.setPageMode(
          book.id,
          book.pageMode == 'spread' ? 'single' : 'spread',
        );
      case 'reset':
        await _confirmReset(book);
      case 'removeFile':
        await _confirmRemoveFile(book);
      case 'delete':
        await _confirmDelete(book);
    }
  }

  void _openReader(Book book, int page) {
    if (book.filePath.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Importe o PDF de novo para voltar a ler.'),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderPage(
          book: book,
          database: widget.database,
          initialPage: page,
        ),
      ),
    );
  }

  Future<void> _undoCompletion(Book book) async {
    await _dao.undoCompletion(book.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Conclusão desfeita. O livro voltou para “Lendo”.')),
    );
  }

  Future<void> _confirmReset(Book book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Recomeçar do zero?'),
        content: const Text(
          'O mapa de páginas e o histórico deste livro serão apagados. '
          'O arquivo PDF continua na biblioteca.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: context.tokens.danger),
            child: const Text('Recomeçar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _dao.resetProgress(book.id);
  }

  Future<void> _confirmRemoveFile(Book book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remover só o arquivo?'),
        content: const Text(
          'O progresso, o mapa de páginas e o histórico continuam salvos. '
          'Você pode importar o PDF de novo depois.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: context.tokens.danger),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await _deletePdf(book);
    await _dao.removeBookFile(book.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Arquivo removido. O histórico ficou.')),
    );
  }

  Future<void> _confirmDelete(Book book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir livro?'),
        content: Text(
          '“${book.title}”, o arquivo, o mapa de páginas e o histórico '
          'serão apagados de vez.',
          style: context.type.bodyMedium?.copyWith(color: context.tokens.inkSoft),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: context.tokens.danger),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await _deleteFiles(book);
    await _dao.deleteBook(book.id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _deleteFiles(Book book) async {
    await _deletePdf(book);
    try {
      final cover = book.coverPath;
      if (cover != null && cover.isNotEmpty) {
        final file = File(cover);
        if (await file.exists()) await file.delete();
      }
    } catch (_) {
      // Capa já removida ou sem permissão: o banco ainda é limpo.
    }
  }

  Future<void> _deletePdf(Book book) async {
    try {
      if (book.filePath.isNotEmpty) {
        final file = File(book.filePath);
        if (await file.exists()) await file.delete();
      }
    } catch (_) {
      // Arquivo já removido ou sem permissão: o banco ainda é limpo.
    }
  }

  Future<void> _editBook(Book book) async {
    final title = TextEditingController(text: book.title);
    final author = TextEditingController(text: book.author ?? '');
    var kind = book.kind;
    var shelf = book.shelf;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Editar dados'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: title,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(labelText: 'Título'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: author,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Autor'),
                    ),
                    const SizedBox(height: 16),
                    Text('TIPO', style: context.type.labelSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final entry in const {
                          'comic': 'HQ',
                          'book': 'Livro',
                          'manga': 'Mangá',
                        }.entries)
                          ChoiceChip(
                            label: Text(entry.value),
                            selected: kind == entry.key,
                            onSelected: (_) =>
                                setDialogState(() => kind = entry.key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text('ESTANTE', style: context.type.labelSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entry in const {
                          'reading': 'Lendo',
                          'want': 'Quero ler',
                          'done': 'Lido',
                          'dropped': 'Abandonado',
                        }.entries)
                          ChoiceChip(
                            label: Text(entry.value),
                            selected: shelf == entry.key,
                            onSelected: (_) =>
                                setDialogState(() => shelf = entry.key),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    );

    final newTitle = title.text.trim();
    final newAuthor = author.text.trim();
    title.dispose();
    author.dispose();

    if (saved != true || newTitle.isEmpty) return;
    await _dao.updateMetadata(
      book.id,
      title: newTitle,
      author: newAuthor.isEmpty ? null : newAuthor,
      kind: kind,
      shelf: shelf,
    );
  }

  Future<void> _addChapter(Book book) async {
    final title = TextEditingController();
    final page = TextEditingController(
      text: '${book.lastPage > 0 ? book.lastPage : 1}',
    );

    final added = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Adicionar capítulo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: page,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Página inicial',
                helperText: 'Entre 1 e ${book.pageCount}',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );

    final name = title.text.trim();
    final start = int.tryParse(page.text.trim());
    title.dispose();
    page.dispose();

    if (added != true || name.isEmpty) return;
    if (start == null || start < 1 || start > book.pageCount) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Página inválida.')),
      );
      return;
    }
    await _dao.addChapter(book.id, name, start);
  }

  Future<void> _deleteChapter(Chapter chapter) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remover capítulo?'),
        content: Text('“${chapter.title}” sai do sumário.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: context.tokens.danger),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _dao.deleteChapter(chapter.id);
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BookCover(book: book, width: 108, height: 152, radius: 16),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                book.title,
                style: type.headlineSmall?.copyWith(color: t.ink, height: 1.18),
              ),
              if (book.author?.isNotEmpty == true) ...[
                const SizedBox(height: 4),
                Text(
                  book.author!,
                  style: type.bodyMedium?.copyWith(color: t.inkSoft),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _Pill(
                    label: kindLabel(book.kind),
                    color: t.accent,
                    background: t.accentSoft,
                  ),
                  _Pill(
                    label: shelfLabel(book.shelf),
                    color: book.shelf == 'done' ? t.amber : t.inkSoft,
                    background: t.surfaceAlt,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${book.pageCount} páginas · ${formatBytes(book.fileBytes)}',
                style: type.bodySmall?.copyWith(color: t.inkSoft),
              ),
              if (book.filePath.isEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.folder_off_outlined, size: 14, color: t.danger),
                    const SizedBox(width: 5),
                    Text(
                      'arquivo removido',
                      style: type.bodySmall?.copyWith(color: t.danger),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: context.type.labelSmall?.copyWith(
          color: color,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.book,
    required this.onContinue,
    required this.onReset,
  });

  final Book book;
  final VoidCallback onContinue;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final progress = bookProgress(book);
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$percent%',
                style: type.displaySmall?.copyWith(color: t.accent),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  '${book.maxPage} de ${book.pageCount} páginas',
                  style: type.bodySmall?.copyWith(color: t.inkSoft),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: t.surfaceAlt,
              color: t.accent,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            book.lastPage > 0
                ? 'Você parou na página ${book.lastPage}.'
                : 'Ainda não começou.',
            style: type.bodySmall?.copyWith(color: t.inkSoft),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: book.filePath.isEmpty ? null : onContinue,
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: Text(
                    book.shelf == 'done'
                        ? 'Reler do começo'
                        : (book.maxPage > 0 ? 'Continuar lendo' : 'Começar'),
                  ),
                ),
              ),
              if (onReset != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  onPressed: onReset,
                  tooltip: 'Recomeçar do zero',
                  icon: Icon(Icons.restart_alt_rounded, color: t.inkSoft),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _DoneBanner extends StatelessWidget {
  const _DoneBanner({required this.book, required this.onUndo});

  final Book book;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        color: t.accentSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.accent.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_rounded, color: t.accent, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Concluído em ${shortDate(book.finishedAt)}',
                  style: context.type.titleSmall?.copyWith(color: t.ink),
                ),
                Text(
                  '${plural(daysBetween(book.startedAt, book.finishedAt), 'dia', 'dias')} de leitura',
                  style: context.type.bodySmall?.copyWith(color: t.inkSoft),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onUndo,
            child: const Text('Desfazer'),
          ),
        ],
      ),
    );
  }
}

class _ChaptersSection extends StatelessWidget {
  const _ChaptersSection({
    required this.book,
    required this.dao,
    required this.readPages,
    required this.onOpen,
    required this.onAdd,
    required this.onDelete,
  });

  final Book book;
  final LibraryDao dao;
  final Set<int> readPages;
  final ValueChanged<int> onOpen;
  final VoidCallback onAdd;
  final ValueChanged<Chapter> onDelete;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: t.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'CAPÍTULOS',
                  style: context.type.labelSmall?.copyWith(letterSpacing: 1.2),
                ),
              ),
              TextButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Marcar'),
              ),
            ],
          ),
          StreamBuilder<List<Chapter>>(
            stream: dao.watchChapters(book.id),
            builder: (context, snapshot) {
              final chapters = snapshot.data ?? const <Chapter>[];
              if (chapters.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Sem capítulos. Se o PDF tiver sumário, ele aparece aqui.',
                    style: context.type.bodySmall?.copyWith(color: t.inkSoft),
                  ),
                );
              }
              final views = _views(chapters, book.pageCount);
              return Column(
                children: [
                  for (final view in views)
                    _ChapterRow(
                      view: view,
                      done: readPages.contains(view.endPage),
                      onTap: () => onOpen(view.chapter.startPage),
                      onLongPress: () => onDelete(view.chapter),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  static List<ChapterView> _views(List<Chapter> chapters, int pageCount) {
    final sorted = [...chapters]
      ..sort((a, b) => a.startPage.compareTo(b.startPage));
    final views = <ChapterView>[];
    for (var i = 0; i < sorted.length; i++) {
      final end = i + 1 < sorted.length
          ? (sorted[i + 1].startPage - 1).clamp(sorted[i].startPage, pageCount)
          : pageCount;
      views.add(ChapterView(chapter: sorted[i], endPage: end));
    }
    return views;
  }
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    required this.view,
    required this.done,
    required this.onTap,
    required this.onLongPress,
  });

  final ChapterView view;
  final bool done;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      onLongPress: onLongPress,
      leading: Icon(
        done ? Icons.check_circle_rounded : Icons.circle_outlined,
        size: 20,
        color: done ? t.accent : t.inkSoft,
      ),
      title: Text(
        view.chapter.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: context.type.bodyMedium?.copyWith(
          color: done ? t.inkSoft : t.ink,
        ),
      ),
      trailing: Text(
        'p. ${view.chapter.startPage}–${view.endPage}',
        style: context.type.bodySmall?.copyWith(color: t.inkSoft),
      ),
    );
  }
}

class _HistorySection extends StatelessWidget {
  const _HistorySection({required this.book, required this.dao});

  final Book book;
  final LibraryDao dao;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: t.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'HISTÓRICO',
            style: context.type.labelSmall?.copyWith(letterSpacing: 1.2),
          ),
          const SizedBox(height: 6),
          StreamBuilder<List<BookRead>>(
            stream: dao.watchBookReads(book.id),
            builder: (context, snapshot) {
              final reads = snapshot.data ?? const <BookRead>[];
              if (reads.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    'Nenhuma leitura registrada ainda.',
                    style: context.type.bodySmall?.copyWith(color: t.inkSoft),
                  ),
                );
              }
              return Column(
                children: [
                  for (final read in reads)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Icon(
                            read.finishedAt == null
                                ? Icons.auto_stories_rounded
                                : Icons.check_rounded,
                            size: 17,
                            color: read.finishedAt == null ? t.accent : t.done,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              read.finishedAt == null
                                  ? 'Leitura em andamento desde ${shortDate(read.startedAt)}'
                                  : '${shortDate(read.startedAt)} → ${shortDate(read.finishedAt)}',
                              style: context.type.bodySmall
                                  ?.copyWith(color: t.inkSoft),
                            ),
                          ),
                          if (read.finishedAt != null)
                            Text(
                              '${daysBetween(read.startedAt, read.finishedAt)} d',
                              style: context.type.labelSmall?.copyWith(
                                color: t.inkSoft,
                                letterSpacing: 0,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
