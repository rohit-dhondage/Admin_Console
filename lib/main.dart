import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/network/admin_dio_client.dart';
import 'core/router/admin_router.dart';
import 'features/auth/presentation/admin_auth_controller.dart';

void main() {
  runApp(
    ProviderScope(
      overrides: [
        adminSessionExpiredCallbackProvider.overrideWith((ref) {
          return () => ref
              .read(adminAuthControllerProvider.notifier)
              .forceExpire();
        }),
      ],
      child: const AdminAppShell(),
    ),
  );
}
