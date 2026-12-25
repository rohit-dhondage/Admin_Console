import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../network/in_memory_token_store.dart';
import '../theme/admin_theme.dart';
import '../utils/idle_timeout_guard.dart';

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

/// Simple placeholder auth-state signal for Phase 0 routing.
/// Replaced with the real `AdminAuthController` in Phase 1.
final adminAuthenticatedProvider =
    NotifierProvider<AdminAuthenticatedFlag, bool>(
  AdminAuthenticatedFlag.new,
);

class AdminAuthenticatedFlag extends Notifier<bool> {
  @override
  bool build() => ref.read(inMemoryTokenStoreProvider).hasTokens;

  void setAuthenticated(bool value) => state = value;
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

final adminRouterProvider = Provider<GoRouter>((ref) {
  final isAuthenticated = ref.watch(adminAuthenticatedProvider);

  return GoRouter(
    initialLocation: AdminRoutes.dashboard,
    redirect: (_, state) => computeAdminRedirect(
      isAuthenticated: isAuthenticated,
      location: state.uri.toString(),
    ),
    routes: [
      GoRoute(
        path: AdminRoutes.login,
        builder: (_, _) => const _PlaceholderScreen(title: 'Admin Login'),
      ),
      GoRoute(
        path: AdminRoutes.dashboard,
        builder: (_, _) => const _PlaceholderScreen(title: 'Dashboard'),
      ),
    ],
  );
});

class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AdminSpacing.lg),
          child: Text('VOICE Sadhana Admin Console — $title'),
        ),
      ),
    );
  }
}

/// Root wrapper combining Material 3 theme, router, and 15-minute idle guard.
class AdminAppShell extends ConsumerWidget {
  const AdminAppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(adminRouterProvider);
    final isAuth = ref.watch(adminAuthenticatedProvider);

    return IdleTimeoutGuard(
      enabled: isAuth,
      onTimeout: () {
        ref.read(inMemoryTokenStoreProvider).clear();
        ref.read(adminAuthenticatedProvider.notifier).setAuthenticated(false);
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
