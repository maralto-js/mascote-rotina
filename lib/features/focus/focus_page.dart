import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/focus_dao.dart';
import '../../core/db/library_dao.dart';
import '../../core/focus/focus_bridge.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/page_glow.dart';
import '../../core/ui/page_header.dart';
import 'focus_apps_page.dart';

class FocusPage extends StatefulWidget {
  const FocusPage({super.key, required this.database});

  final AppDatabase database;

  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> with WidgetsBindingObserver {
  late final FocusDao _focusDao = FocusDao(widget.database);
  late final LibraryDao _libraryDao = LibraryDao(widget.database);

  FocusPermissions _permissions = FocusPermissions.missing;
  FocusStatus _status = FocusStatus.idle;
  List<String> _allowed = const [];
  FocusSession? _session;
  int _goal = 20;
  int _pagesToday = 0;
  bool _loading = true;
  bool _busy = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _syncStatus());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final permissions = await FocusBridge.permissions();
    final status = await FocusBridge.status();
    final goal = await _libraryDao.dailyGoal();
    final pages = await _libraryDao.pagesReadOn(DateTime.now());
    final allowed = await _focusDao.allowedPackages();
    final session = await _focusDao.activeSession();
    if (!mounted) return;

    setState(() {
      _permissions = permissions;
      _status = status;
      _goal = goal;
      _pagesToday = pages;
      _allowed = allowed;
      _session = session;
    });
    await _reconcile();
    if (mounted) setState(() => _loading = false);
  }

  /// Alinha o banco com o serviço: sessão aberta sem serviço é fechada, e
  /// serviço rodando sem sessão ganha uma.
  Future<void> _reconcile() async {
    final status = _status;
    if (status.running) {
      if (_session == null) {
        final created = await _focusDao.startSession(
          goalPages: _goal,
          startPages: _pagesToday,
        );
        if (!mounted) return;
        setState(() => _session = created);
      }
      return;
    }
    final open = _session;
    if (open == null) return;
    final pages = await _libraryDao.pagesReadOn(DateTime.now());
    await _focusDao.finishSession(
      open.id,
      endPages: pages,
      reason: status.remaining <= 0 ? 'goal' : 'manual',
    );
    if (!mounted) return;
    setState(() {
      _session = null;
      _pagesToday = pages;
    });
  }

  Future<void> _syncStatus() async {
    if (!mounted || _loading) return;
    final status = await FocusBridge.status();
    if (!mounted) return;
    final wasRunning = _status.running;
    setState(() => _status = status);
    if (status.running) {
      final pages = await _libraryDao.pagesReadOn(DateTime.now());
      if (!mounted) return;
      setState(() => _pagesToday = pages);
    }
    if (wasRunning != status.running) await _reconcile();
  }

  int get _remaining => (_goal - _pagesToday).clamp(0, _goal < 0 ? 0 : _goal);

  Future<void> _start() async {
    if (_busy) return;
    if (!_permissions.ready) {
      _snack('Conceda as permissões de uso dos apps e sobreposição.');
      return;
    }
    setState(() => _busy = true);
    final pages = await _libraryDao.pagesReadOn(DateTime.now());
    final remaining = (_goal - pages).clamp(0, _goal);
    if (remaining <= 0) {
      if (mounted) setState(() => _busy = false);
      _snack('A meta de hoje já foi cumprida. Os apps estão livres.');
      return;
    }

    try {
      await FocusBridge.start(
        goalPages: _goal,
        remaining: remaining,
        allowed: _allowed,
      );
      final session = await _focusDao.startSession(
        goalPages: _goal,
        startPages: pages,
      );
      final status = await FocusBridge.status();
      if (!mounted) return;
      setState(() {
        _session = session;
        _status = status;
        _pagesToday = pages;
        _busy = false;
      });
    } on FocusException catch (error) {
      final permissions = await FocusBridge.permissions();
      if (!mounted) return;
      setState(() {
        _permissions = permissions;
        _busy = false;
      });
      _snack(error.message);
    }
  }

  Future<void> _stop() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Encerrar sessão?'),
        content: Text(
          'Faltam ${_status.remaining} páginas para a meta. A sessão fica '
          'registrada como incompleta.',
          style: Theme.of(dialogContext).textTheme.bodyMedium
              ?.copyWith(color: context.tokens.inkSoft),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Continuar lendo'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: context.tokens.danger),
            child: const Text('Encerrar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await FocusBridge.stop();
    final pages = await _libraryDao.pagesReadOn(DateTime.now());
    final session = _session;
    if (session != null) {
      await _focusDao.finishSession(
        session.id,
        endPages: pages,
        reason: 'manual',
      );
    }
    final status = await FocusBridge.status();
    if (!mounted) return;
    setState(() {
      _session = null;
      _status = status;
      _pagesToday = pages;
    });
  }

  Future<void> _emergency() async {
    if (_status.emergencyLeftToday <= 0) {
      _snack('Os dois passes de hoje já foram usados.');
      return;
    }
    final wants = await showDialog<bool>(
      context: context,
      builder: (_) => const _EmergencyDialog(),
    );
    if (wants != true) return;
    final granted = await FocusBridge.grantEmergency(5);
    if (!mounted) return;
    _snack(
      granted
          ? 'Cinco minutos liberados. Depois disso o foco volta.'
          : 'Os dois passes de hoje já foram usados.',
    );
    final status = await FocusBridge.status();
    if (mounted) setState(() => _status = status);
  }

  Future<void> _openApps() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FocusAppsPage(database: widget.database),
      ),
    );
    final allowed = await _focusDao.allowedPackages();
    if (mounted) setState(() => _allowed = allowed);
  }

  Future<void> _requestNotifications() async {
    await FocusBridge.requestNotifications();
    final permissions = await FocusBridge.permissions();
    if (mounted) setState(() => _permissions = permissions);
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: PageGlow(tone: PageGlowTone.amber)),
          SafeArea(
          bottom: false,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
                  children: [
                    PageHeader(
                      eyebrow: 'Modo foco',
                      title: 'Foco',
                      subtitle: _status.running
                          ? 'Sessão em andamento. Só o que você liberou fica '
                                'acessível até a meta.'
                          : 'Você decide quando começar. O Capi segura as '
                                'distrações até a meta do dia.',
                      actions: [
                        IconButton(
                          onPressed: _loading ? null : _load,
                          icon: const Icon(Icons.refresh_rounded),
                          tooltip: 'Atualizar permissões',
                          color: t.inkSoft,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  if (_status.running)
                    _ActiveCard(
                      status: _status,
                      session: _session,
                      goal: _goal,
                      emergencyLeft: _status.emergencyLeftToday,
                      busy: _busy,
                      onEmergency: _emergency,
                      onStop: _stop,
                    )
                  else
                    _SetupCard(
                      goal: _goal,
                      pagesToday: _pagesToday,
                      remaining: _remaining,
                      permissions: _permissions,
                      allowedCount: _allowed.length,
                      busy: _busy,
                      onStart: _start,
                      onOpenApps: _openApps,
                      onUsage: () async {
                        await FocusBridge.openUsageAccess();
                      },
                      onOverlay: () async {
                        await FocusBridge.openOverlaySettings();
                      },
                      onNotifications: _requestNotifications,
                      onNotificationSettings: () async {
                        await FocusBridge.openNotificationSettings();
                      },
                      onBattery: () async {
                        await FocusBridge.openBatterySettings();
                      },
                    ),
                  const SizedBox(height: 18),
                  _AllowedCard(count: _allowed.length, onTap: _openApps),
                  const SizedBox(height: 26),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'SESSÕES',
                          style: type.labelSmall?.copyWith(
                            color: t.inkSoft,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _History(database: widget.database, now: DateTime.now()),
                ],
              ),
          ),
        ],
      ),
    );
  }
}

class _SetupCard extends StatelessWidget {
  const _SetupCard({
    required this.goal,
    required this.pagesToday,
    required this.remaining,
    required this.permissions,
    required this.allowedCount,
    required this.busy,
    required this.onStart,
    required this.onOpenApps,
    required this.onUsage,
    required this.onOverlay,
    required this.onNotifications,
    required this.onNotificationSettings,
    required this.onBattery,
  });

  final int goal;
  final int pagesToday;
  final int remaining;
  final FocusPermissions permissions;
  final int allowedCount;
  final bool busy;
  final VoidCallback onStart;
  final VoidCallback onOpenApps;
  final Future<void> Function() onUsage;
  final Future<void> Function() onOverlay;
  final Future<void> Function() onNotifications;
  final Future<void> Function() onNotificationSettings;
  final Future<void> Function() onBattery;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final done = (goal - remaining).clamp(0, goal);
    final met = remaining == 0;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  met ? 'Meta cumprida' : 'Meta de hoje',
                  style: type.titleMedium?.copyWith(color: t.ink),
                ),
              ),
              Text(
                '$done / $goal',
                style: tabular(
                  type.labelLarge?.copyWith(
                    color: met ? t.accent : t.inkSoft,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: goal <= 0 ? 0 : (done / goal).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: t.surfaceAlt,
              color: met ? t.accent : t.amber,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            met
                ? 'Você já leu o suficiente hoje. Nada fica bloqueado.'
                : '$remaining páginas para liberar os apps.',
            style: type.bodySmall?.copyWith(color: t.inkSoft),
          ),
          if (!permissions.ready) ...[
            const SizedBox(height: 18),
            _PermissionRow(
              icon: Icons.query_stats_rounded,
              title: 'Acesso ao uso dos apps',
              subtitle: 'Sem isso o Android não conta qual app está na frente.',
              granted: permissions.usageAccess,
              actionLabel: 'Permitir',
              onAction: onUsage,
            ),
            const SizedBox(height: 10),
            _PermissionRow(
              icon: Icons.layers_outlined,
              title: 'Sobrepor outros apps',
              subtitle: 'É o que deixa a tela de bloqueio aparecer.',
              granted: permissions.overlay,
              actionLabel: 'Permitir',
              onAction: onOverlay,
            ),
          ] else ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(Icons.check_circle_rounded, size: 18, color: t.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Permissões prontas.',
                    style: type.bodySmall?.copyWith(color: t.inkSoft),
                  ),
                ),
              ],
            ),
          ],
          if (!permissions.notifications) ...[
            const SizedBox(height: 10),
            _PermissionRow(
              icon: Icons.notifications_none_rounded,
              title: 'Notificação da sessão',
              subtitle: 'Opcional, mas evita que o sistema mate o serviço.',
              granted: false,
              actionLabel: 'Ativar',
              onAction: onNotifications,
            ),
          ],
          if (!permissions.batteryUnrestricted) ...[
            const SizedBox(height: 10),
            _PermissionRow(
              icon: Icons.battery_saver_outlined,
              title: 'Sem economia de bateria',
              subtitle: 'Opcional; ajuda o foco a sobreviver em segundo plano.',
              granted: false,
              actionLabel: 'Ajustar',
              onAction: onBattery,
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.apps_rounded, size: 18, color: t.accent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  allowedCount == 0
                      ? 'Nenhum app extra liberado'
                      : '$allowedCount ${allowedCount == 1 ? 'app liberado' : 'apps liberados'}',
                  style: type.bodySmall?.copyWith(color: t.inkSoft),
                ),
              ),
              TextButton(onPressed: onOpenApps, child: const Text('Escolher')),
            ],
          ),
          const SizedBox(height: 6),
          if (permissions.ready && !met)
            FilledButton.icon(
              onPressed: busy ? null : onStart,
              icon: busy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: t.onAccent,
                      ),
                    )
                  : const Icon(Icons.center_focus_strong_rounded),
              label: Text(busy ? 'Preparando…' : 'Começar foco'),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: t.line),
              ),
              child: Row(
                children: [
                  Icon(
                    met
                        ? Icons.check_circle_outline_rounded
                        : Icons.lock_outline_rounded,
                    size: 20,
                    color: t.inkSoft,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      met
                          ? 'Meta de hoje cumprida — o foco fica livre.'
                          : 'Falta liberar as permissões acima para começar.',
                      style: type.bodySmall?.copyWith(color: t.inkSoft),
                    ),
                  ),
                ],
              ),
            ),
          if (!permissions.notifications) ...[
            const SizedBox(height: 4),
            TextButton(
              onPressed: onNotificationSettings,
              child: const Text('Abrir ajustes de notificação'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActiveCard extends StatelessWidget {
  const _ActiveCard({
    required this.status,
    required this.session,
    required this.goal,
    required this.emergencyLeft,
    required this.busy,
    required this.onEmergency,
    required this.onStop,
  });

  final FocusStatus status;
  final FocusSession? session;
  final int goal;
  final int emergencyLeft;
  final bool busy;
  final VoidCallback onEmergency;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final elapsed = session == null
        ? Duration.zero
        : DateTime.now().difference(session!.startedAt);

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: t.accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Foco ativo',
                  style: type.titleMedium?.copyWith(color: t.ink),
                ),
              ),
              Text(
                _durationLabel(elapsed),
                style: type.labelMedium?.copyWith(color: t.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            status.remaining == 0
                ? 'Meta cumprida. Apps liberados.'
                : status.remaining == 1
                ? 'Falta 1 página'
                : 'Faltam ${status.remaining} páginas',
            style: type.headlineMedium?.copyWith(color: t.ink),
          ),
          const SizedBox(height: 4),
          Text(
            '${status.donePages} de ${status.goalPages} páginas lidas na sessão.',
            style: type.bodySmall?.copyWith(color: t.inkSoft),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: status.progress,
              minHeight: 8,
              backgroundColor: t.surfaceAlt,
              color: t.accent,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: emergencyLeft <= 0 || busy ? null : onEmergency,
                  icon: const Icon(Icons.timer_outlined, size: 18),
                  label: Text(
                    emergencyLeft <= 0 ? 'Sem passes hoje' : 'Passe de 5 min',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: busy ? null : onStop,
                  child: const Text('Encerrar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AllowedCard extends StatelessWidget {
  const _AllowedCard({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: t.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 20, color: t.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Apps liberados',
                      style: type.titleSmall?.copyWith(color: t.ink),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      count == 0
                          ? 'Só o essencial do sistema'
                          : '$count ${count == 1 ? 'exceção' : 'exceções'} além do essencial',
                      style: type.bodySmall?.copyWith(color: t.inkSoft),
                    ),
                  ],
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

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;
  final String actionLabel;
  final Future<void> Function() onAction;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          granted ? Icons.check_circle_rounded : icon,
          size: 19,
          color: granted ? t.accent : t.amber,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: type.bodyMedium?.copyWith(color: t.ink)),
              const SizedBox(height: 1),
              Text(subtitle, style: type.bodySmall?.copyWith(color: t.inkSoft)),
            ],
          ),
        ),
        if (!granted) TextButton(onPressed: onAction, child: Text(actionLabel)),
      ],
    );
  }
}

class _History extends StatelessWidget {
  const _History({required this.database, required this.now});

  final AppDatabase database;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final dao = FocusDao(database);
    final t = context.tokens;

    return StreamBuilder<List<FocusSession>>(
      stream: dao.watchSessions(),
      builder: (context, snapshot) {
        final sessions = snapshot.data ?? const <FocusSession>[];
        if (sessions.isEmpty) {
          return _Card(
            child: Text(
              'Nenhuma sessão ainda. A primeira começa quando você quiser.',
              style: context.type.bodyMedium?.copyWith(color: t.inkSoft),
            ),
          );
        }
        return Column(
          children: [
            for (final session in sessions.take(12)) ...[
              _HistoryTile(session: session, now: now),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.session, required this.now});

  final FocusSession session;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final ended = session.endedAt;
    final minutes = ended == null
        ? 0
        : ended.difference(session.startedAt).inMinutes;
    final pages = (session.endPages - session.startPages).clamp(0, 9999);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.line),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: session.completed ? t.accentSoft : t.surfaceAlt,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              session.completed
                  ? Icons.check_rounded
                  : Icons.timer_off_outlined,
              size: 20,
              color: session.completed ? t.accent : t.inkSoft,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_dayMonth(session.startedAt)} · '
                  '${_durationLabel(Duration(minutes: minutes))}',
                  style: type.titleSmall?.copyWith(color: t.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  '$pages ${pages == 1 ? 'página' : 'páginas'} · '
                  '${session.completed ? 'meta cumprida' : 'encerrada antes da meta'}',
                  style: type.bodySmall?.copyWith(color: t.inkSoft),
                ),
              ],
            ),
          ),
          if (ended == null)
            Text('aberta', style: type.labelSmall?.copyWith(color: t.amber)),
        ],
      ),
    );
  }
}

class _EmergencyDialog extends StatefulWidget {
  const _EmergencyDialog();

  @override
  State<_EmergencyDialog> createState() => _EmergencyDialogState();
}

class _EmergencyDialogState extends State<_EmergencyDialog> {
  int _seconds = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_seconds <= 1) {
        timer.cancel();
        setState(() => _seconds = 0);
      } else {
        setState(() => _seconds -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AlertDialog(
      title: const Text('Passe de 5 minutos'),
      content: Text(
        _seconds > 0
            ? 'Respire. O passe libera em $_seconds segundos e vale por '
                  '5 minutos.'
            : 'Pronto. O passe vale por 5 minutos.',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: t.inkSoft),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Agora não'),
        ),
        FilledButton(
          onPressed: _seconds > 0
              ? null
              : () => Navigator.of(context).pop(true),
          child: Text(_seconds > 0 ? 'Aguarde ${_seconds}s' : 'Liberar'),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: t.line),
      ),
      child: child,
    );
  }
}

const _months = [
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez',
];

String _dayMonth(DateTime date) => '${date.day} ${_months[date.month - 1]}';

String _durationLabel(Duration duration) {
  final minutes = duration.inMinutes;
  if (minutes < 1) return 'menos de 1 min';
  if (minutes < 60) return '$minutes min';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0 ? '${hours}h' : '${hours}h ${rest}min';
}
