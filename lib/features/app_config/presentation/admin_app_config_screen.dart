import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/network/api_response.dart';
import '../../../core/theme/admin_theme.dart';
import '../../../core/utils/date_format_utils.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/admin_widgets.dart';
import '../data/admin_app_config_repository.dart';
import '../data/models/app_config_models.dart';

class AdminAppConfigScreen extends ConsumerStatefulWidget {
  const AdminAppConfigScreen({super.key});

  @override
  ConsumerState<AdminAppConfigScreen> createState() =>
      _AdminAppConfigScreenState();
}

class _AdminAppConfigScreenState extends ConsumerState<AdminAppConfigScreen> {
  final _versionCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  String? _error;
  AdminAppConfig? _loadedConfig;
  bool _maintenanceMode = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _versionCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await ref.read(adminAppConfigRepositoryProvider).fetchAppConfig();
    if (!mounted) return;
    if (res is AdminSuccess<AdminAppConfig>) {
      _applyConfig(res.value);
      setState(() => _loading = false);
    } else if (res is AdminError<AdminAppConfig>) {
      setState(() {
        _loading = false;
        _error = res.failure is AppFailure
            ? (res.failure as AppFailure).message
            : 'Unable to load app configuration.';
      });
    }
  }

  void _applyConfig(AdminAppConfig config) {
    _loadedConfig = config;
    _versionCtrl.text = config.minimumAppVersion;
    _messageCtrl.text = config.maintenanceMessage ?? '';
    _maintenanceMode = config.maintenanceMode;
  }

  String? get _versionError {
    final text = _versionCtrl.text;
    if (text.trim().isEmpty) return 'Minimum app version is required.';
    return AdminValidators.semver(text);
  }

  bool get _hasChanges {
    final loaded = _loadedConfig;
    if (loaded == null) return false;
    final currentMsg = _messageCtrl.text.trim();
    final loadedMsg = (loaded.maintenanceMessage ?? '').trim();
    return _versionCtrl.text.trim() != loaded.minimumAppVersion.trim() ||
        _maintenanceMode != loaded.maintenanceMode ||
        currentMsg != loadedMsg;
  }

  bool get _canSave =>
      !_saving && _loadedConfig != null && _hasChanges && _versionError == null;

  void _resetChanges() {
    final loaded = _loadedConfig;
    if (loaded == null) return;
    setState(() => _applyConfig(loaded));
  }

  Future<void> _save() async {
    if (!_canSave) return;
    final version = _versionCtrl.text.trim();
    final message = _messageCtrl.text.trim();
    final enablingMaintenance =
        _maintenanceMode && (_loadedConfig?.maintenanceMode != true);

    final confirmMessage = enablingMaintenance
        ? 'WARNING: Enabling maintenance mode immediately blocks EVERY app user '
            'from accessing the VOICE Sadhana mobile app.\n\n'
            'Minimum app version: $version\n'
            'Maintenance mode: ON\n'
            'Message: ${message.isEmpty ? '—' : message}'
        : 'Save the following app configuration?\n\n'
            'Minimum app version: $version\n'
            'Maintenance mode: ${_maintenanceMode ? 'ON' : 'OFF'}\n'
            'Message: ${message.isEmpty ? '—' : message}';

    final confirmed = await showAdminConfirmDialog(
      context: context,
      title: enablingMaintenance
          ? 'Enable Maintenance Mode?'
          : 'Save App Configuration?',
      message: confirmMessage,
      confirmLabel: enablingMaintenance ? 'Enable & Save' : 'Save Changes',
      isDestructive: enablingMaintenance,
    );
    if (!confirmed || !mounted) return;

    setState(() => _saving = true);
    final res = await ref
        .read(adminAppConfigRepositoryProvider)
        .updateAppConfig(
          minimumAppVersion: version,
          maintenanceMode: _maintenanceMode,
          maintenanceMessage: message.isEmpty ? null : message,
        );
    if (!mounted) return;
    setState(() => _saving = false);

    if (res is AdminSuccess<AdminAppConfig>) {
      setState(() => _applyConfig(res.value));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('App configuration saved.')),
      );
    } else if (res is AdminError<AdminAppConfig>) {
      final msg = res.failure is AppFailure
          ? (res.failure as AppFailure).message
          : 'Unable to update app configuration.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (_loading) {
      return const AdminLoadingView(message: 'Loading app configuration…');
    }
    if (_error != null) {
      return AdminErrorView(message: _error!, onRetry: _load);
    }

    final loaded = _loadedConfig;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AdminSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'App Configuration',
                      style: textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Reload configuration',
                    onPressed: _saving ? null : _load,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: AdminSpacing.xs),
              Text(
                'Controls minimum supported mobile app version and global maintenance mode.',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AdminSpacing.lg),
              if (_maintenanceMode) ...[
                Semantics(
                  liveRegion: true,
                  label:
                      'Warning: Maintenance mode is ON and blocks every app user.',
                  child: Container(
                    padding: const EdgeInsets.all(AdminSpacing.md),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: scheme.error),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: scheme.onErrorContainer,
                        ),
                        const SizedBox(width: AdminSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Maintenance Mode Blocks Every App User',
                                style: textTheme.titleSmall?.copyWith(
                                  color: scheme.onErrorContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'While enabled, every devotee, preacher, and IM '
                                'using the mobile app will be blocked on the '
                                'maintenance screen until this is turned off.',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: scheme.onErrorContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AdminSpacing.md),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AdminSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: AdminSpacing.md,
                        runSpacing: AdminSpacing.xs,
                        children: [
                          AdminStatusChip(
                            label: loaded?.maintenanceMode == true
                                ? 'Live: Maintenance ON'
                                : 'Live: Normal Operation',
                            tone: loaded?.maintenanceMode == true
                                ? AdminTone.error
                                : AdminTone.success,
                            icon: loaded?.maintenanceMode == true
                                ? Icons.block_outlined
                                : Icons.check_circle_outline,
                          ),
                          Text(
                            'Last updated: ${AdminDateFormatUtils.formatIstDateTime(loaded?.updatedAt)}',
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            'By: ${loaded?.updatedBy ?? '—'}',
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AdminSpacing.lg),
                      TextField(
                        controller: _versionCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'Minimum App Version *',
                          hintText: 'e.g. 1.2.0',
                          helperText:
                              'Semantic version (MAJOR.MINOR.PATCH). Older apps must update.',
                          errorText: _versionError,
                        ),
                      ),
                      const SizedBox(height: AdminSpacing.md),
                      Semantics(
                        toggled: _maintenanceMode,
                        label: 'Maintenance mode toggle',
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Maintenance Mode'),
                          subtitle: const Text(
                            'Blocks every app user immediately while active.',
                          ),
                          value: _maintenanceMode,
                          onChanged: _saving
                              ? null
                              : (val) => setState(() => _maintenanceMode = val),
                        ),
                      ),
                      const SizedBox(height: AdminSpacing.md),
                      TextField(
                        controller: _messageCtrl,
                        maxLines: 4,
                        minLines: 2,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Maintenance Message (optional)',
                          hintText:
                              'Shown to users on the maintenance screen while active.',
                        ),
                      ),
                      const SizedBox(height: AdminSpacing.lg),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: AdminSpacing.sm,
                        runSpacing: AdminSpacing.sm,
                        children: [
                          OutlinedButton(
                            onPressed:
                                (_saving || !_hasChanges) ? null : _resetChanges,
                            child: const Text('Reset'),
                          ),
                          FilledButton.icon(
                            onPressed: _canSave ? _save : null,
                            style: _maintenanceMode
                                ? FilledButton.styleFrom(
                                    backgroundColor: scheme.error,
                                    foregroundColor: scheme.onError,
                                  )
                                : null,
                            icon: _saving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined),
                            label: const Text('Save Configuration'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
