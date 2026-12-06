import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/focus/focus_bridge.dart';
import '../../core/theme/app_theme.dart';
import 'focus_page.dart';

/// Convite ao modo foco na home: mostra a sessão viva ou abre a configuração.
class FocusHomeCard extends StatefulWidget {
  const FocusHomeCard({super.key, required this.database});

  final AppDatabase database;

  @override
  State<FocusHomeCard> createState() => _FocusHomeCardState();
}

class _FocusHomeCardState extends State<FocusHomeCard> {
  FocusStatus _status = FocusStatus.idle;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final status = await FocusBridge.status();
    if (!mounted) return;
    if (status.running != _status.running ||
        status.remaining != _status.remaining) {
      setState(() => _status = status);
    }
  }

  void _open() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FocusPage(database: widget.database),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final running = _status.running;

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Material(
        color: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: running ? t.accent : t.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _open,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: running ? t.accentSoft : t.surfaceAlt,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        Icons.center_focus_strong_rounded,
                        size: 21,
                        color: running ? t.accent : t.inkSoft,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            running ? 'Foco ativo' : 'Modo foco',
                            style: type.titleSmall?.copyWith(color: t.ink),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            running
                                ? _status.remaining == 1
                                      ? 'falta 1 página para liberar'
                                      : 'faltam ${_status.remaining} páginas para liberar'
                                : 'leia a meta do dia sem as distrações',
                            style: type.bodySmall?.copyWith(color: t.inkSoft),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: t.inkSoft),
                  ],
                ),
                if (running) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: _status.progress,
                      minHeight: 5,
                      backgroundColor: t.surfaceAlt,
                      color: t.accent,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
