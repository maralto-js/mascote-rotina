import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/db/app_database.dart';
import '../../core/db/library_dao.dart';
import '../../core/focus/focus_bridge.dart';
import '../../core/storage/device_storage.dart';
import '../../core/theme/app_theme.dart';
import '../mascot/capi_mood.dart';
import 'library_format.dart';
import 'page_map.dart';

class ReaderPage extends StatefulWidget {
  const ReaderPage({
    super.key,
    required this.book,
    required this.database,
    this.initialPage,
  });

  final Book book;
  final AppDatabase database;
  final int? initialPage;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> with WidgetsBindingObserver {
  late final LibraryDao _dao = LibraryDao(widget.database);
  final PdfViewerController _controller = PdfViewerController();

  late int _currentPage;
  late int _pageCount;
  late String _pageMode;

  Timer? _secondTimer;
  Timer? _dwellTimer;
  String? _sessionId;
  int _activeSeconds = 0;

  /// Tempo que a página atual ficou visível. A leitura só conta depois de
  /// [_countAfter], para paginar rápido não liberar a meta.
  static const _countAfter = Duration(seconds: 3);
  Duration _dwellElapsed = Duration.zero;
  DateTime _lastTick = DateTime.now();

  /// Quando a página atual passou a estar na frente do usuário.
  DateTime _pageShownAt = DateTime.now();
  bool _countedThisPage = false;
  bool _disposing = false;
  final ValueNotifier<double> _dwellProgress = ValueNotifier(0);
  AppLifecycleState _lifecycle = AppLifecycleState.resumed;
  bool _keepAwake = true;
  bool _chrome = true;
  bool _completionShown = false;
  /// Meta de hoje já estava batida na leitura anterior desta sessão.
  bool? _goalWasMet;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageCount = widget.book.pageCount;
    _pageMode = widget.book.pageMode;
    _currentPage = (widget.initialPage ?? resumePage(widget.book)).clamp(
      1,
      _pageCount,
    );
    unawaited(_primeGoal());
    _startDwellTimer();
    unawaited(_start());
  }

  /// Foto da meta ao abrir: sem isso, quem cruza a meta na primeira página
  /// contada da sessão não veria a celebração.
  Future<void> _primeGoal() async {
    final goal = await _dao.dailyGoal();
    final read = await _dao.pagesReadOn(DateTime.now());
    // Se uma página contou antes desta consulta, o valor já é confiável.
    if (!mounted || _goalWasMet != null) return;
    _goalWasMet = read >= goal;
  }

  Future<void> _start() async {
    try {
      await _dao.beginReading(widget.book.id);
      _sessionId = await _dao.startSession(widget.book.id, _currentPage);
      _keepAwake = await _dao.keepAwake();
      if (_keepAwake) await DeviceStorage.setKeepScreenOn(true);
    } catch (error) {
      // Sessão ou tela ligada nunca podem impedir a leitura e a contagem.
      debugPrint('Falha ao iniciar a sessão de leitura: $error');
    }
    if (!mounted) return;
    setState(() => _started = true);
    _startSecondTimer();
  }

  /// O leitor está na frente do usuário. `inactive` conta: ele aparece quando
  /// o painel de notificações desce e o app continua visível.
  bool get _readerVisible =>
      _lifecycle == AppLifecycleState.resumed ||
      _lifecycle == AppLifecycleState.inactive;

  /// Conta a página pelo tempo visível, não por um timer único: se o sistema
  /// atrasar um tick, o próximo recupera o tempo real decorrido.
  void _startDwellTimer() {
    _dwellTimer?.cancel();
    _lastTick = DateTime.now();
    _dwellTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      final now = DateTime.now();
      final delta = now.difference(_lastTick);
      _lastTick = now;
      if (!mounted || !_readerVisible || _countedThisPage) {
        return;
      }
      // App congelado, tela bloqueada ou troca de app não contam como leitura.
      _dwellElapsed += delta > const Duration(seconds: 1)
          ? const Duration(milliseconds: 200)
          : delta;
      _dwellProgress.value =
          (_dwellElapsed.inMilliseconds / _countAfter.inMilliseconds).clamp(
            0.0,
            1.0,
          );
      if (_dwellElapsed >= _countAfter) {
        _countedThisPage = true;
        HapticFeedback.selectionClick();
        unawaited(_recordPages(_currentPage));
      }
    });
  }

  /// Fecha a contagem da página atual pelo relógio, sem depender de ticks.
  /// Usado ao trocar de página, sair do app ou fechar o leitor.
  void _flushDwell() {
    if (_countedThisPage) return;
    if (DateTime.now().difference(_pageShownAt) < _countAfter) return;
    _countedThisPage = true;
    unawaited(_recordPages(_currentPage));
  }

  /// A página mudou: recomeça a contagem da página visível.
  void _resetDwell() {
    _dwellElapsed = Duration.zero;
    _countedThisPage = false;
    _dwellProgress.value = 0;
    _lastTick = DateTime.now();
    _pageShownAt = DateTime.now();
  }

  @override
  void dispose() {
    _disposing = true;
    _flushDwell();
    WidgetsBinding.instance.removeObserver(this);
    _dwellTimer?.cancel();
    _secondTimer?.cancel();
    _dwellProgress.dispose();
    unawaited(_dao.setLastPage(widget.book.id, _currentPage));
    final session = _sessionId;
    if (session != null) {
      unawaited(
        _dao.endSession(
          session,
          endPage: _currentPage,
          activeSeconds: _activeSeconds,
        ),
      );
    }
    unawaited(DeviceStorage.setKeepScreenOn(false));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _flushDwell();
    _lifecycle = state;
    _lastTick = DateTime.now();
    if (state == AppLifecycleState.resumed) {
      // Tempo em segundo plano não conta como leitura.
      _pageShownAt = DateTime.now();
      _startSecondTimer();
    } else {
      _secondTimer?.cancel();
    }
  }

  void _startSecondTimer() {
    _secondTimer?.cancel();
    if (_lifecycle != AppLifecycleState.resumed) return;
    _secondTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_lifecycle == AppLifecycleState.resumed) {
        _activeSeconds++;
      }
    });
  }

  Future<void> _recordPages(int page) async {
    if (!mounted) return;
    final pages = <int>{page};
    if (_pageMode == 'spread' && _pageCount > 1) {
      if (page == 1) {
        // Capa sozinha no spread.
      } else if (page.isEven) {
        if (page + 1 <= _pageCount) pages.add(page + 1);
      } else {
        pages.add(page - 1);
      }
    }

    var justCompleted = false;
    try {
      for (final p in pages) {
        final outcome = await _dao.recordPageRead(widget.book.id, p);
        justCompleted = justCompleted || outcome.justCompleted;
      }
    } catch (error) {
      debugPrint('Falha ao contar a página: $error');
      return;
    }

    await _syncFocusProgress();

    if (justCompleted && !_completionShown && mounted && !_disposing) {
      _completionShown = true;
      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Você terminou “${widget.book.title}”.'),
          action: SnackBarAction(
            label: 'Ver livro',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      );
    }
  }

  /// Avisa o serviço de foco para liberar os apps quando a meta fecha.
  Future<void> _syncFocusProgress() async {
    try {
      final goal = await _dao.dailyGoal();
      final read = await _dao.pagesReadOn(DateTime.now());
      final met = read >= goal;
      // Só comemora na virada: abrir o leitor com a meta já batida não conta.
      if (_goalWasMet == false && met) CapiController.instance.celebrate();
      _goalWasMet = met;
      await FocusBridge.updateRemaining(goal - read);
    } catch (_) {
      // Sem canal nativo ou serviço parado: a leitura segue normalmente.
    }
  }

  void _onPageChanged(int? page) {
    if (page == null || page == _currentPage) return;
    // Fecha a contagem da página que estava visível antes de trocar.
    _flushDwell();
    setState(() => _currentPage = page.clamp(1, _pageCount));
    unawaited(_dao.setLastPage(widget.book.id, _currentPage));
    _resetDwell();
  }

  void _onViewerReady(PdfDocument document, PdfViewerController controller) {
    _pageCount = document.pages.length;
    if (_pageCount <= 0) return;
    final target = _currentPage.clamp(1, _pageCount);
    if (target > 1) {
      unawaited(
        controller.goToPage(pageNumber: target, duration: Duration.zero),
      );
    }
    _resetDwell();
  }

  bool _onGeneralTap(
    BuildContext context,
    PdfViewerController controller,
    PdfViewerGeneralTapHandlerDetails details,
  ) {
    if (details.type != PdfViewerGeneralTapType.tap) return false;
    if (details.tapOn != PdfViewerPart.background) return false;
    setState(() => _chrome = !_chrome);
    return true;
  }

  Future<void> _jumpTo(int page) async {
    final target = page.clamp(1, _pageCount);
    setState(() => _currentPage = target);
    // Zera a contagem agora; se a animação parar em outra página, o
    // onPageChanged reinicia de novo.
    _resetDwell();
    await _controller.goToPage(pageNumber: target);
    unawaited(_dao.setLastPage(widget.book.id, target));
  }

  Future<void> _toggleMode() async {
    final next = _pageMode == 'spread' ? 'single' : 'spread';
    await _dao.setPageMode(widget.book.id, next);
    if (!mounted) return;
    setState(() => _pageMode = next);
    // No modo spread a página vizinha passa a estar visível: recomeça a
    // contagem para que ela também entre em page_reads.
    _resetDwell();
    await _controller.goToPage(pageNumber: _currentPage);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    if (widget.book.filePath.isEmpty) {
      return _MissingFilePage(title: widget.book.title);
    }

    // O leitor é sempre escuro: força ícones claros na barra do sistema,
    // independente do tema do app.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0xFF1C1512),
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
        systemStatusBarContrastEnforced: false,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: t.readerBg,
        body: Stack(
          children: [
            Positioned.fill(
              child: PdfViewer.file(
                widget.book.filePath,
                controller: _controller,
                initialPageNumber: _currentPage,
                params: PdfViewerParams(
                  backgroundColor: t.readerBg,
                  maxImageBytesCachedOnMemory: 32 * 1024 * 1024,
                  paging: const PdfPaging(),
                  layoutStrategy: _pageMode == 'spread'
                      ? const FacingPagesLayout(fitMode: PdfFitMode.fit)
                      : const SequentialPagesLayout(fitMode: PdfFitMode.fit),
                  onPageChanged: _onPageChanged,
                  onViewerReady: _onViewerReady,
                  onGeneralTap: _onGeneralTap,
                  errorBannerBuilder: (context, error, stack, ref) {
                    return _ReaderError(error: error);
                  },
                ),
              ),
            ),
            _TopBar(
              visible: _chrome,
              title: widget.book.title,
              currentPage: _currentPage,
              pageCount: _pageCount,
              onBack: () => Navigator.of(context).pop(),
              onJump: () => _showJumpDialog(),
              onMenu: _onMenu,
            ),
            _BottomBar(
              visible: _chrome,
              currentPage: _currentPage,
              pageCount: _pageCount,
              pageMode: _pageMode,
              dao: _dao,
              dwell: _dwellProgress,
              onChanged: (value) => setState(() => _currentPage = value),
              onJump: _jumpTo,
              onToggleMode: _toggleMode,
              onContents: _showContents,
            ),
            if (!_started)
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: LinearProgressIndicator(minHeight: 2),
              ),
          ],
        ),
      ),
    );
  }

  void _onMenu(String value) {
    switch (value) {
      case 'contents':
        _showContents();
      case 'mode':
        unawaited(_toggleMode());
      case 'chapter':
        _showAddChapter();
      case 'map':
        _showMap();
    }
  }

  Future<void> _showJumpDialog() async {
    final controller = TextEditingController(text: '$_currentPage');
    final page = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ir para página'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: 'Página (1–$_pageCount)'),
          onSubmitted: (value) {
            final page = int.tryParse(value);
            if (page != null) Navigator.of(dialogContext).pop(page);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final page = int.tryParse(controller.text);
              Navigator.of(dialogContext).pop(page);
            },
            child: const Text('Ir'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (page != null) await _jumpTo(page);
  }

  Future<void> _showContents() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        final t = sheetContext.tokens;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.92,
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
                    'Sumário',
                    style: sheetContext.type.headlineSmall?.copyWith(
                      color: t.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: StreamBuilder<List<Chapter>>(
                      stream: _dao.watchChapters(widget.book.id),
                      builder: (context, snapshot) {
                        final chapters = snapshot.data ?? const <Chapter>[];
                        if (chapters.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Este PDF não trouxe um sumário.',
                                  style: sheetContext.type.bodyMedium?.copyWith(
                                    color: t.inkSoft,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.of(sheetContext).pop();
                                    _showAddChapter();
                                  },
                                  icon: const Icon(
                                    Icons.bookmark_add_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Marcar capítulo aqui'),
                                ),
                              ],
                            ),
                          );
                        }
                        return ListView.separated(
                          controller: scrollController,
                          itemCount: chapters.length,
                          separatorBuilder: (_, _) =>
                              Divider(color: t.line, height: 1),
                          itemBuilder: (context, index) {
                            final chapter = chapters[index];
                            final active = chapter.startPage <= _currentPage;
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                active
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                color: active ? t.accent : t.inkSoft,
                              ),
                              title: Text(
                                chapter.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: sheetContext.type.bodyMedium,
                              ),
                              trailing: Text(
                                'p. ${chapter.startPage}',
                                style: sheetContext.type.bodySmall?.copyWith(
                                  color: t.inkSoft,
                                ),
                              ),
                              onTap: () {
                                Navigator.of(sheetContext).pop();
                                _jumpTo(chapter.startPage);
                              },
                            );
                          },
                        );
                      },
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

  Future<void> _showAddChapter() async {
    final controller = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Marcar capítulo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Começa na página $_currentPage.'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Marcar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.isEmpty) return;
    await _dao.addChapter(widget.book.id, title, _currentPage);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Capítulo “$title” marcado.')));
  }

  Future<void> _showMap() async {
    await showModalBottomSheet<void>(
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
                    'Mapa de páginas',
                    style: sheetContext.type.headlineSmall?.copyWith(
                      color: t.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Toque numa página para pular até ela.',
                    style: sheetContext.type.bodySmall?.copyWith(
                      color: t.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: StreamBuilder<Set<int>>(
                      stream: _dao.watchReadPages(widget.book.id),
                      builder: (context, snapshot) {
                        return SingleChildScrollView(
                          controller: scrollController,
                          child: PageMapGrid(
                            pageCount: _pageCount,
                            readPages: snapshot.data ?? const {},
                            currentPage: _currentPage,
                            onTapPage: (page) {
                              Navigator.of(sheetContext).pop();
                              _jumpTo(page);
                            },
                          ),
                        );
                      },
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

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.visible,
    required this.title,
    required this.currentPage,
    required this.pageCount,
    required this.onBack,
    required this.onJump,
    required this.onMenu,
  });

  final bool visible;
  final String title;
  final int currentPage;
  final int pageCount;
  final VoidCallback onBack;
  final VoidCallback onJump;
  final ValueChanged<String> onMenu;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return AnimatedSlide(
      offset: visible ? Offset.zero : const Offset(0, -1),
      duration: duration,
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: duration,
        child: IgnorePointer(
          ignoring: !visible,
          child: Container(
            color: t.readerBg.withValues(alpha: 0.94),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: onBack,
                      icon: Icon(Icons.arrow_back_rounded, color: t.readerFg),
                      tooltip: 'Voltar',
                    ),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.titleSmall?.copyWith(
                          color: t.readerFg,
                          fontVariations: const [FontVariation('wght', 600)],
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: onJump,
                      style: TextButton.styleFrom(foregroundColor: t.readerFg),
                      child: Text('$currentPage / $pageCount'),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Mais opções de leitura',
                      icon: Icon(Icons.more_vert_rounded, color: t.readerFg),
                      onSelected: onMenu,
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'contents',
                          child: ListTile(
                            leading: Icon(Icons.list_rounded),
                            title: Text('Sumário'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        PopupMenuItem(
                          value: 'map',
                          child: ListTile(
                            leading: Icon(Icons.grid_view_rounded),
                            title: Text('Mapa de páginas'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        PopupMenuItem(
                          value: 'chapter',
                          child: ListTile(
                            leading: Icon(Icons.bookmark_add_outlined),
                            title: Text('Marcar capítulo aqui'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        PopupMenuItem(
                          value: 'mode',
                          child: ListTile(
                            leading: Icon(Icons.auto_stories_outlined),
                            title: Text('Alternar uma/duas páginas'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Anel que mostra quanto falta para a página atual contar como lida.
class _DwellRing extends StatelessWidget {
  const _DwellRing({required this.progress});

  final ValueListenable<double> progress;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ValueListenableBuilder<double>(
      valueListenable: progress,
      builder: (context, value, _) {
        final done = value >= 1;
        return Tooltip(
          message: done ? 'Página contada' : 'Contando esta página…',
          child: SizedBox(
            width: 18,
            height: 18,
            child: done
                ? Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: t.readerFg.withValues(alpha: 0.85),
                  )
                : CircularProgressIndicator(
                    value: value,
                    strokeWidth: 2,
                    backgroundColor: t.readerFg.withValues(alpha: 0.18),
                    color: t.readerFg.withValues(alpha: 0.85),
                  ),
          ),
        );
      },
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.visible,
    required this.currentPage,
    required this.pageCount,
    required this.pageMode,
    required this.dao,
    required this.dwell,
    required this.onChanged,
    required this.onJump,
    required this.onToggleMode,
    required this.onContents,
  });

  final bool visible;
  final int currentPage;
  final int pageCount;
  final String pageMode;
  final LibraryDao dao;
  final ValueListenable<double> dwell;
  final ValueChanged<int> onChanged;
  final Future<void> Function(int page) onJump;
  final Future<void> Function() onToggleMode;
  final Future<void> Function() onContents;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, 1),
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: duration,
          child: IgnorePointer(
            ignoring: !visible,
            child: Container(
              color: t.readerBg.withValues(alpha: 0.94),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: t.accent,
                          inactiveTrackColor: t.readerFg.withValues(alpha: 0.2),
                          thumbColor: t.accent,
                          overlayColor: t.accent.withValues(alpha: 0.18),
                        ),
                        child: Slider(
                          value: currentPage.clamp(1, pageCount).toDouble(),
                          min: 1,
                          max: pageCount.toDouble(),
                          divisions: pageCount > 1 ? pageCount - 1 : null,
                          onChanged: (value) => onChanged(value.round()),
                          onChangeEnd: (value) => onJump(value.round()),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'página $currentPage de $pageCount',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.bodySmall?.copyWith(
                                color: t.readerFg,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _DwellRing(progress: dwell),
                          const SizedBox(width: 6),
                          StreamBuilder<int>(
                            stream: dao.watchPagesReadOn(DateTime.now()),
                            builder: (context, snapshot) {
                              final pages = snapshot.data ?? 0;
                              return StreamBuilder<int>(
                                stream: dao.watchDailyGoal(),
                                builder: (context, goalSnapshot) {
                                  final goal = goalSnapshot.data ?? 20;
                                  return Text(
                                    'hoje · $pages/$goal',
                                    style: context.type.bodySmall?.copyWith(
                                      color: t.readerFg.withValues(alpha: 0.7),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                          const SizedBox(width: 10),
                          IconButton(
                            onPressed: onContents,
                            icon: Icon(
                              Icons.list_rounded,
                              color: t.readerFg,
                              size: 21,
                            ),
                            tooltip: 'Sumário',
                          ),
                          IconButton(
                            onPressed: onToggleMode,
                            icon: Icon(
                              pageMode == 'spread'
                                  ? Icons.crop_portrait_rounded
                                  : Icons.auto_stories_rounded,
                              color: t.readerFg,
                              size: 21,
                            ),
                            tooltip: pageMode == 'spread'
                                ? 'Uma página'
                                : 'Duas páginas',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReaderError extends StatelessWidget {
  const _ReaderError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, color: t.readerFg, size: 34),
            const SizedBox(height: 12),
            Text(
              'Não foi possível abrir este PDF.',
              style: context.type.titleMedium?.copyWith(color: t.readerFg),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              '$error',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodySmall?.copyWith(
                color: t.readerFg.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _MissingFilePage extends StatelessWidget {
  const _MissingFilePage({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.folder_off_outlined, color: t.inkSoft, size: 40),
              const SizedBox(height: 14),
              Text(
                'O arquivo deste livro foi removido.',
                style: context.type.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'O histórico e o mapa de páginas continuam salvos. '
                'Importe o PDF de novo para voltar a ler.',
                style: context.type.bodyMedium?.copyWith(color: t.inkSoft),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Voltar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
