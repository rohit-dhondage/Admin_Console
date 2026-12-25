import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/admin_env.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/network/admin_dio_client.dart';
import '../../../core/network/api_response.dart';
import 'models/centre_models.dart';

abstract interface class AdminCentresRepository {
  /// `GET /admin/centres`
  Future<AdminResult<List<AdminCentreItem>>> fetchCentres();

  /// `POST /admin/centres`
  Future<AdminResult<AdminCentreItem>> createCentre({
    required String code,
    required String name,
    required String city,
  });

  /// `PATCH /admin/centres/{id}`
  Future<AdminResult<AdminCentreItem>> updateCentre(
    String id, {
    String? name,
    String? city,
    bool? active,
  });

  /// `POST /admin/centres/{id}/head-preacher`
  Future<AdminResult<AdminCentreItem>> assignHeadPreacher(
    String centreId, {
    required String preacherId,
    required String reason,
  });
}

class MockAdminCentresRepository implements AdminCentresRepository {
  MockAdminCentresRepository({
    this.simulatedDelay = const Duration(milliseconds: 100),
  });

  final Duration simulatedDelay;
  final List<AdminCentreItem> _items = <AdminCentreItem>[
    AdminCentreItem(
      id: 'c-ggd',
      code: 'GGD',
      name: 'GGD VOICE',
      city: 'Pune',
      active: true,
      headPreacherId: '00000000-0000-4000-8000-000000000101',
      headPreacherName: 'HG Madhava Pr',
      hasHeadPreacher: true,
      hasActiveIm: true,
      memberCount: 42,
      updatedAt: DateTime.utc(2026, 12, 20),
    ),
    AdminCentreItem(
      id: 'c-nyc',
      code: 'NYC',
      name: 'Narhe Youth Center',
      city: 'Pune',
      active: true,
      hasHeadPreacher: false,
      hasActiveIm: false,
      memberCount: 19,
      updatedAt: DateTime.utc(2026, 12, 18),
    ),
  ];

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  @override
  Future<AdminResult<List<AdminCentreItem>>> fetchCentres() async {
    await _delay();
    return AdminSuccess<List<AdminCentreItem>>(
      List<AdminCentreItem>.unmodifiable(_items),
    );
  }

  @override
  Future<AdminResult<AdminCentreItem>> createCentre({
    required String code,
    required String name,
    required String city,
  }) async {
    await _delay();
    final created = AdminCentreItem(
      id: 'c-${code.toLowerCase()}-${_items.length + 1}',
      code: code.trim().toUpperCase(),
      name: name.trim(),
      city: city.trim(),
      active: true,
      hasHeadPreacher: false,
      hasActiveIm: false,
      memberCount: 0,
      updatedAt: DateTime.now().toUtc(),
    );
    _items.add(created);
    return AdminSuccess<AdminCentreItem>(created);
  }

  @override
  Future<AdminResult<AdminCentreItem>> updateCentre(
    String id, {
    String? name,
    String? city,
    bool? active,
  }) async {
    await _delay();
    final idx = _items.indexWhere((c) => c.id == id);
    if (idx == -1) {
      return const AdminError<AdminCentreItem>(
        AppFailure(statusCode: 404, message: 'Centre not found.'),
      );
    }
    final updated = _items[idx].copyWith(name: name, city: city, active: active);
    _items[idx] = updated;
    return AdminSuccess<AdminCentreItem>(updated);
  }

  @override
  Future<AdminResult<AdminCentreItem>> assignHeadPreacher(
    String centreId, {
    required String preacherId,
    required String reason,
  }) async {
    await _delay();
    final idx = _items.indexWhere((c) => c.id == centreId);
    if (idx == -1) {
      return const AdminError<AdminCentreItem>(
        AppFailure(statusCode: 404, message: 'Centre not found.'),
      );
    }
    final updated = _items[idx].copyWith(
      headPreacherId: preacherId.trim(),
      headPreacherName: 'Preacher ${preacherId.trim().substring(0, preacherId.trim().length < 6 ? preacherId.trim().length : 6)}',
      hasHeadPreacher: true,
    );
    _items[idx] = updated;
    return AdminSuccess<AdminCentreItem>(updated);
  }
}

class DioAdminCentresRepository implements AdminCentresRepository {
  DioAdminCentresRepository(this._dio);

  final Dio _dio;

  @override
  Future<AdminResult<List<AdminCentreItem>>> fetchCentres() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/admin/centres');
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        (raw) => (raw is List ? raw : const <dynamic>[])
            .map(AdminCentreItem.fromJson)
            .toList(growable: false),
      );
      return AdminSuccess<List<AdminCentreItem>>(
        wrapped.data,
        meta: wrapped.meta,
      );
    } on DioException catch (err) {
      return AdminError<List<AdminCentreItem>>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<List<AdminCentreItem>>(
        AppFailure(message: 'Unable to load centres.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminCentreItem>> createCentre({
    required String code,
    required String name,
    required String city,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/centres',
        data: <String, dynamic>{
          'code': code.trim(),
          'name': name.trim(),
          'city': city.trim(),
        },
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminCentreItem.fromJson,
      );
      return AdminSuccess<AdminCentreItem>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminCentreItem>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminCentreItem>(
        AppFailure(message: 'Unable to create centre.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminCentreItem>> updateCentre(
    String id, {
    String? name,
    String? city,
    bool? active,
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/admin/centres/$id',
        data: <String, dynamic>{
          if (name != null) 'name': name.trim(),
          if (city != null) 'city': city.trim(),
          'active': ?active,
        },
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminCentreItem.fromJson,
      );
      return AdminSuccess<AdminCentreItem>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminCentreItem>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminCentreItem>(
        AppFailure(message: 'Unable to update centre.'),
      );
    }
  }

  @override
  Future<AdminResult<AdminCentreItem>> assignHeadPreacher(
    String centreId, {
    required String preacherId,
    required String reason,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/admin/centres/$centreId/head-preacher',
        data: <String, dynamic>{
          'preacherId': preacherId.trim(),
          'reason': reason.trim(),
        },
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        AdminCentreItem.fromJson,
      );
      return AdminSuccess<AdminCentreItem>(wrapped.data);
    } on DioException catch (err) {
      return AdminError<AdminCentreItem>(AppFailure.fromDioException(err));
    } catch (_) {
      return const AdminError<AdminCentreItem>(
        AppFailure(message: 'Unable to assign Head Preacher.'),
      );
    }
  }
}

final adminCentresRepositoryProvider = Provider<AdminCentresRepository>((ref) {
  if (AdminEnv.useMock) return MockAdminCentresRepository();
  return DioAdminCentresRepository(ref.watch(adminDioProvider));
});
