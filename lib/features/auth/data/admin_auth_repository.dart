import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/admin_env.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/network/admin_dio_client.dart';
import '../../../core/network/api_response.dart';
import 'models/auth_models.dart';

/// Repository contract matching Admin Auth in `admin-openapi.yaml` (v0.5.0).
abstract interface class AdminAuthRepository {
  /// `POST /admin/auth/login`
  Future<AdminResult<AdminLoginChallenge>> login({
    required String email,
    required String password,
  });

  /// `POST /admin/auth/mfa/verify`
  Future<AdminResult<AdminTokenPair>> verifyMfa({
    required String challengeToken,
    required String totpCode,
  });

  /// `POST /admin/auth/refresh`
  Future<AdminResult<AdminTokenPair>> refresh({
    required String refreshToken,
  });

  /// `POST /admin/auth/logout`
  Future<AdminResult<void>> logout({
    required String refreshToken,
  });

  /// `GET /admin/me`
  Future<AdminResult<AdminProfile>> fetchMe();
}

/// Mock auth repository:
/// - Any valid email + password (>=8 chars) issues a challenge (except
///   `locked@admin.local`, or after 5 failed attempts, which returns `423`).
/// - TOTP `123456` succeeds; any other code fails with `401`.
class MockAdminAuthRepository implements AdminAuthRepository {
  MockAdminAuthRepository({
    this.simulatedDelay = const Duration(milliseconds: 120),
  });

  final Duration simulatedDelay;
  int _failedAttempts = 0;
  String? _lastEmail;

  static const String mockValidTotp = '123456';

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  @override
  Future<AdminResult<AdminLoginChallenge>> login({
    required String email,
    required String password,
  }) async {
    await _delay();
    final lower = email.trim().toLowerCase();
    if (lower == 'locked@admin.local' || _failedAttempts >= 5) {
      return AdminError<AdminLoginChallenge>(
        AppFailure(
          statusCode: 423,
          code: 'ACCOUNT_LOCKED',
          message: AppFailure.friendlyMessageForStatus(423),
        ),
      );
    }
    if (lower == 'bad@admin.local' || password.length < 8) {
      _failedAttempts++;
      if (_failedAttempts >= 5) {
        return AdminError<AdminLoginChallenge>(
          AppFailure(
            statusCode: 423,
            code: 'ACCOUNT_LOCKED',
            message: AppFailure.friendlyMessageForStatus(423),
          ),
        );
      }
      return const AdminError<AdminLoginChallenge>(
        AppFailure(
          statusCode: 401,
          code: 'INVALID_CREDENTIALS',
          message: 'Invalid email or password.',
        ),
      );
    }
    _failedAttempts = 0;
    _lastEmail = email.trim();
    return AdminSuccess<AdminLoginChallenge>(
      AdminLoginChallenge(
        challengeToken: 'mock-challenge-${DateTime.now().millisecondsSinceEpoch}',
        expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 5)),
      ),
    );
  }

  @override
  Future<AdminResult<AdminTokenPair>> verifyMfa({
    required String challengeToken,
    required String totpCode,
  }) async {
    await _delay();
    if (challengeToken.trim().isEmpty) {
      return const AdminError<AdminTokenPair>(
        AppFailure(
          statusCode: 401,
          message: 'MFA challenge expired. Please sign in again.',
        ),
      );
    }
    if (totpCode.trim() != mockValidTotp) {
      return const AdminError<AdminTokenPair>(
        AppFailure(
          statusCode: 401,
          code: 'INVALID_TOTP',
          message: 'Invalid 6-digit authenticator code. (In mock mode use 123456.)',
        ),
      );
    }
    return AdminSuccess<AdminTokenPair>(
      AdminTokenPair(
        accessToken: 'mock-admin-access-token',
        refreshToken: 'mock-admin-refresh-token',
        expiresInSeconds: 900,
        admin: AdminProfile(
          id: 'admin-0001',
          email: _lastEmail ?? 'developer@voice.example',
          fullName: 'Lead Developer',
          roles: const <String>['DEVELOPER_ADMIN'],
          lastLoginAt: DateTime.now().toUtc(),
        ),
      ),
    );
  }

  @override
  Future<AdminResult<AdminTokenPair>> refresh({
    required String refreshToken,
  }) async {
    await _delay();
    if (refreshToken.isEmpty) {
      return const AdminError<AdminTokenPair>(
        AppFailure(statusCode: 401, message: 'Refresh token missing.'),
      );
    }
    return AdminSuccess<AdminTokenPair>(
      AdminTokenPair(
        accessToken: 'mock-admin-access-refreshed',
        refreshToken: refreshToken,
        expiresInSeconds: 900,
      ),
    );
  }

  @override
  Future<AdminResult<void>> logout({required String refreshToken}) async {
    await _delay();
    return const AdminSuccess<void>(null);
  }

  @override
  Future<AdminResult<AdminProfile>> fetchMe() async {
    await _delay();
    return AdminSuccess<AdminProfile>(
      AdminProfile(
        id: 'admin-0001',
        email: _lastEmail ?? 'developer@voice.example',
        fullName: 'Lead Developer',
        roles: const <String>['DEVELOPER_ADMIN'],
        lastLoginAt: DateTime.now().toUtc(),
      ),
    );
  }
}

class DioAdminAuthRepository implements AdminAuthRepository {
  DioAdminAuthRepository(this._dio);

  final Dio _dio;

  @override
  Future<AdminResult<AdminLoginChallenge>> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/auth/login',
        data: <String, dynamic>{'email': email.trim(), 'password': password},
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminLoginChallenge.fromJson,
      );
      return AdminSuccess<AdminLoginChallenge>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminLoginChallenge>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminLoginChallenge>(
        AppFailure(message: 'Unexpected login error.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminTokenPair>> verifyMfa({
    required String challengeToken,
    required String totpCode,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/auth/mfa/verify',
        data: <String, dynamic>{
          'challengeToken': challengeToken,
          'totpCode': totpCode.trim(),
        },
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminTokenPair.fromJson,
      );
      return AdminSuccess<AdminTokenPair>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminTokenPair>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminTokenPair>(
        AppFailure(message: 'Unexpected MFA verification error.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminTokenPair>> refresh({
    required String refreshToken,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/auth/refresh',
        data: <String, dynamic>{'refreshToken': refreshToken},
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminTokenPair.fromJson,
      );
      return AdminSuccess<AdminTokenPair>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminTokenPair>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminTokenPair>(
        AppFailure(message: 'Unexpected refresh error.'),
      );
    }
  }

  @override
  Future<AdminResult<void>> logout({required String refreshToken}) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/admin/auth/logout',
        data: <String, dynamic>{'refreshToken': refreshToken},
      );
      return const AdminSuccess<void>(null);
    } on DioException catch (err) {
      return AdminError<void>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<void>(
        AppFailure(message: 'Unexpected logout error.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminProfile>> fetchMe() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/admin/me');
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminProfile.fromJson,
      );
      return AdminSuccess<AdminProfile>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminProfile>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminProfile>(
        AppFailure(message: 'Unexpected profile error.'),
      );
    }
  }
}

final adminAuthRepositoryProvider = Provider<AdminAuthRepository>((ref) {
  if (AdminEnv.useMock) {
    return MockAdminAuthRepository();
  }
  return DioAdminAuthRepository(ref.watch(adminDioProvider));
});
