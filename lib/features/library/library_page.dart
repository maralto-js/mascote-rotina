import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/library_dao.dart';
import '../../core/storage/device_storage.dart';
import '../../core/theme/app_theme.dart';
import '../mascot/capi_portrait.dart';
import 'book_cover.dart';
import 'book_detail_page.dart';
import 'import_confirm_sheet.dart';
import 'import_service.dart';
import 'library_format.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, required this.database});

  final AppDatabase database;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  late final LibraryDao _dao = LibraryDao(widget.database);
  late final ImportService _importService = ImportService(_dao);
  String? _shelf;
  bool _importing = false;
  Future<int?>? _freeBytes;

  @override
  void initState() {
    super.initState();
    _refreshStorage();
  }

  void _refreshStorage() {
    _freeBytes = DeviceStorage.freeBytes();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: _LibraryGlow(color: t)),
          SafeArea(
            bottom: false,
            child: StreamBuilder<List<Book>>(
              stream: _dao.watchBooks(),
              builder: (context, snapshot) {
                final books = snapshot.data ?? const <Book>[];
                final filtered = _shelf == null
                    ? books
                    : books.where((b) => b.shelf == _shelf).toList();
                final totalBytes = books.fold<int>(
                  0,
                  (sum, book) => sum + book.fileBytes,
                );

                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Header(
                              books: books,
                              onSettings: _openSettings,
                            ),
                            const SizedBox(height: 18),
                            _GoalCard(dao: _dao),
                            const SizedBox(height: 18),
                            _ShelfFilters(
                              selected: _shelf,
                              books: books,
                              onSelected: (shelf) =>
                                  setState(() => _shelf = shelf),
                            ),
                            const SizedBox(height: 12),
                            _StorageLine(
                              totalBytes: totalBytes,
                              freeBytes: _freeBytes,
                            ),
                            const SizedBox(height: 14),
                          ],
                        ),
                      ),
                    ),
                    if (filtered.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 10, 20, 150),
                          child: books.isEmpty
                              ? _EmptyLibrary(onImport: _importPdfs)
                              : _EmptyShelf(
                                  shelf: _shelf,
                                  onShowAll: () =>
                                      setState(() => _shelf = null),
                                ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 150),
                        sliver: SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 230,
                            mainAxisSpacing: 18,
                            crossAxisSpacing: 14,
                            childAspectRatio: 0.55,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final book = filtered[index];
                              return _BookCard(
                                book: book,
                                onTap: () => _openBook(book),
                              );
                            },
                            childCount: filtered.length,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 120,
            child: IgnorePointer(child: _BottomFade()),
          ),
        ],
      ),
      floatingActionButton: StreamBuilder<List<Book>>(
        stream: _dao.watchBooks(),
        builder: (context, snapshot) {
          final books = snapshot.data ?? const <Book>[];
          if (books.isEmpty) return const SizedBox.shrink();
          return FloatingActionButton.extended(
            onPressed: _importing ? null : _importPdfs,
            icon: _importing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add_rounded),
            label: Text(_importing ? 'Importando…' : 'Importar PDF'),
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  void _openBook(Book book) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookDetailPage(book: book, database: widget.database),
      ),
    );
  }

  Future<void> _openSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ReaderSettingsSheet(dao: _dao),
    );
  }

  Future<void> _importPdfs() async {
    if (_importing) return;
    setState(() => _importing = true);

    final progress = ValueNotifier<_ImportProgress?>(null);
    var dialogShown = false;
    final failures = <String>[];
    var added = 0;

    try {
      final result = await _importService.pickAndPrepare(
        onPicked: () {
          if (!mounted) return;
          dialogShown = true;
          unawaited(showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => _ImportProgressDialog(progress: progress),
          ));
        },
        onProgress: (index, total, name) {
          progress.value = _ImportProgress(
            index: index,
            total: total,
            name: name,
          );
        },
      );

      if (dialogShown && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        dialogShown = false;
      }

      if (result.duplicates > 0) {
        failures.add(result.duplicates == 1
            ? '1 PDF já estava na biblioteca.'
            : '${result.duplicates} PDFs já estavam na biblioteca.');
      }
      for (final failure in result.failures) {
        failures.add('${failure.fileName}: ${failure.message}');
      }

      for (final draft in result.drafts) {
        if (!mounted) break;
        final decision = await showImportConfirmSheet(context, draft);
        if (decision == null) continue;
        try {
          await _importService.commit(
            draft,
            title: decision.title,
            author: decision.author,
            kind: decision.kind,
            shelf: decision.shelf,
          );
          added++;
        } catch (error) {
          failures.add('${draft.fileName}: não foi possível salvar ($error).');
        }
      }
    } catch (error) {
      failures.add('Não foi possível importar: $error');
    } finally {
      if (dialogShown && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      progress.dispose();
      if (mounted) {
        setState(() {
          _importing = false;
          _refreshStorage();
        });
      }
    }

    if (!mounted) return;
    final message = <String>[
      if (added > 0) '$added ${added == 1 ? 'livro adicionado' : 'livros adicionados'}.',
      ...failures,
    ].join(' ');
    if (message.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          duration: Duration(seconds: failures.isEmpty ? 3 : 6),
        ),
      );
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.books, required this.onSettings});

  final List<Book> books;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final reading = books.where((b) => b.shelf == 'reading').length;
    final done = books.where((b) => b.shelf == 'done').length;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'BIBLIOTECA',
                style: type.labelSmall?.copyWith(
                  color: t.inkSoft,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 6),
              Text('Estante', style: type.displaySmall?.copyWith(color: t.ink)),
              const SizedBox(height: 4),
              Text(
                '${plural(books.length, 'livro', 'livros')} · '
                '$reading lendo · $done ${done == 1 ? 'lido' : 'lidos'}',
                style: type.bodyMedium?.copyWith(color: t.inkSoft),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onSettings,
          tooltip: 'Ajustes de leitura',
          icon: Icon(Icons.tune_rounded, color: t.inkSoft),
        ),
      ],
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.dao});

  final LibraryDao dao;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return StreamBuilder<int>(
      stream: dao.watchPagesReadOn(DateTime.now()),
      builder: (context, pageSnapshot) {
        final pages = pageSnapshot.data ?? 0;
        return StreamBuilder<int>(
          stream: dao.watchDailyGoal(),
          builder: (context, goalSnapshot) {
            final goal = goalSnapshot.data ?? 20;
            final progress = goal <= 0 ? 0.0 : (pages / goal).clamp(0.0, 1.0);
            final done = pages >= goal;

            return Semantics(
              label: 'Meta de hoje: $pages de $goal páginas.',
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
                decoration: BoxDecoration(
                  color: t.accentSoft,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: t.accent.withValues(alpha: 0.18)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'META DE HOJE',
                            style: type.labelSmall?.copyWith(
                              color: t.inkSoft,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            done
                                ? 'Meta batida. Capi aprova.'
                                : '$pages de $goal páginas',
                            style: tabular(
                              type.titleLarge?.copyWith(color: t.ink),
                            ),
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 7,
                              backgroundColor:
                                  t.surface.withValues(alpha: 0.7),
                              color: t.accent,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            done
                                ? 'Pode parar por aqui ou continuar de vontade.'
                                : '${goal - pages} ${goal - pages == 1 ? 'página' : 'páginas'} para liberar o dia.',
                            style: type.bodySmall?.copyWith(color: t.inkSoft),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    CapiPortrait(size: 64, interactive: false),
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

class _ShelfFilters extends StatelessWidget {
  const _ShelfFilters({
    required this.selected,
    required this.books,
    required this.onSelected,
  });

  final String? selected;
  final List<Book> books;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    int count(String shelf) => books.where((b) => b.shelf == shelf).length;

    final filters = <(String?, String)>[
      (null, 'Todos'),
      ('reading', 'Lendo'),
      ('want', 'Quero ler'),
      ('done', 'Lidos'),
      ('dropped', 'Abandonados'),
    ];

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (shelf, label) = filters[index];
          final isSelected = selected == shelf;
          final suffix = shelf == null ? books.length : count(shelf);
          return ChoiceChip(
            label: Text(suffix > 0 ? '$label · $suffix' : label),
            selected: isSelected,
            onSelected: (_) => onSelected(shelf),
            labelStyle: context.type.labelLarge?.copyWith(
              color: isSelected ? t.accent : t.inkSoft,
            ),
          );
        },
      ),
    );
  }
}

class _StorageLine extends StatelessWidget {
  const _StorageLine({required this.totalBytes, required this.freeBytes});

  final int totalBytes;
  final Future<int?>? freeBytes;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FutureBuilder<int?>(
      future: freeBytes,
      builder: (context, snapshot) {
        final free = snapshot.data;
        final text = free == null
            ? 'Biblioteca ocupa ${formatBytes(totalBytes)}'
            : 'Biblioteca ocupa ${formatBytes(totalBytes)} · '
                '${formatBytes(free)} livres';
        return Row(
          children: [
            Icon(Icons.sd_storage_outlined, size: 15, color: t.inkSoft),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                text,
                style: context.type.bodySmall?.copyWith(color: t.inkSoft),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BookCard extends StatelessWidget {
  const _BookCard({required this.book, required this.onTap});

  final Book book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final progress = bookProgress(book);
    final missingFile = book.filePath.isEmpty;

    return Semantics(
      button: true,
      label: '${book.title}. ${shelfLabel(book.shelf)}. '
          '${book.maxPage} de ${book.pageCount} páginas.',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  BookCover(book: book, radius: 16),
                  if (book.shelf == 'done')
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: t.accent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'LIDO',
                          style: type.labelSmall?.copyWith(
                            color: t.onAccent,
                            letterSpacing: 0.8,
                            fontSize: 9,
                          ),
                        ),
                      ),
                    ),
                  if (missingFile)
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: t.ink.withValues(alpha: 0.82),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.folder_off_outlined,
                                size: 12, color: t.bg),
                            const SizedBox(width: 4),
                            Text(
                              'sem arquivo',
                              style: type.labelSmall?.copyWith(
                                color: t.bg,
                                letterSpacing: 0,
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 9),
            Text(
              book.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: type.titleSmall?.copyWith(color: t.ink, height: 1.25),
            ),
            const SizedBox(height: 2),
            Text(
              book.author?.isNotEmpty == true
                  ? book.author!
                  : kindLabel(book.kind),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: type.bodySmall?.copyWith(color: t.inkSoft),
            ),
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: t.surfaceAlt,
                color: book.shelf == 'done' ? t.amber : t.accent,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${book.maxPage}/${book.pageCount}',
              style: type.labelSmall?.copyWith(
                color: t.inkSoft,
                letterSpacing: 0,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.onImport});

  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: t.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CapiPortrait(size: 120, interactive: false),
          const SizedBox(height: 16),
          Text(
            'Sua estante está vazia.',
            style: type.headlineSmall?.copyWith(color: t.ink),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Importe um PDF do aparelho ou do Google Drive. '
            'O Capi guarda onde você parou, página por página.',
            style: type.bodyMedium?.copyWith(color: t.inkSoft),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onImport,
            icon: const Icon(Icons.upload_file_rounded, size: 20),
            label: const Text('Importar PDF'),
          ),
        ],
      ),
    );
  }
}

class _EmptyShelf extends StatelessWidget {
  const _EmptyShelf({required this.shelf, required this.onShowAll});

  final String? shelf;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.filter_alt_off_outlined, size: 36, color: t.inkSoft),
          const SizedBox(height: 12),
          Text(
            shelf == null
                ? 'Nada por aqui.'
                : 'Nada em “${shelfLabel(shelf!)}”.',
            style: context.type.titleMedium?.copyWith(color: t.ink),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onShowAll,
            child: const Text('Ver todos os livros'),
          ),
        ],
      ),
    );
  }
}

class _ReaderSettingsSheet extends StatefulWidget {
  const _ReaderSettingsSheet({required this.dao});

  final LibraryDao dao;

  @override
  State<_ReaderSettingsSheet> createState() => _ReaderSettingsSheetState();
}

class _ReaderSettingsSheetState extends State<_ReaderSettingsSheet> {
  late final TextEditingController _goal = TextEditingController();
  bool _keepAwake = true;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final goal = await widget.dao.dailyGoal();
    final keepAwake = await widget.dao.keepAwake();
    if (!mounted) return;
    setState(() {
      _goal.text = '$goal';
      _keepAwake = keepAwake;
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).padding.bottom +
            20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
          const SizedBox(height: 18),
          Text('Leitura', style: type.headlineSmall?.copyWith(color: t.ink)),
          const SizedBox(height: 4),
          Text(
            'A meta vale para todos os livros. O padrão é 20 páginas por dia.',
            style: type.bodyMedium?.copyWith(color: t.inkSoft),
          ),
          const SizedBox(height: 18),
          if (!_loaded)
            const Center(child: CircularProgressIndicator())
          else ...[
            TextField(
              controller: _goal,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Meta diária de páginas',
                helperText: 'Entre 5 e 200 páginas',
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              value: _keepAwake,
              onChanged: (value) => setState(() => _keepAwake = value),
              contentPadding: EdgeInsets.zero,
              title: const Text('Manter a tela ligada no leitor'),
              subtitle: Text(
                'A tela não apaga enquanto você lê.',
                style: type.bodySmall?.copyWith(color: t.inkSoft),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _save,
              child: const Text('Salvar'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _save() async {
    final goal = int.tryParse(_goal.text.trim());
    if (goal == null || goal < 5 || goal > 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Use uma meta entre 5 e 200 páginas.')),
      );
      return;
    }
    await widget.dao.setSetting('daily_page_goal', '$goal');
    await widget.dao.setSetting('reader_keep_awake', '$_keepAwake');
    if (!mounted) return;
    Navigator.of(context).pop();
  }
}

class _ImportProgress {
  const _ImportProgress({
    required this.index,
    required this.total,
    required this.name,
  });

  final int index;
  final int total;
  final String name;
}

class _ImportProgressDialog extends StatelessWidget {
  const _ImportProgressDialog({required this.progress});

  final ValueNotifier<_ImportProgress?> progress;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('Preparando PDF'),
        content: ValueListenableBuilder<_ImportProgress?>(
          valueListenable: progress,
          builder: (context, value, child) {
            final current = value;
            final fraction = current == null || current.total == 0
                ? null
                : (current.index + 0.5) / current.total;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  current == null
                      ? 'Lendo os arquivos escolhidos…'
                      : '${current.index + 1} de ${current.total}: ${current.name}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodyMedium?.copyWith(color: t.inkSoft),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 6,
                    backgroundColor: t.surfaceAlt,
                    color: t.accent,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LibraryGlow extends StatelessWidget {
  const _LibraryGlow({required this.color});

  final AppColors color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.bg,
        gradient: RadialGradient(
          center: const Alignment(-0.9, -0.9),
          radius: 1.3,
          colors: [
            color.amber.withValues(alpha: isDark ? 0.12 : 0.07),
            color.bg.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

class _BottomFade extends StatelessWidget {
  const _BottomFade();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.bg.withValues(alpha: 0), t.bg],
          stops: const [0, 0.62],
        ),
      ),
    );
  }
}
