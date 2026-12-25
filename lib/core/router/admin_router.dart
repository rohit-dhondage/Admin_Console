import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/app_config/presentation/admin_app_config_screen.dart';
import '../../features/auth/presentation/admin_auth_controller.dart';
import '../../features/auth/presentation/admin_login_screen.dart';
import '../../features/centres/presentation/admin_centres_screen.dart';
import '../../features/dashboard/presentation/admin_dashboard_screen.dart';
import '../../features/requests/presentation/admin_requests_screen.dart';
import '../../features/users/presentation/admin_users_screen.dart';
import '../../features/users/presentation/counsellor_reassign_screen.dart';
import '../network/admin_dio_client.dart';
import '../theme/admin_theme.dart';
import '../utils/date_format_utils.dart';
import '../utils/idle_timeout_guard.dart';
import '../widgets/admin_widgets.dart';

/// Named route paths for the Admin Web Console.
abstract final class AdminRoutes {
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String centres = '/centres';
  static const String requests = '/requests';
  static const String users = '/users';
  static const String counsellorReassign = '/counsellor-reassignments';
  static const String appConfig = '/app-config';
  static const String auditLogs = '/audit-logs';
}

/// Pure redirect function testable without widget trees.
String? computeAdminRedirect({
  required bool isAuthenticated,
  required String location,
}) {
  final isLogin = location == AdminRoutes.login ||
      location.startsWith('${AdminRoutes.login}?');
  if (!isAuthenticated && !isLogin) {
    return AdminRoutes.login;
  }
  if (isAuthenticated && isLogin) {
    return AdminRoutes.dashboard;
  }
  return null;
}

class _NavItem {
  const _NavItem(this.path, this.label, this.icon);

  final String path;
  final String label;
  final IconData icon;
}

const List<_NavItem> _kNavItems = <_NavItem>[
  _NavItem(AdminRoutes.dashboard, 'Dashboard', Icons.dashboard_outlined),
  _NavItem(AdminRoutes.centres, 'Centres', Icons.location_city_outlined),
  _NavItem(AdminRoutes.requests, 'Requests', Icons.rule_folder_outlined),
  _NavItem(AdminRoutes.users, 'Users', Icons.people_outline),
  _NavItem(
    AdminRoutes.counsellorReassign,
    'Reassign',
    Icons.swap_horiz_outlined,
  ),
  _NavItem(AdminRoutes.appConfig, 'App Config', Icons.tune_outlined),
  _NavItem(AdminRoutes.auditLogs, 'Audit Log', Icons.history_outlined),
];

final adminRouterProvider = Provider<GoRouter>((ref) {
  final isAuthenticated = ref.watch(
    adminAuthControllerProvider.select((s) => s.isAuthenticated),
  );

  return GoRouter(
    initialLocation: AdminRoutes.dashboard,
    redirect: (_, state) => computeAdminRedirect(
      isAuthenticated: isAuthenticated,
      location: state.uri.toString(),
    ),
    routes: [
      GoRoute(
        path: AdminRoutes.login,
        builder: (_, state) => AdminLoginScreen(
          idleReason: state.uri.queryParameters['reason'] == 'idle',
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => _AdminConsoleShell(
          location: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(
            path: AdminRoutes.dashboard,
            builder: (_, _) => const AdminDashboardScreen(),
          ),
          GoRoute(
            path: AdminRoutes.centres,
            builder: (_, _) => const AdminCentresScreen(),
          ),
          GoRoute(
            path: AdminRoutes.requests,
            builder: (_, state) => AdminRequestsScreen(
              initialType: state.uri.queryParameters['type'],
              initialStatus: state.uri.queryParameters['status'],
            ),
          ),
          GoRoute(
            path: AdminRoutes.users,
            builder: (_, _) => const AdminUsersScreen(),
          ),
          GoRoute(
            path: AdminRoutes.counsellorReassign,
            builder: (_, _) => const CounsellorReassignScreen(),
          ),
          GoRoute(
            path: AdminRoutes.appConfig,
            builder: (_, _) => const AdminAppConfigScreen(),
          ),
          GoRoute(
            path: AdminRoutes.auditLogs,
            builder: (_, _) => const _PlaceholderPage(title: 'Audit Log'),
          ),
        ],
      ),
    ],
  );
});

class _AdminConsoleShell extends ConsumerWidget {
  const _AdminConsoleShell({required this.location, required this.child});

  final String location;
  final Widget child;

  int get _selectedIndex {
    for (var i = 0; i < _kNavItems.length; i++) {
      if (location.startsWith(_kNavItems[i].path)) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(adminAuthControllerProvider).profile;
    final extended =
        MediaQuery.sizeOf(context).width >= AdminSpacing.navRailBreakpoint;

    return Scaffold(
      appBar: AppBar(
        title: const Text('VOICE Sadhana Admin Console'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Admin profile menu',
            onSelected: (value) async {
              if (value == 'profile') {
                await ref
                    .read(adminAuthControllerProvider.notifier)
                    .refreshProfile();
                if (!context.mounted) return;
                final p = ref.read(adminAuthControllerProvider).profile;
                await showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Admin Profile'),
                    content: Text(
                      'Name: ${p?.displayName ?? '—'}\n'
                      'Email: ${p?.email ?? '—'}\n'
                      'Roles: ${p != null && p.roles.isNotEmpty ? p.roles.join(', ') : '—'}\n'
                      'Last Login: ${AdminDateFormatUtils.formatIstDateTime(p?.lastLoginAt)}',
                    ),
                    actions: [
                      FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                );
              } else if (value == 'logout') {
                final confirmed = await showAdminConfirmDialog(
                  context: context,
                  title: 'Sign out?',
                  message:
                      'Your refresh token will be revoked and all in-memory '
                      'session tokens cleared.',
                  confirmLabel: 'Sign Out',
                );
                if (confirmed) {
                  await ref
                      .read(adminAuthControllerProvider.notifier)
                      .logout();
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'profile',
                child: ListTile(
                  leading: Icon(Icons.person_outline),
                  title: Text('Profile'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'logout',
                child: ListTile(
                  leading: Icon(Icons.logout),
                  title: Text('Sign Out'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AdminSpacing.md),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.account_circle_outlined),
                  if (extended) ...[
                    const SizedBox(width: 6),
                    Text(profile?.displayName ?? 'Admin'),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      body: Row(
        children: [
          NavigationRail(
            extended: extended,
            selectedIndex: _selectedIndex,
            onDestinationSelected: (idx) => context.go(_kNavItems[idx].path),
            destinations: [
              for (final item in _kNavItems)
                NavigationRailDestination(
                  icon: Icon(item.icon),
                  label: Text(item.label),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('$title — coming in next phase'),
    );
  }
}

/// Root wrapper combining Material 3 theme, router, session-expiry hook,
/// and 15-minute idle guard.
class AdminAppShell extends ConsumerWidget {
  const AdminAppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(adminRouterProvider);
    final isAuth = ref.watch(
      adminAuthControllerProvider.select((s) => s.isAuthenticated),
    );

    return IdleTimeoutGuard(
      enabled: isAuth,
      onTimeout: () {
        ref
            .read(adminAuthControllerProvider.notifier)
            .logout(forInactivity: true);
        router.go('${AdminRoutes.login}?reason=idle');
      },
      child: MaterialApp.router(
        title: 'VOICE Sadhana Admin Console',
        debugShowCheckedModeBanner: false,
        theme: AdminTheme.light,
        routerConfig: router,
      ),
    );
  }
}

/// Override wiring so Dio's 401 refresh failure triggers [AdminAuthController.forceExpire].
final adminAppOverridesProvider = Provider<void>((ref) {
  ref.watch(adminSessionExpiredCallbackProvider);
});
