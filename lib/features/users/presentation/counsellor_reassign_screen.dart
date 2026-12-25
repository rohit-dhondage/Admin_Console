import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/network/api_response.dart';
import '../../../core/theme/admin_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/admin_widgets.dart';
import '../data/admin_users_repository.dart';

/// Bulk counsellor reassignment screen (`POST /admin/counsellor-reassignments`).
class CounsellorReassignScreen extends ConsumerStatefulWidget {
  const CounsellorReassignScreen({super.key});

  @override
  ConsumerState<CounsellorReassignScreen> createState() =>
      _CounsellorReassignScreenState();
}

class _CounsellorReassignScreenState
    extends ConsumerState<CounsellorReassignScreen> {
  final _fromCtrl = TextEditingController();
  final _toCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  bool _submitting = false;
  String? _statusMessage;
  String? _error;

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  bool get _valid =>
      _fromCtrl.text.trim().isNotEmpty &&
      _toCtrl.text.trim().isNotEmpty &&
      _fromCtrl.text.trim() != _toCtrl.text.trim() &&
      AdminValidators.isValidStandardReason(_reasonCtrl.text);

  Future<void> _submit() async {
    if (!_valid || _submitting) return;
    final fromId = _fromCtrl.text.trim();
    final toId = _toCtrl.text.trim();
    final reason = _reasonCtrl.text.trim();

    final confirmed = await showAdminConfirmDialog(
      context: context,
      title: 'Confirm Bulk Reassignment',
      message:
          'Move ALL counselees from counsellor:\n  $fromId\nto counsellor:\n  $toId\n\nReason: $reason',
      confirmLabel: 'Reassign All',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _submitting = true;
      _error = null;
      _statusMessage = null;
    });

    final res = await ref
        .read(adminUsersRepositoryProvider)
        .bulkReassignCounsellees(
          fromCounsellorId: fromId,
          toCounsellorId: toId,
          reason: reason,
        );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      switch (res) {
        case AdminSuccess(:final value):
          _statusMessage = value.message ??
              'Reassigned ${value.reassignedCount ?? 'all'} counselees successfully.';
          _reasonCtrl.clear();
        case AdminError(:final failure):
          _error = failure is AppFailure ? failure.message : 'Reassignment failed.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AdminSpacing.lg),
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AdminSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Bulk Counsellor Reassignment',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AdminSpacing.xs),
                  const Text(
                    'Moves every assigned counselee from one preacher to another. '
                    'Always shows a summary and requires confirmation before sending.',
                  ),
                  const SizedBox(height: AdminSpacing.md),
                  TextField(
                    controller: _fromCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'From Counsellor UUID *',
                    ),
                  ),
                  const SizedBox(height: AdminSpacing.sm),
                  TextField(
                    controller: _toCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'To Counsellor UUID *',
                    ),
                  ),
                  const SizedBox(height: AdminSpacing.sm),
                  AdminReasonField(
                    controller: _reasonCtrl,
                    minLength: AdminValidators.minStandardReasonLength,
                    onChanged: (_) => setState(() {}),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AdminSpacing.sm),
                    Text(
                      _error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  if (_statusMessage != null) ...[
                    const SizedBox(height: AdminSpacing.sm),
                    AdminStatusChip(
                      label: _statusMessage!,
                      tone: AdminTone.success,
                      icon: Icons.check_circle_outline,
                    ),
                  ],
                  const SizedBox(height: AdminSpacing.lg),
                  FilledButton.icon(
                    onPressed: (_valid && !_submitting) ? _submit : null,
                    icon: const Icon(Icons.swap_horiz_outlined),
                    label: const Text('Review & Reassign'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
