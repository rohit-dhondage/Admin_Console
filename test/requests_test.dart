import 'package:admin_web/features/requests/data/models/request_models.dart';
import 'package:admin_web/features/requests/presentation/admin_requests_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('AdminRequestItem parses defensively', () {
    final empty = AdminRequestItem.fromJson(null);
    expect(empty.id, '');
    expect(empty.type, 'UNKNOWN');
    expect(empty.overrideReasons, isEmpty);
  });

  testWidgets('override decision dialog enforces reason >= 10, emergency switch, and confirmation',
      (tester) async {
    ({String decision, String reason, bool emergency})? result;
    final item = const AdminRequestItem(
      id: 'req-1',
      type: 'PREACHER_ONBOARDING',
      status: 'PENDING',
      requesterName: 'HG Test Pr',
      ageDays: 10,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showAdminOverrideDecisionDialog(
                  context: context,
                  item: item,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Submit starts disabled (reason < 10 chars)
    final submitBtn = find.widgetWithText(FilledButton, 'Submit Decision');
    expect(tester.widget<FilledButton>(submitBtn).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'too short');
    await tester.pump();
    expect(tester.widget<FilledButton>(submitBtn).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'Approved after SLA check');
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    expect(tester.widget<FilledButton>(submitBtn).onPressed, isNotNull);

    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    // Confirmation dialog appears with emergency notice
    expect(find.text('Confirm Override Decision'), findsOneWidget);
    expect(
      find.textContaining('Emergency override is audited and notifies bypassed approvers.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Confirm Approve'));
    await tester.pumpAndSettle();

    expect(result?.decision, 'APPROVE');
    expect(result?.emergency, isTrue);
    expect(result?.reason, 'Approved after SLA check');
    expect(tester.takeException(), isNull);
  });
}
