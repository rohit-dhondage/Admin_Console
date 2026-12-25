import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/admin_env.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/network/admin_dio_client.dart';
import '../../../core/network/api_response.dart';
import 'models/app_config_models.dart';

abstract interface class AdminAppConfigRepository {
  /// `GET /admin/app-config`
  Future<AdminResult<AdminAppConfig>> fetchAppConfig();

  /// `PUT /admin/app-config`
  Future<AdminResult<AdminAppConfig>> updateAppConfig({
    required String minimumAppVersion,
    required bool maintenanceMode,
    String? maintenanceMessage,
  });
}

class MockAdminAppConfigRepository implements AdminAppConfigRepository {
  MockAdminAppConfigRepository({
    this.simulatedDelay = const Duration(milliseconds: 100),
  });

  final Duration simulatedDelay;
  AdminAppConfig _config = AdminAppConfig(
    minimumAppVersion: '1.0.0',
    maintenanceMode: false,
    maintenanceMessage: null,
    updatedAt: DateTime.utc(2026, 12, 20, 10, 30),
    updatedBy: 'Lead Developer',
  );

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  @override
  Future<AdminResult<AdminAppConfig>> fetchAppConfig() async {
    await _delay();
    return AdminSuccess<AdminAppConfig>(_config);
  }

  @override
  Future<AdminResult<AdminAppConfig>> updateAppConfig({
    required String minimumAppVersion,
    required bool maintenanceMode,
    String? maintenanceMessage,
  }) async {
    await _delay();
    final trimmedMessage = maintenanceMessage?.trim();
    _config = AdminAppConfig(
      minimumAppVersion: minimumAppVersion.trim(),
      maintenanceMode: maintenanceMode,
      maintenanceMessage:
          (trimmedMessage != null && trimmedMessage.isNotEmpty)
              ? trimmedMessage
              : null,
      updatedAt: DateTime.now().toUtc(),
      updatedBy: 'Lead Developer',
    );
    return AdminSuccess<AdminAppConfig>(_config);
  }
}

class DioAdminAppConfigRepository implements AdminAppConfigRepository {
  DioAdminAppConfigRepository(this._dio);

  final Dio _dio;

  @override
  Future<AdminResult<AdminAppConfig>> fetchAppConfig() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/admin/app-config');
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminAppConfig.fromJson,
      );
      return AdminSuccess<AdminAppConfig>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminAppConfig>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminAppConfig>(
        AppFailure(message: 'Unable to load app configuration.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminAppConfig>> updateAppConfig({
    required String minimumAppVersion,
    required bool maintenanceMode,
    String? maintenanceMessage,
  }) async {
    try {
      final trimmedMessage = maintenanceMessage?.trim();
      final response = await _dio.put<Map<String, dynamic>>(
        '/admin/app-config',
        data: <String, dynamic>{
          'minimumAppVersion': minimumAppVersion.trim(),
          'maintenanceMode': maintenanceMode,
          'maintenanceMessage':
              (trimmedMessage != null && trimmedMessage.isNotEmpty)
                  ? trimmedMessage
                  : null,
        },
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminAppConfig.fromJson,
      );
      return AdminSuccess<AdminAppConfig>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminAppConfig>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminAppConfig>(
        AppFailure(message: 'Unable to update app configuration.'),
      );
    }
  }
}

final adminAppConfigRepositoryProvider = Provider<AdminAppConfigRepository>((ref) {
  if (AdminEnv.useMock) return MockAdminAppConfigRepository();
  return DioAdminAppConfigRepository(ref.watch(adminDioProvider));
});
