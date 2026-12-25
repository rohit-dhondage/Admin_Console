/// Validation helpers enforcing the exact constraints in `admin-openapi.yaml` (v0.5.0).
abstract final class AdminValidators {
  static const int minOverrideReasonLength = 10;
  static const int minStandardReasonLength = 5;
  static const int minPasswordLength = 8;
  static const int minCentreCodeLength = 2;
  static const int maxCentreCodeLength = 10;

  static final RegExp _totpPattern = RegExp(r'^[0-9]{6}$');
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _semverPattern = RegExp(
    r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$',
  );

  static String? email(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Email is required.';
    if (!_emailPattern.hasMatch(trimmed)) return 'Enter a valid email address.';
    return null;
  }

  static String? password(String? value) {
    final raw = value ?? '';
    if (raw.length < minPasswordLength) {
      return 'Password must be at least $minPasswordLength characters.';
    }
    return null;
  }

  static String? totpCode(String? value) {
    final trimmed = value?.trim() ?? '';
    if (!_totpPattern.hasMatch(trimmed)) {
      return 'Enter the 6-digit authenticator code.';
    }
    return null;
  }

  static String? overrideReason(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length < minOverrideReasonLength) {
      return 'Override reason must be at least $minOverrideReasonLength characters.';
    }
    return null;
  }

  static String? standardReason(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length < minStandardReasonLength) {
      return 'Reason must be at least $minStandardReasonLength characters.';
    }
    return null;
  }

  static String? centreCode(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length < minCentreCodeLength ||
        trimmed.length > maxCentreCodeLength) {
      return 'Centre code must be $minCentreCodeLength–$maxCentreCodeLength characters.';
    }
    return null;
  }

  static String? nonEmpty(String? value, String label) {
    if ((value?.trim() ?? '').isEmpty) return '$label is required.';
    return null;
  }

  static String? semver(String? value) {
    final trimmed = value?.trim() ?? '';
    if (!_semverPattern.hasMatch(trimmed)) {
      return 'Use semantic version format (e.g. 1.2.0).';
    }
    return null;
  }

  static bool isValidOverrideReason(String value) =>
      overrideReason(value) == null;

  static bool isValidStandardReason(String value) =>
      standardReason(value) == null;
}
