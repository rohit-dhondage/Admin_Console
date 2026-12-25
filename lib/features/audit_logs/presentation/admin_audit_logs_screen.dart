import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/network/api_response.dart';
import '../../../core/theme/admin_theme.dart';
import '../../../core/utils/date_format_utils.dart';
import '../../../core/widgets/admin_widgets.dart';
import '../data/admin_audit_logs_repository.dart';
import '../data/models/audit_log_models.dart';

/// Strictly read-only, append-only admin audit log viewer.
/// No edit, delete, or export-modification controls exist anywhere here.
class AdminAuditLogsScreen extends ConsumerStatefulWidget {
  const AdminAuditLogsScreen({super.key});

  @override
  ConsumerState<AdminAuditLogsScreen> createState() =>
      _AdminAuditLogsScreenState();
}

class _AdminAuditLogsScreenState extends ConsumerState<AdminAuditLogsScreen> {
  final _actorCtrl = TextEditingController();
  final _actionCtrl = TextEditingController();
  final _entityTypeCtrl = TextEditingController();

  bool _loading = true;
  String? _error;
  List<AdminAuditLogItem> _items = const <AdminAuditLogItem>[];
  PaginationMeta _meta = const PaginationMeta(
    page: 0,
    size: 20,
    totalElements: 0,
    totalPages: 1,
  );
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _actorCtrl.dispose();
    _actionCtrl.dispose();
    _entityTypeCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({int? targetPage}) async {
    final nextPage = targetPage ?? _page;
    setState(() {
      _loading = true;
      _error = null;
      _page = nextPage;
    });

    final res = await ref.read(adminAuditLogsRepositoryProvider).fetchAuditLogs(
          actor: _actorCtrl.text,
          action: _actionCtrl.text,
          entityType: _entityTypeCtrl.text,
          page: nextPage,
          size: 20,
        );
    if (!mounted) return;
    if (res is AdminSuccess<List<AdminAuditLogItem>>) {
      setState(() {
        _loading = false;
        _items = res.value;
        _meta = res.meta ??
            PaginationMeta(
              page: nextPage,
              size: 20,
              totalElements: res.value.length,
              totalPages: 1,
            );
      });
    } else if (res is AdminError<List<AdminAuditLogItem>>) {
      setState(() {
        _loading = false;
        _error = res.failure is AppFailure
            ? (res.failure as AppFailure).message
            : 'Unable to load audit logs.';
      });
    }
  }

  void _clearFilters() {
    _actorCtrl.clear();
    _actionCtrl.clear();
    _entityTypeCtrl.clear();
    _load(targetPage: 0);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(AdminSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Audit Log', style: textTheme.headlineSmall),
                    const SizedBox(height: 2),
                    Text(
                      'Read-only, append-only record of privileged developer actions.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const AdminStatusChip(
                label: 'Read-Only',
                tone: AdminTone.info,
                icon: Icons.lock_outline,
              ),
              const SizedBox(width: AdminSpacing.xs),
              IconButton(
                tooltip: 'Refresh audit log',
                onPressed: _loading ? null : () => _load(),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: AdminSpacing.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AdminSpacing.md),
              child: Wrap(
                spacing: AdminSpacing.sm,
                runSpacing: AdminSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 200,
                    child: TextField(
                      controller: _actorCtrl,
                      onSubmitted: (_) => _load(targetPage: 0),
                      decoration: const InputDecoration(
                        labelText: 'Actor',
                        hintText: 'e.g. dev@admin.local',
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 200,
                    child: TextField(
                      controller: _actionCtrl,
                      onSubmitted: (_) => _load(targetPage: 0),
                      decoration: const InputDecoration(
                        labelText: 'Action',
                        hintText: 'e.g. OVERRIDE_DECISION',
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 200,
                    child: TextField(
                      controller: _entityTypeCtrl,
                      onSubmitted: (_) => _load(targetPage: 0),
                      decoration: const InputDecoration(
                        labelText: 'Entity Type',
                        hintText: 'e.g. CENTRE',
                        isDense: true,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _loading ? null : () => _load(targetPage: 0),
                    icon: const Icon(Icons.filter_list),
                    label: const Text('Apply Filters'),
                  ),
                  OutlinedButton(
                    onPressed: _loading ? null : _clearFilters,
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AdminSpacing.md),
          Expanded(
            child: _buildBody(),
          ),
          const SizedBox(height: AdminSpacing.sm),
          AdminPaginationBar(
            page: _meta.page,
            totalPages: _meta.totalPages,
            totalElements: _meta.totalElements,
            onPageChanged: (next) => _load(targetPage: next),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const AdminLoadingView(message: 'Loading audit logs…');
    }
    if (_error != null) {
      return AdminErrorView(message: _error!, onRetry: () => _load());
    }
    if (_items.isEmpty) {
      return const AdminEmptyView(
        title: 'No audit entries found',
        message: 'Try clearing or widening the filters above.',
        icon: Icons.history_outlined,
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Semantics(
            label: 'Read-only admin audit log table',
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Timestamp (IST)')),
                DataColumn(label: Text('Actor')),
                DataColumn(label: Text('Action')),
                DataColumn(label: Text('Entity')),
                DataColumn(label: Text('Flag')),
                DataColumn(label: Text('Reason / Summary')),
              ],
              rows: [
                for (final item in _items)
                  DataRow(
                    cells: [
                      DataCell(
                        Text(
                          AdminDateFormatUtils.formatIstDateTime(item.timestamp),
                        ),
                      ),
                      DataCell(Text(item.actor ?? '—')),
                      DataCell(Text(item.action ?? '—')),
                      DataCell(
                        Text(
                          item.entityType == null && item.entityId == null
                              ? '—'
                              : '${item.entityType ?? '—'} · ${item.entityId ?? '—'}',
                        ),
                      ),
                      DataCell(
                        item.emergency == true
                            ? const AdminStatusChip(
                                label: 'Emergency',
                                tone: AdminTone.error,
                                icon: Icons.warning_amber_rounded,
                              )
                            : const Text('—'),
                      ),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 360),
                          child: Text(
                            item.reason ?? item.summary ?? '—',
                            overflow: TextOverflow.ellipsis,
                            maxLines: 2,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
