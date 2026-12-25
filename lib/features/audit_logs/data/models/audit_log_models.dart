import '../../../../core/utils/date_format_utils.dart';

/// ASSUMED SHAPE - TODO(contract)
/// `admin-openapi.yaml` (v0.5.0) omits response schemas for `/admin/audit-logs`.
/// Confirm final field names with backend; only this file should need updates.
///
/// SECURITY RULE: Append-only read-only model — never expose edit/delete APIs.
class AdminAuditLogItem {
  const AdminAuditLogItem({
    required this.id,
    this.timestamp,
    this.actor,
    this.action,
    this.entityType,
    this.entityId,
    this.reason,
    this.emergency,
    this.summary,
    this.metadata = const <String, dynamic>{},
  });

  final String id;
  final DateTime? timestamp;
  final String? actor;
  final String? action;
  final String? entityType;
  final String? entityId;
  final String? reason;
  final bool? emergency;
  final String? summary;
  final Map<String, dynamic> metadata;

  factory AdminAuditLogItem.fromJson(Object? raw) {
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final rawMeta = map['metadata'];
    return AdminAuditLogItem(
      id: map['id']?.toString() ?? '',
      timestamp: AdminDateFormatUtils.tryParseUtc(map['timestamp']),
      actor: map['actor']?.toString(),
      action: map['action']?.toString(),
      entityType: map['entityType']?.toString(),
      entityId: map['entityId']?.toString(),
      reason: map['reason']?.toString(),
      emergency: map['emergency'] as bool?,
      summary: map['summary']?.toString(),
      metadata: rawMeta is Map
          ? rawMeta.map((k, v) => MapEntry(k.toString(), v))
          : const <String, dynamic>{},
    );
  }
}
