import 'package:admin_web/features/audit_logs/data/admin_audit_logs_repository.dart';
import 'package:admin_web/features/audit_logs/data/models/audit_log_models.dart';
import 'package:admin_web/features/audit_logs/presentation/admin_audit_logs_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AdminAuditLogItem defensive parsing', () {
    test('handles empty map and unknown fields safely', () {
      final item = AdminAuditLogItem.fromJson(const <String, dynamic>{
        'extra': 123,
      });
      expect(item.id, '');
      expect(item.timestamp, isNull);
      expect(item.actor, isNull);
      expect(item.action, isNull);
      expect(item.entityType, isNull);
      expect(item.entityId, isNull);
      expect(item.reason, isNull);
      expect(item.emergency, isNull);
      expect(item.metadata, isEmpty);
    });

    test('parses complete audit log item', () {
      final item = AdminAuditLogItem.fromJson(const <String, dynamic>{
        'id': 'aud-1',
        'timestamp': '2026-12-25T10:00:00Z',
        'actor': 'dev@admin.local',
        'action': 'OVERRIDE_DECISION',
        'entityType': 'CENTRE_TRANSFER',
        'entityId': 'req-55',
        'reason': 'Approved due to missing destination preacher.',
        'emergency': true,
        'summary': 'Emergency override approved.',
        'metadata': <String, dynamic>{'ageDays': 14},
      });
      expect(item.id, 'aud-1');
      expect(item.actor, 'dev@admin.local');
      expect(item.emergency, isTrue);
      expect(item.metadata['ageDays'], 14);
    });
  });

  testWidgets('audit log screen is read-only and supports filtering',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminAuditLogsRepositoryProvider.overrideWithValue(
            MockAdminAuditLogsRepository(simulatedDelay: Duration.zero),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminAuditLogsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Read-Only'), findsOneWidget);
    expect(find.text('OVERRIDE_DECISION'), findsOneWidget);
    expect(find.text('ASSIGN_HEAD_PREACHER'), findsOneWidget);
    // Verify no edit or delete buttons exist.
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
  });
}
