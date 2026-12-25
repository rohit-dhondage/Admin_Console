import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/admin_env.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/network/admin_dio_client.dart';
import '../../../core/network/api_response.dart';
import 'models/request_models.dart';

abstract interface class AdminRequestsRepository {
  /// `GET /admin/requests`
  Future<AdminResult<List<AdminRequestItem>>> fetchRequests({
    String? type,
    String? status,
    String? centreId,
    int? olderThanDays,
    int page = 0,
    int size = 20,
  });

  /// `GET /admin/requests/{type}/{id}`
  Future<AdminResult<AdminRequestItem>> fetchRequestDetail({
    required String type,
    required String id,
  });

  /// `POST /admin/requests/{type}/{id}/decision`
  Future<AdminResult<AdminRequestItem>> decideRequest({
    required String type,
    required String id,
    required String decision,
    required String reason,
    required bool emergency,
  });
}

class MockAdminRequestsRepository implements AdminRequestsRepository {
  MockAdminRequestsRepository({
    this.simulatedDelay = const Duration(milliseconds: 100),
  });

  final Duration simulatedDelay;
  final List<AdminRequestItem> _items = <AdminRequestItem>[
    AdminRequestItem(
      id: 'req-101',
      type: 'DEVOTEE_REGISTRATION',
      status: 'PENDING',
      centreId: 'c-ggd',
      centreName: 'GGD VOICE',
      requesterName: 'Rohan Sharma',
      summary: 'New devotee registration awaiting preacher approval.',
      ageDays: 9,
      overrideAllowed: true,
      overrideReasons: const <String>['Pending more than 7 days'],
      createdAt: DateTime.now().toUtc().subtract(const Duration(days: 9)),
    ),
    AdminRequestItem(
      id: 'req-102',
      type: 'PREACHER_ONBOARDING',
      status: 'PENDING',
      centreId: 'c-nyc',
      centreName: 'Narhe Youth Center',
      requesterName: 'HG Nityananda Pr',
      summary: 'First preacher onboarding for Narhe Youth Center.',
      ageDays: 11,
      overrideAllowed: true,
      overrideReasons: const <String>[
        'No eligible approver',
        'Pending more than 7 days',
      ],
      createdAt: DateTime.now().toUtc().subtract(const Duration(days: 11)),
    ),
    AdminRequestItem(
      id: 'req-103',
      type: 'ACCOUNT_DELETION',
      status: 'PENDING',
      centreId: 'c-ggd',
      centreName: 'GGD VOICE',
      requesterName: 'Arjun Patel',
      summary: 'User requested account deletion & anonymisation.',
      ageDays: 2,
      overrideAllowed: false,
      overrideReason: 'Within 7-day SLA — use emergency only if urgent.',
      createdAt: DateTime.now().toUtc().subtract(const Duration(days: 2)),
    ),
  ];

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  @override
  Future<AdminResult<List<AdminRequestItem>>> fetchRequests({
    String? type,
    String? status,
    String? centreId,
    int? olderThanDays,
    int page = 0,
    int size = 20,
  }) async {
    await _delay();
    final filtered = _items.where((r) {
      if (type != null && type.isNotEmpty && r.type != type) return false;
      if (status != null &&
          status.isNotEmpty &&
          r.status.toUpperCase() != status.toUpperCase()) {
        return false;
      }
      if (centreId != null && centreId.isNotEmpty && r.centreId != centreId) {
        return false;
      }
      if (olderThanDays != null && (r.ageDays ?? 0) < olderThanDays) {
        return false;
      }
      return true;
    }).toList(growable: false);

    return AdminSuccess<List<AdminRequestItem>>(
      filtered,
      meta: PaginationMeta(
        page: page,
        size: size,
        totalElements: filtered.length,
        totalPages: filtered.isEmpty ? 1 : ((filtered.length + size - 1) ~/ size),
      ),
    );
  }

  @override
  Future<AdminResult<AdminRequestItem>> fetchRequestDetail({
    required String type,
    required String id,
  }) async {
    await _delay();
    final found = _items.where((r) => r.id == id && r.type == type).firstOrNull;
    if (found == null) {
      return const AdminError<AdminRequestItem>(
        AppFailure(statusCode: 404, message: 'Request not found.'),
      );
    }
    return AdminSuccess<AdminRequestItem>(found);
  }

  @override
  Future<AdminResult<AdminRequestItem>> decideRequest({
    required String type,
    required String id,
    required String decision,
    required String reason,
    required bool emergency,
  }) async {
    await _delay();
    final idx = _items.indexWhere((r) => r.id == id && r.type == type);
    if (idx == -1) {
      return const AdminError<AdminRequestItem>(
        AppFailure(statusCode: 404, message: 'Request not found.'),
      );
    }
    if (!_items[idx].isPending) {
      return AdminError<AdminRequestItem>(
        AppFailure(
          statusCode: 409,
          code: 'ALREADY_DECIDED',
          message: AppFailure.friendlyMessageForStatus(409),
        ),
      );
    }
    final updated = _items[idx].copyWith(
      status: decision == 'APPROVE' ? 'APPROVED' : 'REJECTED',
      decidedAt: DateTime.now().toUtc(),
      decidedBy: 'Lead Developer',
      decisionReason: reason.trim(),
    );
    _items[idx] = updated;
    return AdminSuccess<AdminRequestItem>(updated);
  }
}

class DioAdminRequestsRepository implements AdminRequestsRepository {
  DioAdminRequestsRepository(this._dio);

  final Dio _dio;

  @override
  Future<AdminResult<List<AdminRequestItem>>> fetchRequests({
    String? type,
    String? status,
    String? centreId,
    int? olderThanDays,
    int page = 0,
    int size = 20,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/admin/requests',
        queryParameters: <String, dynamic>{
          if (type != null && type.isNotEmpty) 'type': type,
          if (status != null && status.isNotEmpty) 'status': status,
          if (centreId != null && centreId.isNotEmpty) 'centreId': centreId,
          'olderThanDays': ?olderThanDays,
          'page': page,
          'size': size.clamp(1, 100),
        },
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        (raw) => (raw is List ? raw : const <dynamic>[])
            .map(AdminRequestItem.fromJson)
            .toList(growable: false),
      );
      return AdminSuccess<List<AdminRequestItem>>(
        wrapped.data,
        meta: wrapped.meta,
      );
    } on DioException catch (err) {
      return AdminError<List<AdminRequestItem>>(
        AppFailure.fromDioException(err),
      );
    } catch (_) {
      return const AdminError<List<AdminRequestItem>>(
        AppFailure(message: 'Unable to load requests.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminRequestItem>> fetchRequestDetail({
    required String type,
    required String id,
  }) async {
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/admin/requests/$type/$id');
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminRequestItem.fromJson,
      );
      return AdminSuccess<AdminRequestItem>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminRequestItem>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminRequestItem>(
        AppFailure(message: 'Unable to load request details.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminRequestItem>> decideRequest({
    required String type,
    required String id,
    required String decision,
    required String reason,
    required bool emergency,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/requests/$type/$id/decision',
        data: <String, dynamic>{
          'decision': decision,
          'reason': reason.trim(),
          'emergency': emergency,
        },
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminRequestItem.fromJson,
      );
      return AdminSuccess<AdminRequestItem>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminRequestItem>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminRequestItem>(
        AppFailure(message: 'Unable to submit override decision.'),
      );
    }
  }
}

final adminRequestsRepositoryProvider =
    Provider<AdminRequestsRepository>((ref) {
  if (AdminEnv.useMock) return MockAdminRequestsRepository();
  return DioAdminRequestsRepository(ref.watch(adminDioProvider));
});
