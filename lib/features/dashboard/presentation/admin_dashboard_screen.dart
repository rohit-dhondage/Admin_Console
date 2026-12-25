import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/network/api_response.dart';
import '../../../core/router/admin_router.dart';
import '../../../core/theme/admin_theme.dart';
import '../../../core/utils/date_format_utils.dart';
import '../../../core/widgets/admin_widgets.dart';
import '../data/admin_dashboard_repository.dart';
import '../data/models/dashboard_models.dart';

final adminDashboardDataProvider =
    FutureProvider.autoDispose<AdminDashboardSummary>((ref) async {
  final res = await ref.watch(adminDashboardRepositoryProvider).fetchDashboard();
  return switch (res) {
    AdminSuccess(:final value) => value,
    AdminError(:final failure) => throw failure is AppFailure
        ? failure
        : const AppFailure(message: 'Failed to load dashboard.'),
  };
});

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  String _n(int? v) => v == null ? '—' : '$v';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminDashboardDataProvider);
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(AdminSpacing.lg),
      child: async.when(
        loading: () => const AdminLoadingView(message: 'Loading dashboard…'),
        error: (err, _) => AdminErrorView(
          message: err is AppFailure ? err.message : 'Unable to load dashboard.',
          onRetry: () => ref.invalidate(adminDashboardDataProvider),
        ),
        data: (summary) => SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'System Health & Pending Queues',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh dashboard',
                    onPressed: () => ref.invalidate(adminDashboardDataProvider),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: AdminSpacing.md),
              Wrap(
                spacing: AdminSpacing.md,
                runSpacing: AdminSpacing.md,
                children: [
                  _MetricCard(
                    title: 'Pending Requests',
                    value: _n(summary.pendingTotal),
                    subtitle: summary.pendingOlderThan7Days != null
                        ? '${summary.pendingOlderThan7Days} older than 7 days'
                        : '— older than 7 days',
                    icon: Icons.rule_folder_outlined,
                    onTap: () => context.go('${AdminRoutes.requests}?status=PENDING'),
                  ),
                  _MetricCard(
                    title: 'Centres w/o Head Preacher',
                    value: _n(summary.centresWithoutHeadPreacher),
                    subtitle: 'View & assign Head Preacher',
                    icon: Icons.supervisor_account_outlined,
                    tone: (summary.centresWithoutHeadPreacher ?? 0) > 0
                        ? AdminTone.warning
                        : AdminTone.success,
                    onTap: () => context.go(AdminRoutes.centres),
                  ),
                  _MetricCard(
                    title: 'Centres w/o Active IM',
                    value: _n(summary.centresWithoutIm),
                    subtitle: 'Review centre governance',
                    icon: Icons.volunteer_activism_outlined,
                    tone: (summary.centresWithoutIm ?? 0) > 0
                        ? AdminTone.warning
                        : AdminTone.success,
                    onTap: () => context.go(AdminRoutes.centres),
                  ),
                  _MetricCard(
                    title: 'Last Background Job',
                    value: summary.lastJobStatus ?? '—',
                    subtitle:
                        '${summary.lastJobName ?? '—'} • ${AdminDateFormatUtils.formatIstDateTime(summary.lastJobRanAt)}',
                    icon: Icons.schedule_outlined,
                    tone: summary.lastJobStatus == 'SUCCEEDED'
                        ? AdminTone.success
                        : (summary.lastJobStatus == 'FAILED'
                            ? AdminTone.error
                            : AdminTone.neutral),
                    onTap: () => context.go(AdminRoutes.auditLogs),
                  ),
                ],
              ),
              const SizedBox(height: AdminSpacing.lg),
              Text(
                'Pending Requests by Type',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AdminSpacing.sm),
              if (summary.pendingByType.isEmpty)
                const Card(
                  child: AdminEmptyView(
                    title: 'No pending request breakdown returned',
                    message: 'Click Pending Requests above to inspect the full queue.',
                  ),
                )
              else
                Card(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Semantics(
                      label: 'Pending requests by type table',
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Request Type')),
                          DataColumn(label: Text('Pending Count'), numeric: true),
                          DataColumn(label: Text('Older than 7d'), numeric: true),
                          DataColumn(label: Text('Max Age (days)'), numeric: true),
                          DataColumn(label: Text('Action')),
                        ],
                        rows: [
                          for (final b in summary.pendingByType)
                            DataRow(
                              cells: [
                                DataCell(Text(b.type.replaceAll('_', ' '))),
                                DataCell(Text(_n(b.count))),
                                DataCell(Text(_n(b.olderThan7DaysCount))),
                                DataCell(Text(_n(b.maxAgeDays))),
                                DataCell(
                                  TextButton(
                                    onPressed: () => context.go(
                                      '${AdminRoutes.requests}?type=${b.type}&status=PENDING',
                                    ),
                                    child: Text(
                                      'Open Queue',
                                      style: TextStyle(color: scheme.primary),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.tone = AdminTone.info,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final AdminTone tone;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title: $value. $subtitle',
      child: SizedBox(
        width: 280,
        child: Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AdminSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 20),
                      const SizedBox(width: AdminSpacing.xs),
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AdminSpacing.sm),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AdminSpacing.xs),
                  AdminStatusChip(label: subtitle, tone: tone),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
