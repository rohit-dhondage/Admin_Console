import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/admin_env.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/network/admin_dio_client.dart';
import '../../../core/network/api_response.dart';
import 'models/audit_log_models.dart';

/// Read-only append-only audit log repository (`GET /admin/audit-logs`).
abstract interface class AdminAuditLogsRepository {
  Future<AdminResult<List<AdminAuditLogItem>>> fetchAuditLogs({
    String? actor,
    String? action,
    String? entityType,
    int page = 0,
    int size = 20,
  });
}

class MockAdminAuditLogsRepository implements AdminAuditLogsRepository {
  MockAdminAuditLogsRepository({
    this.simulatedDelay = const Duration(milliseconds: 100),
  });

  final Duration simulatedDelay;
  final List<AdminAuditLogItem> _items = <AdminAuditLogItem>[
    AdminAuditLogItem(
      id: 'aud-301',
      timestamp: DateTime.utc(2026, 12, 25, 11, 15),
      actor: 'dev@admin.local',
      action: 'OVERRIDE_DECISION',
      entityType: 'PREACHER_ONBOARDING',
      entityId: 'req-102',
      reason: 'First preacher onboarding for Narhe Youth Center after 11 days.',
      emergency: false,
      summary: 'Approved first preacher onboarding request.',
      metadata: const <String, dynamic>{'decision': 'APPROVE', 'ageDays': 11},
    ),
    AdminAuditLogItem(
      id: 'aud-302',
      timestamp: DateTime.utc(2026, 12, 24, 16, 42),
      actor: 'dev@admin.local',
      action: 'ASSIGN_HEAD_PREACHER',
      entityType: 'CENTRE',
      entityId: 'c-ggd',
      reason: 'Designated senior preacher for GGD VOICE.',
      emergency: false,
      summary: 'Assigned HG Madhava Pr as Head Preacher.',
      metadata: const <String, dynamic>{'centreCode': 'GGD'},
    ),
    AdminAuditLogItem(
      id: 'aud-303',
      timestamp: DateTime.utc(2026, 12, 23, 9, 5),
      actor: 'dev@admin.local',
      action: 'APP_CONFIG_UPDATE',
      entityType: 'APP_CONFIG',
      entityId: 'global',
      reason: 'Updated minimum supported version to 1.0.0.',
      emergency: true,
      summary: 'Maintenance mode toggled during migration window.',
      metadata: const <String, dynamic>{'minimumAppVersion': '1.0.0'},
    ),
  ];

  @override
  Future<AdminResult<List<AdminAuditLogItem>>> fetchAuditLogs({
    String? actor,
    String? action,
    String? entityType,
    int page = 0,
    int size = 20,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
    final actorQ = actor?.trim().toLowerCase() ?? '';
    final actionQ = action?.trim().toLowerCase() ?? '';
    final entityQ = entityType?.trim().toLowerCase() ?? '';

    final filtered = _items.where((item) {
      if (actorQ.isNotEmpty &&
          !(item.actor ?? '').toLowerCase().contains(actorQ)) {
        return false;
      }
      if (actionQ.isNotEmpty &&
          !(item.action ?? '').toLowerCase().contains(actionQ)) {
        return false;
      }
      if (entityQ.isNotEmpty &&
          !(item.entityType ?? '').toLowerCase().contains(entityQ)) {
        return false;
      }
      return true;
    }).toList(growable: false);

    final safeSize = size.clamp(1, 100);
    final totalPages = filtered.isEmpty
        ? 1
        : ((filtered.length + safeSize - 1) ~/ safeSize);
    final start = page * safeSize;
    final pageItems = start >= filtered.length
        ? const <AdminAuditLogItem>[]
        : filtered.skip(start).take(safeSize).toList(growable: false);

    return AdminSuccess<List<AdminAuditLogItem>>(
      pageItems,
      meta: PaginationMeta(
        page: page,
        size: safeSize,
        totalElements: filtered.length,
        totalPages: totalPages,
      ),
    );
  }
}

class DioAdminAuditLogsRepository implements AdminAuditLogsRepository {
  DioAdminAuditLogsRepository(this._dio);

  final Dio _dio;

  @override
  Future<AdminResult<List<AdminAuditLogItem>>> fetchAuditLogs({
    String? actor,
    String? action,
    String? entityType,
    int page = 0,
    int size = 20,
  }) async {
    try {
      final actorTrim = actor?.trim();
      final actionTrim = action?.trim();
      final entityTrim = entityType?.trim();
      final response = await _dio.get<Map<String, dynamic>>(
        '/admin/audit-logs',
        queryParameters: <String, dynamic>{
          if (actorTrim != null && actorTrim.isNotEmpty) 'actor': actorTrim,
          if (actionTrim != null && actionTrim.isNotEmpty) 'action': actionTrim,
          if (entityTrim != null && entityTrim.isNotEmpty)
            'entityType': entityTrim,
          'page': page,
          'size': size.clamp(1, 100),
        },
      );
      final wrapped = ApiEnvelope.fromJson(
        response.data ?? const <String, dynamic>{},
        (raw) => (raw is List ? raw : const <dynamic>[])
            .map(AdminAuditLogItem.fromJson)
            .toList(growable: false),
      );
      return AdminSuccess<List<AdminAuditLogItem>>(
        wrapped.data,
        meta: wrapped.meta,
      );
    } on DioException catch (err) {
      return AdminError<List<AdminAuditLogItem>>(
        AppFailure.fromDioException(err),
      );
    } catch (_) {
      return const AdminError<List<AdminAuditLogItem>>(
        AppFailure(message: 'Unable to load audit logs.'),
      );
    }
  }
}

final adminAuditLogsRepositoryProvider =
    Provider<AdminAuditLogsRepository>((ref) {
  if (AdminEnv.useMock) return MockAdminAuditLogsRepository();
  return DioAdminAuditLogsRepository(ref.watch(adminDioProvider));
});
