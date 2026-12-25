import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/admin_env.dart';
import 'in_memory_token_store.dart';

/// Auth endpoints that MUST bypass the 401 refresh interceptor to prevent
/// recursive retry loops.
const Set<String> kAdminAuthBypassPaths = <String>{
  '/admin/auth/login',
  '/admin/auth/mfa/verify',
  '/admin/auth/refresh',
  '/admin/auth/logout',
};

bool isAdminAuthBypassPath(String path) {
  final normalized = path.split('?').first;
  return kAdminAuthBypassPaths.any(
    (bypass) => normalized == bypass || normalized.endsWith(bypass),
  );
}

/// Callback invoked when the interceptor fails to refresh the access token and
/// has cleared in-memory tokens.
final adminSessionExpiredCallbackProvider =
    Provider<void Function()>((ref) => () {});

/// Builds the authenticated Admin [Dio] instance with a single-flight 401
/// refresh interceptor.
///
/// SECURITY RULE: Never attach a body/header logging interceptor. Never log
/// tokens, passwords, TOTP codes, or request bodies.
Dio createAdminDioClient({
  required InMemoryTokenStore tokenStore,
  required void Function() onSessionExpired,
  String? baseUrl,
  HttpClientAdapter? adapter,
}) {
  final resolvedBaseUrl = baseUrl ?? AdminEnv.apiBaseUrl;
  final dio = Dio(
    BaseOptions(
      baseUrl: resolvedBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 15),
      contentType: Headers.jsonContentType,
    ),
  );
  if (adapter != null) {
    dio.httpClientAdapter = adapter;
  }

  // Dedicated bare client for refresh requests (never runs the interceptor).
  final refreshDio = Dio(
    BaseOptions(
      baseUrl: resolvedBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      contentType: Headers.jsonContentType,
    ),
  );
  if (adapter != null) {
    refreshDio.httpClientAdapter = adapter;
  }

  dio.interceptors.add(
    AdminAuthInterceptor(
      dio: dio,
      refreshDio: refreshDio,
      tokenStore: tokenStore,
      onSessionExpired: onSessionExpired,
    ),
  );
  return dio;
}

/// Attaches `Authorization: Bearer <accessToken>`, bypasses auth endpoints,
/// performs single-flight refresh via `POST /admin/auth/refresh` on 401,
/// retries the failed request once, and clears memory + expires session if
/// refresh fails.
class AdminAuthInterceptor extends Interceptor {
  AdminAuthInterceptor({
    required this.dio,
    required this.refreshDio,
    required this.tokenStore,
    required this.onSessionExpired,
  });

  final Dio dio;
  final Dio refreshDio;
  final InMemoryTokenStore tokenStore;
  final void Function() onSessionExpired;

  Completer<String?>? _refreshCompleter;

  static const String _retriedKey = '__adminAuthRetried';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!isAdminAuthBypassPath(options.path)) {
      final access = tokenStore.accessToken;
      if (access != null && access.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $access';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final status = err.response?.statusCode;
    final options = err.requestOptions;

    if (status != 401 ||
        isAdminAuthBypassPath(options.path) ||
        options.extra[_retriedKey] == true) {
      handler.next(err);
      return;
    }

    final refreshToken = tokenStore.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      tokenStore.clear();
      onSessionExpired();
      handler.next(err);
      return;
    }

    final newAccessToken = await _singleFlightRefresh(refreshToken);
    if (newAccessToken == null || newAccessToken.isEmpty) {
      tokenStore.clear();
      onSessionExpired();
      handler.next(err);
      return;
    }

    try {
      final retryOptions = options.copyWith(
        headers: <String, dynamic>{
          ...options.headers,
          'Authorization': 'Bearer $newAccessToken',
        },
        extra: <String, dynamic>{
          ...options.extra,
          _retriedKey: true,
        },
      );
      final retryResponse = await dio.fetch<dynamic>(retryOptions);
      handler.resolve(retryResponse);
    } on DioException catch (retryErr) {
      handler.next(retryErr);
    }
  }

  Future<String?> _singleFlightRefresh(String refreshToken) async {
    final inFlight = _refreshCompleter;
    if (inFlight != null) {
      return inFlight.future;
    }

    final completer = Completer<String?>();
    _refreshCompleter = completer;

    try {
      final response = await refreshDio.post<Map<String, dynamic>>(
        '/admin/auth/refresh',
        data: <String, dynamic>{'refreshToken': refreshToken},
      );
      final body = response.data;
      final rawData = body?['data'];
      final Map<String, dynamic>? payload = rawData is Map
          ? rawData.map((k, v) => MapEntry(k.toString(), v))
          : body;

      final nextAccess = payload?['accessToken']?.toString();
      final nextRefresh = payload?['refreshToken']?.toString() ?? refreshToken;

      if (nextAccess != null && nextAccess.isNotEmpty) {
        tokenStore.saveTokens(
          accessToken: nextAccess,
          refreshToken: nextRefresh,
        );
        completer.complete(nextAccess);
        return nextAccess;
      }
      completer.complete(null);
      return null;
    } catch (_) {
      completer.complete(null);
      return null;
    } finally {
      _refreshCompleter = null;
    }
  }
}

final adminDioProvider = Provider<Dio>((ref) {
  final tokenStore = ref.watch(inMemoryTokenStoreProvider);
  final onExpired = ref.watch(adminSessionExpiredCallbackProvider);
  return createAdminDioClient(
    tokenStore: tokenStore,
    onSessionExpired: onExpired,
  );
});
