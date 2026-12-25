import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/network/api_response.dart';
import '../../../core/theme/admin_theme.dart';
import '../../../core/utils/date_format_utils.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/admin_widgets.dart';
import '../data/admin_requests_repository.dart';
import '../data/models/request_models.dart';

/// Opens the mandatory override decision dialog (`reason >= 10`, Emergency
/// switch with audit/notification explanation, and confirmation dialog).
Future<({String decision, String reason, bool emergency})?>
    showAdminOverrideDecisionDialog({
  required BuildContext context,
  required AdminRequestItem item,
}) {
  return showDialog<({String decision, String reason, bool emergency})>(
    context: context,
    builder: (_) => _AdminOverrideDecisionDialog(item: item),
  );
}

class _AdminOverrideDecisionDialog extends StatefulWidget {
  const _AdminOverrideDecisionDialog({required this.item});

  final AdminRequestItem item;

  @override
  State<_AdminOverrideDecisionDialog> createState() =>
      _AdminOverrideDecisionDialogState();
}

class _AdminOverrideDecisionDialogState
    extends State<_AdminOverrideDecisionDialog> {
  final _reasonController = TextEditingController();
  String _decision = 'APPROVE';
  bool _emergency = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  bool get _valid =>
      AdminValidators.isValidOverrideReason(_reasonController.text);

  Future<void> _submit() async {
    if (!_valid) return;
    final confirmed = await showAdminConfirmDialog(
      context: context,
      title: 'Confirm Override Decision',
      message:
          '${_decision == 'APPROVE' ? 'Approve' : 'Reject'} ${widget.item.readableType}'
          '${widget.item.requesterName != null ? ' for ${widget.item.requesterName}' : ''}?'
          '${_emergency ? '\n\nEmergency override is audited and notifies bypassed approvers.' : ''}',
      confirmLabel: _decision == 'APPROVE' ? 'Confirm Approve' : 'Confirm Reject',
      isDestructive: _decision == 'REJECT' || _emergency,
    );
    if (!confirmed || !mounted) return;
    Navigator.of(context).pop((
      decision: _decision,
      reason: _reasonController.text.trim(),
      emergency: _emergency,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text('Override Decision — ${widget.item.readableType}'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'APPROVE', label: Text('Approve')),
                  ButtonSegment(value: 'REJECT', label: Text('Reject')),
                ],
                selected: {_decision},
                onSelectionChanged: (s) =>
                    setState(() => _decision = s.first),
              ),
              const SizedBox(height: AdminSpacing.md),
              AdminReasonField(
                controller: _reasonController,
                minLength: AdminValidators.minOverrideReasonLength,
                label: 'Override Reason',
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AdminSpacing.sm),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Emergency override'),
                subtitle: Text(
                  'Audited in the append-only log and notifies bypassed approvers.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _emergency
                            ? scheme.error
                            : scheme.onSurfaceVariant,
                      ),
                ),
                value: _emergency,
                onChanged: (v) => setState(() => _emergency = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _valid ? _submit : null,
          child: const Text('Submit Decision'),
        ),
      ],
    );
  }
}

class AdminRequestsScreen extends ConsumerStatefulWidget {
  const AdminRequestsScreen({
    super.key,
    this.initialType,
    this.initialStatus,
  });

  final String? initialType;
  final String? initialStatus;

  @override
  ConsumerState<AdminRequestsScreen> createState() =>
      _AdminRequestsScreenState();
}

class _AdminRequestsScreenState extends ConsumerState<AdminRequestsScreen> {
  String? _type;
  String? _status;
  final _centreCtrl = TextEditingController();
  final _olderThanCtrl = TextEditingController();
  int _page = 0;
  PaginationMeta? _meta;
  List<AdminRequestItem> _items = const <AdminRequestItem>[];
  AdminRequestItem? _selected;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _status = widget.initialStatus;
    Future<void>.microtask(_load);
  }

  @override
  void dispose() {
    _centreCtrl.dispose();
    _olderThanCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final older = int.tryParse(_olderThanCtrl.text.trim());
    final res = await ref.read(adminRequestsRepositoryProvider).fetchRequests(
          type: _type,
          status: _status,
          centreId: _centreCtrl.text.trim().isEmpty
              ? null
              : _centreCtrl.text.trim(),
          olderThanDays: older,
          page: _page,
          size: 20,
        );
    if (!mounted) return;
    setState(() {
      _loading = false;
      switch (res) {
        case AdminSuccess(:final value, :final meta):
          _items = value;
          _meta = meta;
        case AdminError(:final failure):
          _error = failure is AppFailure ? failure.message : 'Unable to load requests.';
      }
    });
  }

  Future<void> _openDetail(AdminRequestItem item) async {
    final res = await ref
        .read(adminRequestsRepositoryProvider)
        .fetchRequestDetail(type: item.type, id: item.id);
    if (!mounted) return;
    if (res is AdminSuccess<AdminRequestItem>) {
      setState(() => _selected = res.value);
    } else if (res is AdminError<AdminRequestItem>) {
      final msg = res.failure is AppFailure
          ? (res.failure as AppFailure).message
          : 'Unable to load detail.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _decide(AdminRequestItem item) async {
    final payload = await showAdminOverrideDecisionDialog(
      context: context,
      item: item,
    );
    if (payload == null || !mounted) return;
    final res = await ref.read(adminRequestsRepositoryProvider).decideRequest(
          type: item.type,
          id: item.id,
          decision: payload.decision,
          reason: payload.reason,
          emergency: payload.emergency,
        );
    if (!mounted) return;
    switch (res) {
      case AdminSuccess(:final value):
        setState(() => _selected = value);
        await _load();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Decision recorded: ${value.status}.')),
        );
      case AdminError(:final failure):
        final err = failure is AppFailure
            ? failure
            : const AppFailure(message: 'Decision failed.');
        if (err.isConflict) {
          await _openDetail(item);
          await _load();
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AdminSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Workflow Requests & Override Queue',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              IconButton(
                tooltip: 'Refresh requests',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: AdminSpacing.sm),
          Wrap(
            spacing: AdminSpacing.sm,
            runSpacing: AdminSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 240,
                child: DropdownButtonFormField<String?>(
                  initialValue: _type,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All types')),
                    for (final t in kAdminRequestTypes)
                      DropdownMenuItem(
                        value: t,
                        child: Text(
                          t.replaceAll('_', ' '),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _type = v;
                      _page = 0;
                    });
                    _load();
                  },
                ),
              ),
              SizedBox(
                width: 160,
                child: DropdownButtonFormField<String?>(
                  initialValue: _status,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All statuses')),
                    DropdownMenuItem(value: 'PENDING', child: Text('Pending')),
                    DropdownMenuItem(value: 'APPROVED', child: Text('Approved')),
                    DropdownMenuItem(value: 'REJECTED', child: Text('Rejected')),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _status = v;
                      _page = 0;
                    });
                    _load();
                  },
                ),
              ),
              SizedBox(
                width: 180,
                child: TextField(
                  controller: _centreCtrl,
                  decoration: const InputDecoration(labelText: 'Centre ID'),
                  onSubmitted: (_) {
                    _page = 0;
                    _load();
                  },
                ),
              ),
              SizedBox(
                width: 150,
                child: TextField(
                  controller: _olderThanCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Older than (d)'),
                  onSubmitted: (_) {
                    _page = 0;
                    _load();
                  },
                ),
              ),
              FilledButton.icon(
                onPressed: () {
                  _page = 0;
                  _load();
                },
                icon: const Icon(Icons.filter_list),
                label: const Text('Apply'),
              ),
            ],
          ),
          const SizedBox(height: AdminSpacing.md),
          Expanded(
            child: _loading
                ? const AdminLoadingView(message: 'Loading requests…')
                : _error != null
                    ? AdminErrorView(message: _error!, onRetry: _load)
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 3,
                            child: _items.isEmpty
                                ? const Card(
                                    child: AdminEmptyView(
                                      title: 'No matching requests',
                                    ),
                                  )
                                : Card(
                                    child: Column(
                                      children: [
                                        Expanded(
                                          child: SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            child: SingleChildScrollView(
                                              child: Semantics(
                                                label: 'Workflow requests table',
                                                child: DataTable(
                                                columns: const [
                                                  DataColumn(label: Text('Type')),
                                                  DataColumn(label: Text('Requester')),
                                                  DataColumn(label: Text('Centre')),
                                                  DataColumn(label: Text('Age (d)')),
                                                  DataColumn(label: Text('Status')),
                                                  DataColumn(label: Text('Action')),
                                                ],
                                                rows: [
                                                  for (final r in _items)
                                                    DataRow(
                                                      selected: _selected?.id == r.id,
                                                      cells: [
                                                        DataCell(Text(r.readableType)),
                                                        DataCell(Text(r.requesterName ?? '—')),
                                                        DataCell(Text(r.centreName ?? '—')),
                                                        DataCell(Text(r.ageDays == null ? '—' : '${r.ageDays}')),
                                                        DataCell(
                                                          AdminStatusChip(
                                                            label: r.status,
                                                            tone: r.isPending
                                                                ? AdminTone.warning
                                                                : (r.status == 'APPROVED'
                                                                    ? AdminTone.success
                                                                    : AdminTone.error),
                                                          ),
                                                        ),
                                                        DataCell(
                                                          TextButton(
                                                            onPressed: () => _openDetail(r),
                                                            child: const Text('Inspect'),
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
                                        if (_meta != null)
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AdminSpacing.md,
                                              vertical: AdminSpacing.xs,
                                            ),
                                            child: AdminPaginationBar(
                                              page: _meta!.page,
                                              totalPages: _meta!.totalPages,
                                              totalElements: _meta!.totalElements,
                                              onPageChanged: (p) {
                                                setState(() => _page = p);
                                                _load();
                                              },
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                          ),
                          if (_selected != null) ...[
                            const SizedBox(width: AdminSpacing.md),
                            Expanded(
                              flex: 2,
                              child: _RequestDetailPanel(
                                item: _selected!,
                                onClose: () => setState(() => _selected = null),
                                onDecide: () => _decide(_selected!),
                              ),
                            ),
                          ],
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}

class _RequestDetailPanel extends StatelessWidget {
  const _RequestDetailPanel({
    required this.item,
    required this.onClose,
    required this.onDecide,
  });

  final AdminRequestItem item;
  final VoidCallback onClose;
  final VoidCallback onDecide;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AdminSpacing.md),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.readableType,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close details',
                    onPressed: onClose,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text('ID: ${item.id}', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: AdminSpacing.sm),
              Text('Requester: ${item.requesterName ?? '—'}'),
              Text('Centre: ${item.centreName ?? '—'}'),
              Text('Status: ${item.status}'),
              Text('Age: ${item.ageDays == null ? '—' : '${item.ageDays} days'}'),
              Text('Created: ${AdminDateFormatUtils.formatIstDateTime(item.createdAt)}'),
              if (item.summary != null) ...[
                const SizedBox(height: AdminSpacing.sm),
                Text(item.summary!),
              ],
              const SizedBox(height: AdminSpacing.md),
              Text(
                'Override Eligibility',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              if (item.overrideReasons.isNotEmpty)
                for (final r in item.overrideReasons) Text('• $r')
              else
                Text(item.overrideReason ?? '—'),
              if (item.decisionReason != null && item.decisionReason!.isNotEmpty) ...[
                const SizedBox(height: AdminSpacing.md),
                Text(
                  'Decision Note: ${item.decisionReason}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              if (item.isPending) ...[
                const SizedBox(height: AdminSpacing.lg),
                FilledButton.icon(
                  onPressed: onDecide,
                  icon: const Icon(Icons.gavel_outlined),
                  label: const Text('Override / Decide'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
