import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/admin_env.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/network/admin_dio_client.dart';
import '../../../core/network/api_response.dart';
import 'models/user_models.dart';

abstract interface class AdminUsersRepository {
  /// `GET /admin/users?search=&page=&size=`
  Future<AdminResult<List<AdminUserItem>>> searchUsers({
    String? search,
    int page = 0,
    int size = 20,
  });

  /// `GET /admin/users/{id}`
  Future<AdminResult<AdminUserItem>> fetchUserDetail(String id);

  /// `POST /admin/users/{id}/suspend`
  Future<AdminResult<AdminUserItem>> suspendUser(String id, String reason);

  /// `POST /admin/users/{id}/reactivate`
  Future<AdminResult<AdminUserItem>> reactivateUser(String id, String reason);

  /// `POST /admin/users/{id}/deactivate` (anonymise / process account deletion)
  Future<AdminResult<AdminUserItem>> deactivateUser(String id, String reason);

  /// `POST /admin/users/{id}/force-logout`
  Future<AdminResult<void>> forceLogout(String id);

  /// `POST /admin/users/{id}/change-mobile`
  Future<AdminResult<AdminUserItem>> changeMobile(
    String id, {
    required String newMobileNumber,
    required String verificationToken,
    required String reason,
  });

  /// `POST /admin/users/{id}/role` (promote existing devotee to PREACHER)
  Future<AdminResult<AdminUserItem>> promoteToPreacher(
    String id,
    String reason,
  );

  /// `POST /admin/counsellor-reassignments`
  Future<AdminResult<BulkReassignResult>> bulkReassignCounsellees({
    required String fromCounsellorId,
    required String toCounsellorId,
    required String reason,
  });
}

class MockAdminUsersRepository implements AdminUsersRepository {
  MockAdminUsersRepository({
    this.simulatedDelay = const Duration(milliseconds: 100),
  });

  final Duration simulatedDelay;
  final List<AdminUserItem> _users = <AdminUserItem>[
    AdminUserItem(
      id: '00000000-0000-4000-8000-000000000001',
      uniqueId: 'GGD-00012',
      fullName: 'Arjuna Das',
      email: 'arjuna@example.com',
      mobileNumber: '+919876543210',
      role: 'DEVOTEE',
      isIm: false,
      accountStatus: 'ACTIVE',
      residenceStatus: 'ACTIVE_RESIDENT',
      centreId: 'c-ggd',
      centreName: 'GGD VOICE',
      groupName: 'Arjuna',
      counsellorName: 'HG Madhava Pr',
      createdAt: DateTime.utc(2026, 5, 10),
    ),
    AdminUserItem(
      id: '00000000-0000-4000-8000-000000000003',
      uniqueId: 'GGD-00007',
      fullName: 'Bhima Das',
      email: 'bhima@example.com',
      mobileNumber: '+919876543211',
      role: 'DEVOTEE',
      isIm: true,
      accountStatus: 'ACTIVE',
      residenceStatus: 'ACTIVE_RESIDENT',
      centreId: 'c-ggd',
      centreName: 'GGD VOICE',
      groupName: 'Bhima',
      counsellorName: 'HG Madhava Pr',
      createdAt: DateTime.utc(2026, 4, 2),
    ),
    AdminUserItem(
      id: '00000000-0000-4000-8000-000000000101',
      uniqueId: 'GGD-00003',
      fullName: 'HG Madhava Pr',
      email: 'madhava@example.com',
      mobileNumber: '+919876543200',
      role: 'PREACHER',
      isIm: false,
      accountStatus: 'ACTIVE',
      residenceStatus: 'ACTIVE_RESIDENT',
      centreId: 'c-ggd',
      centreName: 'GGD VOICE',
      groupName: 'Yudhishtir',
      createdAt: DateTime.utc(2025, 11, 15),
    ),
  ];

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  AdminResult<AdminUserItem> _update(
    String id,
    AdminUserItem Function(AdminUserItem u) fn,
  ) {
    final idx = _users.indexWhere((u) => u.id == id);
    if (idx == -1) {
      return const AdminError<AdminUserItem>(
        AppFailure(statusCode: 404, message: 'User not found.'),
      );
    }
    final next = fn(_users[idx]);
    _users[idx] = next;
    return AdminSuccess<AdminUserItem>(next);
  }

  @override
  Future<AdminResult<List<AdminUserItem>>> searchUsers({
    String? search,
    int page = 0,
    int size = 20,
  }) async {
    await _delay();
    final q = search?.trim().toLowerCase() ?? '';
    final list = q.isEmpty
        ? _users
        : _users.where((u) {
            return (u.fullName ?? '').toLowerCase().contains(q) ||
                (u.uniqueId ?? '').toLowerCase().contains(q) ||
                (u.email ?? '').toLowerCase().contains(q) ||
                (u.mobileNumber ?? '').toLowerCase().contains(q);
          }).toList(growable: false);
    return AdminSuccess<List<AdminUserItem>>(
      list,
      meta: PaginationMeta(
        page: page,
        size: size,
        totalElements: list.length,
        totalPages: 1,
      ),
    );
  }

  @override
  Future<AdminResult<AdminUserItem>> fetchUserDetail(String id) async {
    await _delay();
    final found = _users.where((u) => u.id == id).firstOrNull;
    if (found == null) {
      return const AdminError<AdminUserItem>(
        AppFailure(statusCode: 404, message: 'User not found.'),
      );
    }
    return AdminSuccess<AdminUserItem>(found);
  }

  @override
  Future<AdminResult<AdminUserItem>> suspendUser(
    String id,
    String reason,
  ) async {
    await _delay();
    return _update(id, (u) => u.copyWith(accountStatus: 'SUSPENDED'));
  }

  @override
  Future<AdminResult<AdminUserItem>> reactivateUser(
    String id,
    String reason,
  ) async {
    await _delay();
    return _update(id, (u) => u.copyWith(accountStatus: 'ACTIVE'));
  }

  @override
  Future<AdminResult<AdminUserItem>> deactivateUser(
    String id,
    String reason,
  ) async {
    await _delay();
    return _update(id, (u) => u.copyWith(accountStatus: 'DEACTIVATED'));
  }

  @override
  Future<AdminResult<void>> forceLogout(String id) async {
    await _delay();
    return const AdminSuccess<void>(null);
  }

  @override
  Future<AdminResult<AdminUserItem>> changeMobile(
    String id, {
    required String newMobileNumber,
    required String verificationToken,
    required String reason,
  }) async {
    await _delay();
    return _update(id, (u) => u.copyWith(mobileNumber: newMobileNumber.trim()));
  }

  @override
  Future<AdminResult<AdminUserItem>> promoteToPreacher(
    String id,
    String reason,
  ) async {
    await _delay();
    final found = _users.where((u) => u.id == id).firstOrNull;
    if (found?.isIm == true) {
      return const AdminError<AdminUserItem>(
        AppFailure(
          statusCode: 409,
          code: 'ACTIVE_IM_CANNOT_BE_PROMOTED',
          message: 'An active IM cannot be promoted to PREACHER.',
        ),
      );
    }
    return _update(id, (u) => u.copyWith(role: 'PREACHER'));
  }

  @override
  Future<AdminResult<BulkReassignResult>> bulkReassignCounsellees({
    required String fromCounsellorId,
    required String toCounsellorId,
    required String reason,
  }) async {
    await _delay();
    return AdminSuccess<BulkReassignResult>(
      BulkReassignResult(
        reassignedCount: 3,
        fromCounsellorId: fromCounsellorId,
        toCounsellorId: toCounsellorId,
        message: 'Reassigned 3 counselees successfully.',
      ),
    );
  }
}

class DioAdminUsersRepository implements AdminUsersRepository {
  DioAdminUsersRepository(this._dio);

  final Dio _dio;

  Future<AdminResult<AdminUserItem>> _postReason(
    String path,
    String reason,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        path,
        data: <String, dynamic>{'reason': reason.trim()},
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminUserItem.fromJson,
      );
      return AdminSuccess<AdminUserItem>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminUserItem>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminUserItem>(
        AppFailure(message: 'User action failed.'),
      );
    }
  }

  @override
  Future<AdminResult<List<AdminUserItem>>> searchUsers({
    String? search,
    int page = 0,
    int size = 20,
  }) async {
    try {
      final trimmed = search?.trim();
      final response = await _dio.get<Map<String, dynamic>>(
        '/admin/users',
        queryParameters: <String, dynamic>{
          if (trimmed != null && trimmed.isNotEmpty) 'search': trimmed,
          'page': page,
          'size': size.clamp(1, 100),
        },
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        (raw) => (raw is List ? raw : const <dynamic>[])
            .map(AdminUserItem.fromJson)
            .toList(growable: false),
      );
      return AdminSuccess<List<AdminUserItem>>(
        wrapped.data,
        meta: wrapped.meta,
      );
    } on DioException catch (err) {
      return AdminError<List<AdminUserItem>>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<List<AdminUserItem>>(
        AppFailure(message: 'Unable to search users.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminUserItem>> fetchUserDetail(String id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/admin/users/$id');
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminUserItem.fromJson,
      );
      return AdminSuccess<AdminUserItem>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminUserItem>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminUserItem>(
        AppFailure(message: 'Unable to load user details.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminUserItem>> suspendUser(String id, String reason) =>
      _postReason('/admin/users/$id/suspend', reason);

  @override
  Future<AdminResult<AdminUserItem>> reactivateUser(String id, String reason) =>
      _postReason('/admin/users/$id/reactivate', reason);

  @override
  Future<AdminResult<AdminUserItem>> deactivateUser(String id, String reason) =>
      _postReason('/admin/users/$id/deactivate', reason);

  @override
  Future<AdminResult<void>> forceLogout(String id) async {
    try {
      await _dio.post<Map<String, dynamic>>('/admin/users/$id/force-logout');
      return const AdminSuccess<void>(null);
    } on DioException catch (err) {
      return AdminError<void>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<void>(
        AppFailure(message: 'Force logout failed.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminUserItem>> changeMobile(
    String id, {
    required String newMobileNumber,
    required String verificationToken,
    required String reason,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/users/$id/change-mobile',
        data: <String, dynamic>{
          'newMobileNumber': newMobileNumber.trim(),
          'verificationToken': verificationToken.trim(),
          'reason': reason.trim(),
        },
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminUserItem.fromJson,
      );
      return AdminSuccess<AdminUserItem>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminUserItem>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminUserItem>(
        AppFailure(message: 'Mobile change failed.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminUserItem>> promoteToPreacher(
    String id,
    String reason,
  ) =>
      _postReason('/admin/users/$id/role', reason);

  @override
  Future<AdminResult<BulkReassignResult>> bulkReassignCounsellees({
    required String fromCounsellorId,
    required String toCounsellorId,
    required String reason,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/counsellor-reassignments',
        data: <String, dynamic>{
          'fromCounsellorId': fromCounsellorId.trim(),
          'toCounsellorId': toCounsellorId.trim(),
          'reason': reason.trim(),
        },
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        BulkReassignResult.fromJson,
      );
      return AdminSuccess<BulkReassignResult>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<BulkReassignResult>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<BulkReassignResult>(
        AppFailure(message: 'Bulk reassignment failed.'),
      );
    }
  }
}

final adminUsersRepositoryProvider = Provider<AdminUsersRepository>((ref) {
  if (AdminEnv.useMock) return MockAdminUsersRepository();
  return DioAdminUsersRepository(ref.watch(adminDioProvider));
});
