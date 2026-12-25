import 'package:admin_web/core/error/app_failure.dart';
import 'package:admin_web/core/network/api_response.dart';
import 'package:admin_web/core/router/admin_router.dart';
import 'package:admin_web/features/auth/data/admin_auth_repository.dart';
import 'package:admin_web/features/auth/data/models/auth_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Auth defensive model parsing', () {
    test('handles empty, partial, and unknown JSON keys without crashing', () {
      final profile = AdminProfile.fromJson(<String, dynamic>{'extra': 123});
      expect(profile.id, '');
      expect(profile.email, '');
      expect(profile.roles, isEmpty);

      final challenge = AdminLoginChallenge.fromJson(null);
      expect(challenge.challengeToken, '');

      final pair = AdminTokenPair.fromJson(<String, dynamic>{
        'accessToken': 'a',
        'unknown': true,
      });
      expect(pair.accessToken, 'a');
      expect(pair.refreshToken, '');
      expect(pair.admin, isNull);
    });
  });

  group('MockAdminAuthRepository', () {
    test('accepts TOTP 123456 and rejects wrong TOTP', () async {
      final repo = MockAdminAuthRepository(simulatedDelay: Duration.zero);
      final login = await repo.login(
        email: 'dev@voice.example',
        password: 'password123',
      );
      expect(login, isA<AdminSuccess<AdminLoginChallenge>>());
      final chal = (login as AdminSuccess<AdminLoginChallenge>).value.challengeToken;

      final badTotp = await repo.verifyMfa(
        challengeToken: chal,
        totpCode: '000000',
      );
      expect(badTotp, isA<AdminError<AdminTokenPair>>());

      final okTotp = await repo.verifyMfa(
        challengeToken: chal,
        totpCode: '123456',
      );
      expect(okTotp, isA<AdminSuccess<AdminTokenPair>>());
    });

    test('locks account (423) after 5 failed attempts', () async {
      final repo = MockAdminAuthRepository(simulatedDelay: Duration.zero);
      for (var i = 0; i < 4; i++) {
        final r = await repo.login(
          email: 'bad@admin.local',
          password: 'password123',
        );
        expect(((r as AdminError).failure as AppFailure).statusCode, 401);
      }
      final fifth = await repo.login(
        email: 'bad@admin.local',
        password: 'password123',
      );
      expect(((fifth as AdminError).failure as AppFailure).statusCode, 423);
    });
  });

  group('AdminLoginScreen widget flow', () {
    testWidgets('two-step login succeeds with TOTP 123456', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            adminAuthRepositoryProvider.overrideWithValue(
              MockAdminAuthRepository(simulatedDelay: Duration.zero),
            ),
          ],
          child: const AdminAppShell(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('VOICE Sadhana Admin'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Admin Email'),
        'dev@voice.example',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'supersecret',
      );
      await tester.pump();
      await tester.tap(find.text('Continue to MFA'));
      await tester.pumpAndSettle();

      expect(find.text('6-digit TOTP Code'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, '6-digit TOTP Code'),
        '123456',
      );
      await tester.pump();
      await tester.tap(find.text('Verify & Sign In'));
      await tester.pumpAndSettle();

      expect(find.text('VOICE Sadhana Admin Console'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
