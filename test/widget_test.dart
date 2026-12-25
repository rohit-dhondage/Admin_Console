import 'package:admin_web/core/router/admin_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('unauthenticated app redirects to Admin Login', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: AdminAppShell()));
    await tester.pumpAndSettle();
    expect(find.text('VOICE Sadhana Admin'), findsOneWidget);
  });
}
