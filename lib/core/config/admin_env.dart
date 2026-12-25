/// Compile-time environment configuration supplied via `--dart-define`.
///
/// Defaults:
/// - `USE_MOCK=true` until the Admin Spring Boot backend is deployed.
/// - `ADMIN_API_BASE_URL=http://localhost:8080/api/v1`
abstract final class AdminEnv {
  /// Switch between mock and real Dio repositories.
  static const bool useMock = bool.fromEnvironment(
    'USE_MOCK',
    defaultValue: true,
  );

  /// Backend API v1 base URL (no trailing slash).
  static const String apiBaseUrl = String.fromEnvironment(
    'ADMIN_API_BASE_URL',
    defaultValue: 'http://localhost:8080/api/v1',
  );
}

/// Security timing constants matching the Admin API specification.
abstract final class AdminSecurityConstants {
  /// Access token TTL documented by contract (15 minutes).
  static const Duration accessTokenLifetime = Duration(minutes: 15);

  /// Refresh token TTL documented by contract (12 hours).
  static const Duration refreshTokenLifetime = Duration(hours: 12);

  /// Inactivity timeout signing out the admin session.
  static const Duration idleTimeout = Duration(minutes: 15);
}
