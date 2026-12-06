import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/db/app_database.dart';
import '../../core/db/focus_dao.dart';
import '../../core/focus/focus_bridge.dart';
import '../../core/theme/app_theme.dart';

/// Escolhe quais apps continuam liberados durante uma sessão de foco.
class FocusAppsPage extends StatefulWidget {
  const FocusAppsPage({super.key, required this.database});

  final AppDatabase database;

  @override
  State<FocusAppsPage> createState() => _FocusAppsPageState();
}

class _FocusAppsPageState extends State<FocusAppsPage> {
  late final FocusDao _dao = FocusDao(widget.database);
  final TextEditingController _search = TextEditingController();

  List<FocusApp> _apps = const [];
  Set<String> _selected = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final apps = await FocusBridge.installedApps();
    final allowed = await _dao.allowedPackages();
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _selected = allowed.toSet();
      _loading = false;
    });
  }

  Future<void> _toggle(FocusApp app) async {
    final next = Set<String>.from(_selected);
    if (!next.remove(app.packageName)) next.add(app.packageName);
    setState(() => _selected = next);
    await _dao.setAllowedPackages(next.toList());
    await FocusBridge.setAllowed(next.toList());
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final query = _search.text.trim().toLowerCase();
    final visible = _apps.where((app) {
      if (query.isEmpty) return true;
      return app.label.toLowerCase().contains(query) ||
          app.packageName.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Voltar',
        ),
        title: Text('Apps liberados', style: type.titleMedium),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${_selected.length}',
                style: type.labelLarge?.copyWith(color: t.accent),
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Telefone, Mensagens, Relógio, Configurações e este app '
                        'ficam sempre liberados. Marque aqui o resto que precisa '
                        'continuar acessível durante a leitura.',
                        style: type.bodyMedium?.copyWith(color: t.inkSoft),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _search,
                        textInputAction: TextInputAction.search,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Buscar app',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () {
                                    _search.clear();
                                    setState(() {});
                                  },
                                  icon: const Icon(Icons.close_rounded),
                                  tooltip: 'Limpar',
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: visible.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _apps.isEmpty
                                  ? 'Não foi possível listar os apps deste '
                                        'aparelho.'
                                  : 'Nenhum app com esse nome.',
                              textAlign: TextAlign.center,
                              style: type.bodyMedium?.copyWith(
                                color: t.inkSoft,
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                          itemCount: visible.length,
                          itemBuilder: (context, index) {
                            final app = visible[index];
                            return CheckboxListTile(
                              value: _selected.contains(app.packageName),
                              onChanged: (_) => _toggle(app),
                              title: Text(
                                app.label,
                                style: type.bodyLarge?.copyWith(color: t.ink),
                              ),
                              subtitle: Text(
                                app.packageName,
                                style: type.bodySmall?.copyWith(
                                  color: t.inkSoft,
                                ),
                              ),
                              controlAffinity: ListTileControlAffinity.leading,
                              activeColor: t.accent,
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
