import 'dart:async';
import 'dart:typed_data';

import 'package:admin_web/core/error/app_failure.dart';
import 'package:admin_web/core/network/admin_dio_client.dart';
import 'package:admin_web/core/network/api_response.dart';
import 'package:admin_web/core/network/in_memory_token_store.dart';
import 'package:admin_web/core/router/admin_router.dart';
import 'package:admin_web/core/utils/idle_timeout_guard.dart';
import 'package:admin_web/core/utils/validators.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      _handler(options);
}

void main() {
  group('InMemoryTokenStore', () {
    test('stores and clears tokens strictly in memory', () {
      final store = InMemoryTokenStore();
      expect(store.hasTokens, isFalse);

      store.saveChallengeToken('chal-1');
      expect(store.challengeToken, 'chal-1');

      store.saveTokens(accessToken: 'acc-1', refreshToken: 'ref-1');
      expect(store.hasTokens, isTrue);
      expect(store.challengeToken, isNull);

      store.clear();
      expect(store.hasTokens, isFalse);
      expect(store.accessToken, isNull);
      expect(store.refreshToken, isNull);
    });
  });

  group('AdminAuthInterceptor', () {
    const jsonHeaders = <String, List<String>>{
      Headers.contentTypeHeader: <String>['application/json'],
    };

    test('attaches Bearer token and bypasses auth endpoints', () async {
      final seenAuth = <String, String?>{};
      final store = InMemoryTokenStore()
        ..saveTokens(accessToken: 'acc-1', refreshToken: 'ref-1');
      var expiredCalled = false;

      final dio = createAdminDioClient(
        tokenStore: store,
        onSessionExpired: () => expiredCalled = true,
        adapter: _FakeAdapter((options) async {
          seenAuth[options.path] = options.headers['Authorization']?.toString();
          return ResponseBody.fromString(
            '{"success":true,"message":"OK","data":{}}',
            200,
            headers: jsonHeaders,
          );
        }),
      );

      await dio.get<Map<String, dynamic>>('/admin/me');
      await dio.post<Map<String, dynamic>>('/admin/auth/login');
      await dio.post<Map<String, dynamic>>('/admin/auth/mfa/verify');
      await dio.post<Map<String, dynamic>>('/admin/auth/refresh');
      await dio.post<Map<String, dynamic>>('/admin/auth/logout');

      expect(seenAuth['/admin/me'], 'Bearer acc-1');
      expect(seenAuth['/admin/auth/login'], isNull);
      expect(seenAuth['/admin/auth/mfa/verify'], isNull);
      expect(seenAuth['/admin/auth/refresh'], isNull);
      expect(seenAuth['/admin/auth/logout'], isNull);
      expect(expiredCalled, isFalse);
    });

    test('single-flight refreshes once on concurrent 401s and retries', () async {
      final store = InMemoryTokenStore()
        ..saveTokens(accessToken: 'expired', refreshToken: 'ref-1');
      var refreshCalls = 0;
      var expiredCalled = false;

      final dio = createAdminDioClient(
        tokenStore: store,
        onSessionExpired: () => expiredCalled = true,
        adapter: _FakeAdapter((options) async {
          if (options.path == '/admin/auth/refresh') {
            refreshCalls++;
            await Future<void>.delayed(const Duration(milliseconds: 25));
            return ResponseBody.fromString(
              '{"success":true,"message":"OK","data":{"accessToken":"fresh","refreshToken":"ref-2"}}',
              200,
              headers: jsonHeaders,
            );
          }
          if (options.headers['Authorization'] == 'Bearer expired') {
            return ResponseBody.fromString(
              '{"status":401,"detail":"Token expired"}',
              401,
              headers: jsonHeaders,
            );
          }
          return ResponseBody.fromString(
            '{"success":true,"message":"OK","data":{"ok":true}}',
            200,
            headers: jsonHeaders,
          );
        }),
      );

      final results = await Future.wait([
        dio.get<Map<String, dynamic>>('/admin/dashboard'),
        dio.get<Map<String, dynamic>>('/admin/me'),
      ]);

      expect(refreshCalls, 1);
      expect(store.accessToken, 'fresh');
      expect(store.refreshToken, 'ref-2');
      expect(expiredCalled, isFalse);
      expect(results[0].statusCode, 200);
      expect(results[1].statusCode, 200);
    });

    test('clears tokens and triggers logout callback when refresh fails', () async {
      final store = InMemoryTokenStore()
        ..saveTokens(accessToken: 'expired', refreshToken: 'bad-ref');
      var expiredCalls = 0;

      final dio = createAdminDioClient(
        tokenStore: store,
        onSessionExpired: () => expiredCalls++,
        adapter: _FakeAdapter((options) async {
          if (options.path == '/admin/auth/refresh') {
            return ResponseBody.fromString(
              '{"status":401,"detail":"Invalid refresh token"}',
              401,
              headers: jsonHeaders,
            );
          }
          return ResponseBody.fromString(
            '{"status":401,"detail":"Unauthorized"}',
            401,
            headers: jsonHeaders,
          );
        }),
      );

      await expectLater(
        () => dio.get<Map<String, dynamic>>('/admin/dashboard'),
        throwsA(isA<DioException>()),
      );
      expect(expiredCalls, 1);
      expect(store.hasTokens, isFalse);
    });
  });

  group('AppFailure & ApiEnvelope', () {
    test('parses RFC 9457 problem+json and Retry-After header', () {
      final err = AppFailure.fromProblemJson(
        <String, dynamic>{
          'type': 'about:blank',
          'title': 'Validation Failed',
          'status': 400,
          'detail': 'Reason too short',
          'code': 'VALIDATION_ERROR',
          'errors': [
            {'field': 'reason', 'message': 'Must be >= 10 chars'},
          ],
        },
        retryAfterSeconds: 30,
      );
      expect(err.statusCode, 400);
      expect(err.code, 'VALIDATION_ERROR');
      expect(err.fieldErrors['reason'], 'Must be >= 10 chars');
      expect(err.retryAfterSeconds, 30);

      expect(
        AppFailure.friendlyMessageForStatus(423),
        contains('locked after 5 failed attempts'),
      );
      expect(
        AppFailure.friendlyMessageForStatus(429, retryAfterSeconds: 12),
        contains('12 seconds'),
      );
      expect(
        AppFailure.friendlyMessageForStatus(409),
        contains('already updated'),
      );
    });

    test('defensively parses PaginationMeta', () {
      final empty = PaginationMeta.fromJson(null);
      expect(empty.page, 0);
      expect(empty.size, 20);
      expect(empty.totalPages, 1);
    });
  });

  group('AdminValidators', () {
    test('enforces contract minimums and formats', () {
      expect(AdminValidators.overrideReason('short'), isNotNull);
      expect(AdminValidators.overrideReason('1234567890'), isNull);

      expect(AdminValidators.standardReason('1234'), isNotNull);
      expect(AdminValidators.standardReason('12345'), isNull);

      expect(AdminValidators.totpCode('12345'), isNotNull);
      expect(AdminValidators.totpCode('12345a'), isNotNull);
      expect(AdminValidators.totpCode('123456'), isNull);

      expect(AdminValidators.centreCode('A'), isNotNull);
      expect(AdminValidators.centreCode('GGD'), isNull);
      expect(AdminValidators.centreCode('ABCDEFGHIJK'), isNotNull);

      expect(AdminValidators.semver('1.2'), isNotNull);
      expect(AdminValidators.semver('1.2.0'), isNull);
      expect(AdminValidators.semver('1.2.0-beta.1'), isNull);
    });
  });

  group('Router redirect & IdleTimeoutController', () {
    test('guards unauthenticated routes and redirects signed-in from login', () {
      expect(
        computeAdminRedirect(isAuthenticated: false, location: '/dashboard'),
        '/login',
      );
      expect(
        computeAdminRedirect(isAuthenticated: false, location: '/login?reason=idle'),
        isNull,
      );
      expect(
        computeAdminRedirect(isAuthenticated: true, location: '/login'),
        '/dashboard',
      );
      expect(
        computeAdminRedirect(isAuthenticated: true, location: '/centres'),
        isNull,
      );
    });

    test('fires callback after idle duration', () async {
      var timedOut = false;
      final ctrl = IdleTimeoutController(
        duration: const Duration(milliseconds: 40),
        onTimeout: () => timedOut = true,
      );
      ctrl.start();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      ctrl.reset();
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(timedOut, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 35));
      expect(timedOut, isTrue);
      ctrl.dispose();
    });
  });
}
