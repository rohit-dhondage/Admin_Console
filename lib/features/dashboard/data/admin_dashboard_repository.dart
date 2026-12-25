import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/admin_env.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/network/admin_dio_client.dart';
import '../../../core/network/api_response.dart';
import 'models/dashboard_models.dart';

abstract interface class AdminDashboardRepository {
  /// `GET /admin/dashboard`
  Future<AdminResult<AdminDashboardSummary>> fetchDashboard();
}

class MockAdminDashboardRepository implements AdminDashboardRepository {
  MockAdminDashboardRepository({
    this.simulatedDelay = const Duration(milliseconds: 100),
  });

  final Duration simulatedDelay;

  @override
  Future<AdminResult<AdminDashboardSummary>> fetchDashboard() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
    return AdminSuccess<AdminDashboardSummary>(
      AdminDashboardSummary(
        pendingTotal: 11,
        pendingOlderThan7Days: 3,
        pendingByType: const <PendingRequestBucket>[
          PendingRequestBucket(
            type: 'DEVOTEE_REGISTRATION',
            count: 4,
            olderThan7DaysCount: 1,
            maxAgeDays: 9,
          ),
          PendingRequestBucket(
            type: 'PREACHER_ONBOARDING',
            count: 2,
            olderThan7DaysCount: 1,
            maxAgeDays: 11,
          ),
          PendingRequestBucket(
            type: 'CENTRE_TRANSFER',
            count: 2,
            olderThan7DaysCount: 0,
            maxAgeDays: 4,
          ),
          PendingRequestBucket(
            type: 'COUNSELLOR_CHANGE',
            count: 1,
            olderThan7DaysCount: 1,
            maxAgeDays: 8,
          ),
          PendingRequestBucket(
            type: 'RESIDENCE_STATUS_CHANGE',
            count: 1,
            olderThan7DaysCount: 0,
            maxAgeDays: 3,
          ),
          PendingRequestBucket(
            type: 'ACCOUNT_DELETION',
            count: 1,
            olderThan7DaysCount: 0,
            maxAgeDays: 2,
          ),
        ],
        centresWithoutHeadPreacher: 1,
        centresWithoutIm: 1,
        lastJobName: 'sadhana_weekly_lock_job',
        lastJobStatus: 'SUCCEEDED',
        lastJobRanAt: DateTime.now().toUtc().subtract(const Duration(hours: 3)),
      ),
    );
  }
}

class DioAdminDashboardRepository implements AdminDashboardRepository {
  DioAdminDashboardRepository(this._dio);

  final Dio _dio;

  @override
  Future<AdminResult<AdminDashboardSummary>> fetchDashboard() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/admin/dashboard');
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminDashboardSummary.fromJson,
      );
      return AdminSuccess<AdminDashboardSummary>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminDashboardSummary>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminDashboardSummary>(
        AppFailure(message: 'Unable to load admin dashboard.'),
      );
    }
  }
}

final adminDashboardRepositoryProvider =
    Provider<AdminDashboardRepository>((ref) {
  if (AdminEnv.useMock) return MockAdminDashboardRepository();
  return DioAdminDashboardRepository(ref.watch(adminDioProvider));
});
