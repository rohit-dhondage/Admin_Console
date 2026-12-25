import 'package:dio/dio.dart';

/// RFC 9457 Problem Details field-level validation error.
class FieldValidationError {
  const FieldValidationError({
    required this.field,
    required this.message,
  });

  final String field;
  final String message;

  static FieldValidationError? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final field = raw['field']?.toString() ?? '';
    final message = raw['message']?.toString() ?? '';
    if (field.isEmpty && message.isEmpty) return null;
    return FieldValidationError(field: field, message: message);
  }
}

/// Unified failure type mapping RFC 9457 `application/problem+json` responses
/// and network errors across the Admin Web Console.
///
/// Never includes sensitive request payloads, passwords, TOTP codes, or tokens.
class AppFailure implements Exception {
  const AppFailure({
    required this.message,
    this.statusCode,
    this.code,
    this.title,
    this.type,
    this.instance,
    this.fieldErrors = const <String, String>{},
    this.retryAfterSeconds,
    this.isOffline = false,
  });

  final String message;
  final int? statusCode;
  final String? code;
  final String? title;
  final String? type;
  final String? instance;
  final Map<String, String> fieldErrors;
  final int? retryAfterSeconds;
  final bool isOffline;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isLocked => statusCode == 423;
  bool get isRateLimited => statusCode == 429;

  /// Parses an RFC 9457 `problem+json` map defensively.
  factory AppFailure.fromProblemJson(
    Map<String, dynamic> json, {
    int? fallbackStatus,
    int? retryAfterSeconds,
  }) {
    final status = (json['status'] as num?)?.toInt() ?? fallbackStatus;
    final code = json['code']?.toString();
    final title = json['title']?.toString();
    final detail = json['detail']?.toString();
    final type = json['type']?.toString();
    final instance = json['instance']?.toString();

    final errorsMap = <String, String>{};
    final rawErrors = json['errors'];
    if (rawErrors is List) {
      for (final item in rawErrors) {
        final parsed = FieldValidationError.tryParse(item);
        if (parsed != null && parsed.field.isNotEmpty) {
          errorsMap[parsed.field] = parsed.message;
        }
      }
    }

    final friendly = (detail != null && detail.trim().isNotEmpty)
        ? detail.trim()
        : friendlyMessageForStatus(status, retryAfterSeconds: retryAfterSeconds);

    return AppFailure(
      message: friendly,
      statusCode: status,
      code: code,
      title: title,
      type: type,
      instance: instance,
      fieldErrors: errorsMap,
      retryAfterSeconds: retryAfterSeconds,
    );
  }

  /// Maps a [DioException] safely into [AppFailure] without leaking headers or
  /// request bodies.
  factory AppFailure.fromDioException(DioException error) {
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return const AppFailure(
        message: 'Unable to reach the admin server. Check your connection and try again.',
        isOffline: true,
      );
    }

    final response = error.response;
    final status = response?.statusCode;
    final retryAfter = parseRetryAfterSeconds(
      response?.headers.value('retry-after'),
    );

    final data = response?.data;
    if (data is Map) {
      final casted = data.map((k, v) => MapEntry(k.toString(), v));
      return AppFailure.fromProblemJson(
        casted,
        fallbackStatus: status,
        retryAfterSeconds: retryAfter,
      );
    }

    return AppFailure(
      message: friendlyMessageForStatus(status, retryAfterSeconds: retryAfter),
      statusCode: status,
      retryAfterSeconds: retryAfter,
    );
  }

  /// Parses `Retry-After` as integer seconds (defensive fallback to null).
  static int? parseRetryAfterSeconds(String? headerValue) {
    if (headerValue == null) return null;
    final trimmed = headerValue.trim();
    final seconds = int.tryParse(trimmed);
    if (seconds != null && seconds >= 0) return seconds;
    return null;
  }

  /// Friendly fallback copy for HTTP status codes required by the Admin Console.
  static String friendlyMessageForStatus(
    int? status, {
    int? retryAfterSeconds,
  }) {
    return switch (status) {
      400 => 'The request contains invalid values. Review the highlighted fields.',
      401 => 'Invalid credentials or your session has expired. Please sign in again.',
      403 => 'You do not have permission to perform this admin action.',
      404 => 'The requested record could not be found.',
      409 => 'Conflict: this record was already updated or decided by someone else. Refresh and try again.',
      423 => 'Account temporarily locked after 5 failed attempts. Wait before trying again.',
      429 => retryAfterSeconds != null
          ? 'Too many requests. Please wait $retryAfterSeconds second${retryAfterSeconds == 1 ? '' : 's'} before retrying.'
          : 'Too many requests. Please wait a moment before retrying.',
      int s when s >= 500 => 'A server error occurred ($s). Please try again shortly.',
      _ => 'An unexpected error occurred. Please try again.',
    };
  }

  @override
  String toString() => 'AppFailure(status: $statusCode, code: $code, message: $message)';
}
