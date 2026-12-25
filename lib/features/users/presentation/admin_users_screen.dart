import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/network/api_response.dart';
import '../../../core/theme/admin_theme.dart';
import '../../../core/utils/date_format_utils.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/admin_widgets.dart';
import '../data/admin_users_repository.dart';
import '../data/models/user_models.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  final _searchCtrl = TextEditingController();
  List<AdminUserItem> _users = const <AdminUserItem>[];
  AdminUserItem? _selected;
  PaginationMeta? _meta;
  int _page = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await ref.read(adminUsersRepositoryProvider).searchUsers(
          search: _searchCtrl.text,
          page: _page,
          size: 20,
        );
    if (!mounted) return;
    setState(() {
      _loading = false;
      switch (res) {
        case AdminSuccess(:final value, :final meta):
          _users = value;
          _meta = meta;
        case AdminError(:final failure):
          _error = failure is AppFailure ? failure.message : 'Search failed.';
      }
    });
  }

  Future<void> _selectUser(AdminUserItem u) async {
    final res =
        await ref.read(adminUsersRepositoryProvider).fetchUserDetail(u.id);
    if (!mounted) return;
    if (res is AdminSuccess<AdminUserItem>) {
      setState(() => _selected = res.value);
    }
  }

  Future<String?> _askReason({
    required String title,
    String? warning,
    bool isDestructive = false,
    required String confirmLabel,
  }) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dCtx, setModal) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (warning != null) ...[
                  Text(
                    warning,
                    style: Theme.of(dCtx).textTheme.bodySmall?.copyWith(
                          color: Theme.of(dCtx).colorScheme.error,
                        ),
                  ),
                  const SizedBox(height: AdminSpacing.sm),
                ],
                AdminReasonField(
                  controller: ctrl,
                  minLength: AdminValidators.minStandardReasonLength,
                  onChanged: (_) => setModal(() {}),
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
              style: isDestructive
                  ? FilledButton.styleFrom(
                      backgroundColor: Theme.of(dCtx).colorScheme.error,
                      foregroundColor: Theme.of(dCtx).colorScheme.onError,
                    )
                  : null,
              onPressed: AdminValidators.isValidStandardReason(ctrl.text)
                  ? () => Navigator.of(dCtx).pop(true)
                  : null,
              child: Text(confirmLabel),
            ),
          ],
        ),
      ),
    );
    final reason = ctrl.text.trim();
    ctrl.dispose();
    return ok == true ? reason : null;
  }

  Future<void> _runReasonAction(
    AdminUserItem u, {
    required String title,
    String? warning,
    bool isDestructive = false,
    required String confirmLabel,
    required Future<AdminResult<AdminUserItem>> Function(String reason) call,
    required String successMsg,
  }) async {
    final reason = await _askReason(
      title: title,
      warning: warning,
      isDestructive: isDestructive,
      confirmLabel: confirmLabel,
    );
    if (reason == null || !mounted) return;
    final confirmed = await showAdminConfirmDialog(
      context: context,
      title: 'Confirm $confirmLabel',
      message: '$title for ${u.fullName ?? u.uniqueId ?? u.id}?',
      confirmLabel: confirmLabel,
      isDestructive: isDestructive,
    );
    if (!confirmed || !mounted) return;
    final res = await call(reason);
    if (!mounted) return;
    switch (res) {
      case AdminSuccess(:final value):
        setState(() => _selected = value);
        await _load();
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(successMsg)));
      case AdminError(:final failure):
        final msg =
            failure is AppFailure ? failure.message : 'Action failed.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _forceLogout(AdminUserItem u) async {
    final confirmed = await showAdminConfirmDialog(
      context: context,
      title: 'Force Logout User?',
      message:
          'Revoke ALL refresh tokens for ${u.fullName ?? u.uniqueId ?? u.id}?',
      confirmLabel: 'Force Logout',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final res = await ref.read(adminUsersRepositoryProvider).forceLogout(u.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res is AdminSuccess
              ? 'All sessions revoked for user.'
              : ((res as AdminError).failure is AppFailure
                  ? ((res).failure as AppFailure).message
                  : 'Force logout failed.'),
        ),
      ),
    );
  }

  Future<void> _changeMobile(AdminUserItem u) async {
    final phoneCtrl = TextEditingController();
    final tokenCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dCtx, setModal) {
          final valid = AdminValidators.nonEmpty(phoneCtrl.text, 'Mobile') ==
                  null &&
              AdminValidators.nonEmpty(tokenCtrl.text, 'Token') == null &&
              AdminValidators.isValidStandardReason(reasonCtrl.text);
          return AlertDialog(
            title: const Text('Change Mobile Number'),
            content: SizedBox(
              width: 460,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Note: The new mobile number MUST be OTP-verified first. '
                    'Changing the mobile number revokes all active sessions. '
                    '(See docs/OPEN_QUESTIONS.md for verificationToken gap.)',
                    style: Theme.of(dCtx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AdminSpacing.sm),
                  TextField(
                    controller: phoneCtrl,
                    onChanged: (_) => setModal(() {}),
                    decoration: const InputDecoration(
                      labelText: 'New Mobile Number *',
                      hintText: '+919876543210',
                    ),
                  ),
                  const SizedBox(height: AdminSpacing.sm),
                  TextField(
                    controller: tokenCtrl,
                    onChanged: (_) => setModal(() {}),
                    decoration: const InputDecoration(
                      labelText: 'OTP Verification Token *',
                    ),
                  ),
                  const SizedBox(height: AdminSpacing.sm),
                  AdminReasonField(
                    controller: reasonCtrl,
                    minLength: AdminValidators.minStandardReasonLength,
                    onChanged: (_) => setModal(() {}),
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
                child: const Text('Update Mobile'),
              ),
            ],
          );
        },
      ),
    );
    final phone = phoneCtrl.text.trim();
    final token = tokenCtrl.text.trim();
    final reason = reasonCtrl.text.trim();
    phoneCtrl.dispose();
    tokenCtrl.dispose();
    reasonCtrl.dispose();
    if (ok != true || !mounted) return;

    final confirmed = await showAdminConfirmDialog(
      context: context,
      title: 'Confirm Mobile Change',
      message: 'Update mobile number to $phone and revoke user sessions?',
      confirmLabel: 'Confirm',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    final res = await ref.read(adminUsersRepositoryProvider).changeMobile(
          u.id,
          newMobileNumber: phone,
          verificationToken: token,
          reason: reason,
        );
    if (!mounted) return;
    switch (res) {
      case AdminSuccess(:final value):
        setState(() => _selected = value);
        await _load();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mobile updated and sessions revoked.')),
        );
      case AdminError(:final failure):
        final msg =
            failure is AppFailure ? failure.message : 'Mobile change failed.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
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
                  'Users Directory & Admin Actions',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              IconButton(
                tooltip: 'Refresh users',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: AdminSpacing.sm),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Search by name, Member ID, email, or mobile',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onSubmitted: (_) {
                    _page = 0;
                    _load();
                  },
                ),
              ),
              const SizedBox(width: AdminSpacing.sm),
              FilledButton(
                onPressed: () {
                  _page = 0;
                  _load();
                },
                child: const Text('Search'),
              ),
            ],
          ),
          const SizedBox(height: AdminSpacing.md),
          Expanded(
            child: _loading
                ? const AdminLoadingView(message: 'Loading users…')
                : _error != null
                    ? AdminErrorView(message: _error!, onRetry: _load)
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 3,
                            child: _users.isEmpty
                                ? const Card(
                                    child: AdminEmptyView(title: 'No users found'),
                                  )
                                : Card(
                                    child: Column(
                                      children: [
                                        Expanded(
                                          child: SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            child: SingleChildScrollView(
                                              child: Semantics(
                                                label: 'Users directory table',
                                                child: DataTable(
                                                columns: const [
                                                  DataColumn(label: Text('Member ID')),
                                                  DataColumn(label: Text('Name')),
                                                  DataColumn(label: Text('Role')),
                                                  DataColumn(label: Text('Centre')),
                                                  DataColumn(label: Text('Status')),
                                                  DataColumn(label: Text('Action')),
                                                ],
                                                rows: [
                                                  for (final u in _users)
                                                    DataRow(
                                                      selected: _selected?.id == u.id,
                                                      cells: [
                                                        DataCell(Text(u.uniqueId ?? '—')),
                                                        DataCell(Text(u.fullName ?? '—')),
                                                        DataCell(
                                                          Text(
                                                            '${u.role ?? '—'}${u.isIm == true ? ' (IM)' : ''}',
                                                          ),
                                                        ),
                                                        DataCell(Text(u.centreName ?? '—')),
                                                        DataCell(
                                                          AdminStatusChip(
                                                            label: u.accountStatus ?? '—',
                                                            tone: u.isSuspended || u.isDeactivated
                                                                ? AdminTone.error
                                                                : AdminTone.success,
                                                          ),
                                                        ),
                                                        DataCell(
                                                          TextButton(
                                                            onPressed: () => _selectUser(u),
                                                            child: const Text('View'),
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
                              child: _UserDetailPanel(
                                user: _selected!,
                                onClose: () => setState(() => _selected = null),
                                onSuspend: () => _runReasonAction(
                                  _selected!,
                                  title: 'Suspend Account',
                                  isDestructive: true,
                                  confirmLabel: 'Suspend',
                                  call: (r) => ref
                                      .read(adminUsersRepositoryProvider)
                                      .suspendUser(_selected!.id, r),
                                  successMsg: 'User suspended.',
                                ),
                                onReactivate: () => _runReasonAction(
                                  _selected!,
                                  title: 'Reactivate Account',
                                  confirmLabel: 'Reactivate',
                                  call: (r) => ref
                                      .read(adminUsersRepositoryProvider)
                                      .reactivateUser(_selected!.id, r),
                                  successMsg: 'User reactivated.',
                                ),
                                onDeactivate: () => _runReasonAction(
                                  _selected!,
                                  title: 'Deactivate & Anonymise Account',
                                  warning:
                                      'This processes account deletion by '
                                      'deactivating and anonymising the account. '
                                      'This cannot be undone.',
                                  isDestructive: true,
                                  confirmLabel: 'Deactivate',
                                  call: (r) => ref
                                      .read(adminUsersRepositoryProvider)
                                      .deactivateUser(_selected!.id, r),
                                  successMsg: 'User deactivated and anonymised.',
                                ),
                                onForceLogout: () => _forceLogout(_selected!),
                                onChangeMobile: () => _changeMobile(_selected!),
                                onPromote: () => _runReasonAction(
                                  _selected!,
                                  title: 'Promote to PREACHER',
                                  warning:
                                      'Warning: An active IM cannot be promoted '
                                      'to PREACHER.',
                                  confirmLabel: 'Promote',
                                  call: (r) => ref
                                      .read(adminUsersRepositoryProvider)
                                      .promoteToPreacher(_selected!.id, r),
                                  successMsg: 'User promoted to PREACHER.',
                                ),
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

class _UserDetailPanel extends StatelessWidget {
  const _UserDetailPanel({
    required this.user,
    required this.onClose,
    required this.onSuspend,
    required this.onReactivate,
    required this.onDeactivate,
    required this.onForceLogout,
    required this.onChangeMobile,
    required this.onPromote,
  });

  final AdminUserItem user;
  final VoidCallback onClose;
  final VoidCallback onSuspend;
  final VoidCallback onReactivate;
  final VoidCallback onDeactivate;
  final VoidCallback onForceLogout;
  final VoidCallback onChangeMobile;
  final VoidCallback onPromote;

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
                      user.fullName ?? '—',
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
              Text('Member ID: ${user.uniqueId ?? '—'}'),
              Text('Mobile: ${user.mobileNumber ?? '—'}'),
              Text('Email: ${user.email ?? '—'}'),
              Text('Role: ${user.role ?? '—'}${user.isIm == true ? ' (Active IM)' : ''}'),
              Text('Account Status: ${user.accountStatus ?? '—'}'),
              Text('Residence: ${user.residenceStatus ?? '—'}'),
              Text('Centre: ${user.centreName ?? '—'}'),
              Text('Group: ${user.groupName ?? '—'}'),
              Text('Counsellor: ${user.counsellorName ?? '—'}'),
              Text('Joined: ${AdminDateFormatUtils.formatIstDateTime(user.createdAt)}'),
              const Divider(height: AdminSpacing.lg),
              Wrap(
                spacing: AdminSpacing.xs,
                runSpacing: AdminSpacing.xs,
                children: [
                  if (!user.isSuspended && !user.isDeactivated)
                    OutlinedButton(onPressed: onSuspend, child: const Text('Suspend')),
                  if (user.isSuspended)
                    FilledButton(onPressed: onReactivate, child: const Text('Reactivate')),
                  OutlinedButton(onPressed: onForceLogout, child: const Text('Force Logout')),
                  OutlinedButton(onPressed: onChangeMobile, child: const Text('Change Mobile')),
                  if (!user.isPreacher && !user.isDeactivated)
                    FilledButton.tonal(
                      onPressed: onPromote,
                      child: const Text('Promote to PREACHER'),
                    ),
                  if (!user.isDeactivated)
                    TextButton(
                      onPressed: onDeactivate,
                      child: Text(
                        'Deactivate (Anonymise)',
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
