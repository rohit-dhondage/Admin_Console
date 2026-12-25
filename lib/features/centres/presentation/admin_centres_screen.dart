import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/network/api_response.dart';
import '../../../core/theme/admin_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/admin_widgets.dart';
import '../data/admin_centres_repository.dart';
import '../data/models/centre_models.dart';

final adminCentresListProvider =
    FutureProvider.autoDispose<List<AdminCentreItem>>((ref) async {
  final res = await ref.watch(adminCentresRepositoryProvider).fetchCentres();
  return switch (res) {
    AdminSuccess(:final value) => value,
    AdminError(:final failure) => throw failure is AppFailure
        ? failure
        : const AppFailure(message: 'Unable to load centres.'),
  };
});

class AdminCentresScreen extends ConsumerWidget {
  const AdminCentresScreen({super.key});

  Future<void> _openCreateDialog(BuildContext context, WidgetRef ref) async {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dCtx, setState) {
          final valid = AdminValidators.centreCode(codeCtrl.text) == null &&
              AdminValidators.nonEmpty(nameCtrl.text, 'Name') == null &&
              AdminValidators.nonEmpty(cityCtrl.text, 'City') == null;
          return AlertDialog(
            title: const Text('Create VOICE Centre'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: codeCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Member ID Prefix Code (2–10 chars) *',
                      hintText: 'e.g. GGD',
                      errorText: codeCtrl.text.isEmpty
                          ? null
                          : AdminValidators.centreCode(codeCtrl.text),
                    ),
                  ),
                  const SizedBox(height: AdminSpacing.sm),
                  TextField(
                    controller: nameCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: 'Centre Name *'),
                  ),
                  const SizedBox(height: AdminSpacing.sm),
                  TextField(
                    controller: cityCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: 'City *'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dCtx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: valid ? () => Navigator.of(dCtx).pop(true) : null,
                child: const Text('Create'),
              ),
            ],
          );
        },
      ),
    );
    final code = codeCtrl.text.trim();
    final name = nameCtrl.text.trim();
    final city = cityCtrl.text.trim();
    codeCtrl.dispose();
    nameCtrl.dispose();
    cityCtrl.dispose();
    if (ok != true || !context.mounted) return;

    final res = await ref
        .read(adminCentresRepositoryProvider)
        .createCentre(code: code, name: name, city: city);
    if (!context.mounted) return;
    _showResult(context, res, 'Centre "$name" created.');
    if (res is AdminSuccess) ref.invalidate(adminCentresListProvider);
  }

  Future<void> _openEditDialog(
    BuildContext context,
    WidgetRef ref,
    AdminCentreItem item,
  ) async {
    final nameCtrl = TextEditingController(text: item.name);
    final cityCtrl = TextEditingController(text: item.city ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dCtx, setState) {
          final valid = AdminValidators.nonEmpty(nameCtrl.text, 'Name') == null;
          return AlertDialog(
            title: Text('Edit ${item.name}'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: 'Centre Name *'),
                  ),
                  const SizedBox(height: AdminSpacing.sm),
                  TextField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(labelText: 'City'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dCtx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: valid ? () => Navigator.of(dCtx).pop(true) : null,
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
    final name = nameCtrl.text.trim();
    final city = cityCtrl.text.trim();
    nameCtrl.dispose();
    cityCtrl.dispose();
    if (ok != true || !context.mounted) return;

    final res = await ref.read(adminCentresRepositoryProvider).updateCentre(
          item.id,
          name: name,
          city: city.isEmpty ? null : city,
        );
    if (!context.mounted) return;
    _showResult(context, res, 'Centre updated.');
    if (res is AdminSuccess) ref.invalidate(adminCentresListProvider);
  }

  Future<void> _toggleActive(
    BuildContext context,
    WidgetRef ref,
    AdminCentreItem item,
  ) async {
    final targetActive = !item.active;
    final confirmed = await showAdminConfirmDialog(
      context: context,
      title: targetActive ? 'Reactivate Centre?' : 'Deactivate Centre?',
      message: targetActive
          ? 'Restore "${item.name}" to active status?'
          : 'Deactivating "${item.name}" prevents new registrations into this centre.',
      confirmLabel: targetActive ? 'Reactivate' : 'Deactivate',
      isDestructive: !targetActive,
    );
    if (!confirmed || !context.mounted) return;

    final res = await ref
        .read(adminCentresRepositoryProvider)
        .updateCentre(item.id, active: targetActive);
    if (!context.mounted) return;
    _showResult(
      context,
      res,
      targetActive ? 'Centre reactivated.' : 'Centre deactivated.',
    );
    if (res is AdminSuccess) ref.invalidate(adminCentresListProvider);
  }

  Future<void> _openHeadPreacherDialog(
    BuildContext context,
    WidgetRef ref,
    AdminCentreItem item,
  ) async {
    final preacherCtrl =
        TextEditingController(text: item.headPreacherId ?? '');
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dCtx, setState) {
          final valid =
              AdminValidators.nonEmpty(preacherCtrl.text, 'Preacher ID') ==
                      null &&
                  AdminValidators.isValidStandardReason(reasonCtrl.text);
          return AlertDialog(
            title: Text(
              item.resolvedHasHeadPreacher
                  ? 'Transfer Head Preacher'
                  : 'Assign Head Preacher',
            ),
            content: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Centre: ${item.name} (${item.code ?? '—'})'),
                  const SizedBox(height: AdminSpacing.sm),
                  TextField(
                    controller: preacherCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Preacher UUID *',
                      hintText: 'UUID of an active preacher',
                    ),
                  ),
                  const SizedBox(height: AdminSpacing.sm),
                  AdminReasonField(
                    controller: reasonCtrl,
                    minLength: AdminValidators.minStandardReasonLength,
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dCtx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: valid ? () => Navigator.of(dCtx).pop(true) : null,
                child: const Text('Submit'),
              ),
            ],
          );
        },
      ),
    );
    final preacherId = preacherCtrl.text.trim();
    final reason = reasonCtrl.text.trim();
    preacherCtrl.dispose();
    reasonCtrl.dispose();
    if (ok != true || !context.mounted) return;

    final confirmed = await showAdminConfirmDialog(
      context: context,
      title: 'Confirm Head Preacher Change',
      message:
          'Assign preacher "$preacherId" as Head Preacher for "${item.name}"?',
      confirmLabel: 'Confirm',
    );
    if (!confirmed || !context.mounted) return;

    final res = await ref
        .read(adminCentresRepositoryProvider)
        .assignHeadPreacher(
          item.id,
          preacherId: preacherId,
          reason: reason,
        );
    if (!context.mounted) return;
    _showResult(context, res, 'Head Preacher updated.');
    if (res is AdminSuccess) ref.invalidate(adminCentresListProvider);
  }

  void _showResult(
    BuildContext context,
    AdminResult<AdminCentreItem> res,
    String successMessage,
  ) {
    final msg = switch (res) {
      AdminSuccess() => successMessage,
      AdminError(:final failure) => failure is AppFailure
          ? failure.message
          : 'Operation failed.',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminCentresListProvider);

    return Padding(
      padding: const EdgeInsets.all(AdminSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AdminSpacing.md,
            runSpacing: AdminSpacing.sm,
            children: [
              Text(
                'Centres & Head Preacher Governance',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Refresh centres',
                    onPressed: () => ref.invalidate(adminCentresListProvider),
                    icon: const Icon(Icons.refresh),
                  ),
                  FilledButton.icon(
                    onPressed: () => _openCreateDialog(context, ref),
                    icon: const Icon(Icons.add),
                    label: const Text('New Centre'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AdminSpacing.md),
          Expanded(
            child: async.when(
              loading: () => const AdminLoadingView(message: 'Loading centres…'),
              error: (err, _) => AdminErrorView(
                message: err is AppFailure ? err.message : 'Unable to load centres.',
                onRetry: () => ref.invalidate(adminCentresListProvider),
              ),
              data: (centres) {
                if (centres.isEmpty) {
                  return const AdminEmptyView(title: 'No centres found');
                }
                return Card(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SingleChildScrollView(
                      child: Semantics(
                        label: 'Centres governance table',
                        child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Code')),
                          DataColumn(label: Text('Name')),
                          DataColumn(label: Text('City')),
                          DataColumn(label: Text('Status')),
                          DataColumn(label: Text('Head Preacher')),
                          DataColumn(label: Text('Active IM')),
                          DataColumn(label: Text('Actions')),
                        ],
                        rows: [
                          for (final c in centres)
                            DataRow(
                              cells: [
                                DataCell(Text(c.code ?? '—')),
                                DataCell(Text(c.name)),
                                DataCell(Text(c.city ?? '—')),
                                DataCell(
                                  AdminStatusChip(
                                    label: c.active ? 'Active' : 'Inactive',
                                    tone: c.active
                                        ? AdminTone.success
                                        : AdminTone.warning,
                                  ),
                                ),
                                DataCell(
                                  AdminStatusChip(
                                    label: c.resolvedHasHeadPreacher
                                        ? (c.headPreacherName ?? 'Assigned')
                                        : 'Missing',
                                    tone: c.resolvedHasHeadPreacher
                                        ? AdminTone.info
                                        : AdminTone.warning,
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    c.hasActiveIm == null
                                        ? '—'
                                        : (c.hasActiveIm! ? 'Yes' : 'No'),
                                  ),
                                ),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      TextButton(
                                        onPressed: () =>
                                            _openEditDialog(context, ref, c),
                                        child: const Text('Edit'),
                                      ),
                                      TextButton(
                                        onPressed: () => _openHeadPreacherDialog(
                                          context,
                                          ref,
                                          c,
                                        ),
                                        child: Text(
                                          c.resolvedHasHeadPreacher
                                              ? 'Transfer HP'
                                              : 'Assign HP',
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            _toggleActive(context, ref, c),
                                        child: Text(
                                          c.active ? 'Deactivate' : 'Activate',
                                        ),
                                      ),
                                    ],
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
              },
            ),
          ),
        ],
      ),
    );
  }
}
