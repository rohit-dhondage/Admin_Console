import 'package:admin_web/core/utils/validators.dart';
import 'package:admin_web/features/app_config/data/admin_app_config_repository.dart';
import 'package:admin_web/features/app_config/data/models/app_config_models.dart';
import 'package:admin_web/features/app_config/presentation/admin_app_config_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AdminAppConfig defensive parsing', () {
    test('handles empty map and unknown fields safely', () {
      final cfg = AdminAppConfig.fromJson(const <String, dynamic>{
        'unknownField': 'ignored',
      });
      expect(cfg.minimumAppVersion, '');
      expect(cfg.maintenanceMode, isFalse);
      expect(cfg.maintenanceMessage, isNull);
      expect(cfg.updatedAt, isNull);
      expect(cfg.updatedBy, isNull);
    });

    test('parses valid config response', () {
      final cfg = AdminAppConfig.fromJson(const <String, dynamic>{
        'minimumAppVersion': '2.1.3',
        'maintenanceMode': true,
        'maintenanceMessage': 'Scheduled database upgrade.',
        'updatedAt': '2026-12-25T10:00:00Z',
        'updatedBy': 'Lead Developer',
      });
      expect(cfg.minimumAppVersion, '2.1.3');
      expect(cfg.maintenanceMode, isTrue);
      expect(cfg.maintenanceMessage, 'Scheduled database upgrade.');
      expect(cfg.updatedBy, 'Lead Developer');
      expect(cfg.updatedAt, isNotNull);
    });
  });

  group('semver validation', () {
    test('accepts valid semver and rejects invalid values', () {
      expect(AdminValidators.semver('1.0.0'), isNull);
      expect(AdminValidators.semver('2.4.1-beta.1'), isNull);
      expect(AdminValidators.semver('1.0'), isNotNull);
      expect(AdminValidators.semver('v1.0.0'), isNotNull);
      expect(AdminValidators.semver(''), isNotNull);
    });
  });

  testWidgets('shows loud warning banner and confirmation when enabling maintenance mode',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminAppConfigRepositoryProvider.overrideWithValue(
            MockAdminAppConfigRepository(simulatedDelay: Duration.zero),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminAppConfigScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Maintenance Mode Blocks Every App User'), findsNothing);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(find.text('Maintenance Mode Blocks Every App User'), findsOneWidget);

    final saveBtn = find.widgetWithText(FilledButton, 'Save Configuration');
    await tester.ensureVisible(saveBtn);
    await tester.pumpAndSettle();
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.text('Enable Maintenance Mode?'), findsOneWidget);
    expect(find.textContaining('EVERY app user'), findsOneWidget);
  });
}
