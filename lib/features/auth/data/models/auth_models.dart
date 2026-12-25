import '../../../../core/utils/date_format_utils.dart';

/// ASSUMED SHAPE - TODO(contract)
/// `admin-openapi.yaml` (v0.5.0) omits response schemas for Admin Auth.
/// Confirm final field names with backend; only this file should need updates.
class AdminProfile {
  const AdminProfile({
    required this.id,
    required this.email,
    this.fullName,
    this.roles = const <String>[],
    this.lastLoginAt,
  });

  final String id;
  final String email;
  final String? fullName;
  final List<String> roles;
  final DateTime? lastLoginAt;

  String get displayName =>
      (fullName != null && fullName!.trim().isNotEmpty) ? fullName! : email;

  factory AdminProfile.fromJson(Object? raw) {
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final rawRoles = map['roles'];
    return AdminProfile(
      id: map['id']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      fullName: map['fullName']?.toString(),
      roles: rawRoles is List
          ? rawRoles.map((e) => e.toString()).toList(growable: false)
          : const <String>[],
      lastLoginAt: AdminDateFormatUtils.tryParseUtc(map['lastLoginAt']),
    );
  }
}

/// ASSUMED SHAPE - TODO(contract)
/// Response from `POST /admin/auth/login`.
class AdminLoginChallenge {
  const AdminLoginChallenge({
    required this.challengeToken,
    this.expiresAt,
  });

  final String challengeToken;
  final DateTime? expiresAt;

  factory AdminLoginChallenge.fromJson(Object? raw) {
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return AdminLoginChallenge(
      challengeToken: map['challengeToken']?.toString() ?? '',
      expiresAt: AdminDateFormatUtils.tryParseUtc(map['expiresAt']),
    );
  }
}

/// ASSUMED SHAPE - TODO(contract)
/// Response from `POST /admin/auth/mfa/verify` and `POST /admin/auth/refresh`.
class AdminTokenPair {
  const AdminTokenPair({
    required this.accessToken,
    required this.refreshToken,
    this.expiresInSeconds,
    this.admin,
  });

  final String accessToken;
  final String refreshToken;
  final int? expiresInSeconds;
  final AdminProfile? admin;

  factory AdminTokenPair.fromJson(Object? raw) {
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return AdminTokenPair(
      accessToken: map['accessToken']?.toString() ?? '',
      refreshToken: map['refreshToken']?.toString() ?? '',
      expiresInSeconds: (map['expiresInSeconds'] as num?)?.toInt(),
      admin: map['admin'] is Map ? AdminProfile.fromJson(map['admin']) : null,
    );
  }
}
