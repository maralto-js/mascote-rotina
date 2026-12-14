import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/backup/backup_service.dart';
import '../../core/db/app_database.dart';
import '../../core/db/library_dao.dart';
import '../../core/db/task_dao.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../mascot/capi_mood.dart';

/// Ajustes do app, com o backup do banco em primeiro lugar.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.database});

  final AppDatabase database;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  BackupInfo _info = BackupInfo.empty;
  bool _notifications = false;
  bool _summary = true;
  bool _early = true;
  bool _capi = true;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final info = await BackupService.info();
    final notifications = await NotificationService.instance.areEnabled();
    final library = LibraryDao(widget.database);
    final summary = await library.summaryEnabled();
    final early = await library.earlyRemindersEnabled();
    final capi = await library.reactionsEnabled();
    if (!mounted) return;
    setState(() {
      _info = info;
      _notifications = notifications;
      _summary = summary;
      _early = early;
      _capi = capi;
      _loading = false;
    });
  }

  Future<void> _setCapi(bool enabled) async {
    await LibraryDao(widget.database).setReactionsEnabled(enabled);
    CapiController.instance.playful = enabled;
    if (!mounted) return;
    setState(() => _capi = enabled);
    _snack(enabled ? 'Capi reage de novo.' : 'Capi em repouso.');
  }

  Future<void> _setSummary(bool enabled) async {
    await LibraryDao(widget.database).setSummaryEnabled(enabled);
    if (!mounted) return;
    setState(() => _summary = enabled);
    if (enabled) {
      await NotificationService.instance.refreshSummary(widget.database);
    } else {
      await NotificationService.instance.cancelSummary();
    }
    _snack(enabled ? 'Resumo do dia ligado.' : 'Resumo do dia desligado.');
  }

  Future<void> _setEarly(bool enabled) async {
    await LibraryDao(widget.database).setEarlyRemindersEnabled(enabled);
    await NotificationService.instance.setEarlyReminders(
      enabled,
      TaskDao(widget.database),
    );
    if (!mounted) return;
    setState(() => _early = enabled);
    _snack(
      enabled
          ? 'Avisos 1 h e 30 min antes ligados.'
          : 'Só o aviso no horário exato.',
    );
  }

  Future<void> _allowNotifications() async {
    final granted = await NotificationService.instance.ensurePermission();
    if (!mounted) return;
    setState(() => _notifications = granted);
    _snack(
      granted
          ? 'Pronto: os lembretes podem aparecer.'
          : 'Sem permissão, os lembretes não aparecem. Dá para liberar nos '
                'ajustes do Android.',
    );
  }

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final name = await BackupService.export(widget.database);
      if (!mounted) return;
      _snack(
        name == null ? 'Exportação cancelada.' : 'Backup salvo como $name.',
      );
    } on BackupException catch (error) {
      _snack(error.message);
    } catch (_) {
      _snack('Não foi possível exportar o backup agora.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load();
      }
    }
  }

  Future<void> _import() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picked = await BackupService.pickImport();
      if (!mounted) return;
      if (picked == null) {
        _snack('Importação cancelada.');
        return;
      }
      final confirmed = await _confirmImport(picked);
      if (confirmed != true || !mounted) return;
      await BackupService.applyImport(widget.database, picked);
      // Em caso de sucesso o app reinicia sozinho.
    } on BackupException catch (error) {
      _snack(error.message);
    } catch (_) {
      _snack('Não foi possível importar esse backup.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    if (_busy || _info.preImportAt == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Voltar ao banco anterior?'),
        content: Text(
          'O app volta a ficar como estava em '
          '${_dateTime(_info.preImportAt!)}, antes da última importação. '
          'O banco atual é descartado.',
          style: Theme.of(dialogContext).textTheme.bodyMedium
              ?.copyWith(color: context.tokens.inkSoft),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: context.tokens.danger),
            child: const Text('Voltar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await BackupService.restorePreImport();
      // O app reinicia sozinho.
    } on BackupException catch (error) {
      _snack(error.message);
    } catch (_) {
      _snack('Não foi possível voltar ao banco anterior.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool?> _confirmImport(PickedBackup picked) async {
    final t = context.tokens;
    final first = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Importar backup?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${picked.displayName ?? 'Backup'} · '
              '${formatBytes(picked.bytes)} · banco v${picked.schemaVersion}',
              style: Theme.of(dialogContext).textTheme.bodyMedium
                  ?.copyWith(color: context.tokens.inkSoft),
            ),
            const SizedBox(height: 12),
            Text(
              'Isto substitui tudo que está no app: tarefas, projetos, '
              'leituras e sessões de foco. O banco atual fica guardado como '
              'cópia de segurança.',
              style: Theme.of(dialogContext).textTheme.bodyMedium
                  ?.copyWith(color: context.tokens.inkSoft),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (first != true || !mounted) return false;

    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Substituir agora?'),
        content: Text(
          'O app fecha e abre de novo para carregar o backup.',
          style: Theme.of(dialogContext).textTheme.bodyMedium
              ?.copyWith(color: t.inkSoft),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Agora não'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: t.danger),
            child: const Text('Substituir'),
          ),
        ],
      ),
    );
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
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Voltar',
        ),
        title: Text('Ajustes', style: type.titleMedium),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: [
                Text(
                  'Seus dados ficam só neste aparelho. O backup é um arquivo '
                  'do banco — os PDFs continuam onde já estão.',
                  style: type.bodyMedium?.copyWith(color: t.inkSoft),
                ),
                const SizedBox(height: 18),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            size: 20,
                            color: t.accent,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'Backup dos dados',
                              style: type.titleSmall?.copyWith(color: t.ink),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _info.lastExportAt == null
                            ? 'Nenhum backup feito neste aparelho.'
                            : 'Último backup: ${_dateTime(_info.lastExportAt!)}.',
                        style: type.bodySmall?.copyWith(color: t.inkSoft),
                      ),
                      if (_info.preImportAt != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Cópia anterior à importação: '
                          '${_dateTime(_info.preImportAt!)} · '
                          '${formatBytes(_info.preImportBytes)}.',
                          style: type.bodySmall?.copyWith(color: t.inkSoft),
                        ),
                      ],
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: _busy ? null : _export,
                        icon: _busy
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: t.onAccent,
                                ),
                              )
                            : const Icon(Icons.save_alt_rounded),
                        label: const Text('Exportar backup'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _import,
                        icon: const Icon(Icons.restore_rounded),
                        label: const Text('Importar backup'),
                      ),
                      if (_info.preImportAt != null) ...[
                        const SizedBox(height: 4),
                        TextButton.icon(
                          onPressed: _busy ? null : _restore,
                          icon: const Icon(Icons.undo_rounded, size: 18),
                          label: const Text('Voltar ao banco anterior'),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        'O arquivo sai com data no nome, para não sobrescrever '
                        'o anterior. Dá para salvar no Drive pelo seletor.',
                        style: type.bodySmall?.copyWith(color: t.inkSoft),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.notifications_none_rounded,
                            size: 20,
                            color: t.accent,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'Lembretes',
                              style: type.titleSmall?.copyWith(color: t.ink),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Dia 1 de cada mês, às 10h: um aviso para salvar o '
                        'backup. As tarefas com data e hora também avisam.',
                        style: type.bodySmall?.copyWith(color: t.inkSoft),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _notifications
                            ? 'Notificações liberadas.'
                            : 'Notificações bloqueadas — os lembretes não '
                                  'aparecem.',
                        style: type.bodySmall?.copyWith(
                          color: _notifications ? t.inkSoft : t.danger,
                        ),
                      ),
                      if (!_notifications) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _allowNotifications,
                          icon: const Icon(Icons.notifications_active_outlined),
                          label: const Text('Permitir notificações'),
                        ),
                      ],
                      const SizedBox(height: 4),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _summary,
                        onChanged: _notifications ? _setSummary : null,
                        title: Text(
                          'Resumo do dia',
                          style: type.bodyMedium?.copyWith(color: t.ink),
                        ),
                        subtitle: Text(
                          'Uma notificação fixa com as tarefas de hoje e a meta '
                          'de leitura. Atualiza ao concluir e ao ler.',
                          style: type.bodySmall?.copyWith(color: t.inkSoft),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _early,
                        onChanged: _notifications ? _setEarly : null,
                        title: Text(
                          'Avisar antes',
                          style: type.bodyMedium?.copyWith(color: t.ink),
                        ),
                        subtitle: Text(
                          'Além do aviso na hora, um lembrete 1 hora e outro '
                          '30 minutos antes do horário da tarefa.',
                          style: type.bodySmall?.copyWith(color: t.inkSoft),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.pets_rounded, size: 20, color: t.accent),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'Capi',
                              style: type.titleSmall?.copyWith(color: t.ink),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Ele comemora tarefa concluída, pensa ao criar, '
                        'festeja a meta de leitura e cochila depois de um '
                        'tempo parado. Toque e segure para fazer carinho.',
                        style: type.bodySmall?.copyWith(color: t.inkSoft),
                      ),
                      const SizedBox(height: 4),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _capi,
                        onChanged: _setCapi,
                        title: Text(
                          'Capi reage',
                          style: type.bodyMedium?.copyWith(color: t.ink),
                        ),
                        subtitle: Text(
                          'Desligado, ele fica em repouso: continua '
                          'respirando, mas não muda de humor.',
                          style: type.bodySmall?.copyWith(color: t.inkSoft),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sobre',
                        style: type.titleSmall?.copyWith(color: t.ink),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _versionLabel(),
                        style: type.bodySmall?.copyWith(color: t.inkSoft),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tudo local: sem conta, sem nuvem e sem assinatura.',
                        style: type.bodySmall?.copyWith(color: t.inkSoft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  String _versionLabel() {
    final version = _info.appVersion ?? '—';
    final schema = _info.schemaVersion > 0 ? _info.schemaVersion : '—';
    return 'Versão $version · banco v$schema';
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(20),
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

String _dateTime(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.day} ${_months[date.month - 1]} ${date.year}, '
      '${two(date.hour)}:${two(date.minute)}';
}
