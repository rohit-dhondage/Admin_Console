import '../../../../core/utils/date_format_utils.dart';

/// All 7 request types defined in `admin-openapi.yaml` (v0.5.0).
const List<String> kAdminRequestTypes = <String>[
  'DEVOTEE_REGISTRATION',
  'PREACHER_ONBOARDING',
  'COUNSELLOR_CHANGE',
  'RESIDENCE_STATUS_CHANGE',
  'CENTRE_TRANSFER',
  'IM_APPOINTMENT',
  'ACCOUNT_DELETION',
];

/// ASSUMED SHAPE - TODO(contract)
/// `admin-openapi.yaml` (v0.5.0) omits response schemas for `/admin/requests`.
class AdminRequestItem {
  const AdminRequestItem({
    required this.id,
    required this.type,
    required this.status,
    this.centreId,
    this.centreName,
    this.requesterName,
    this.summary,
    this.ageDays,
    this.overrideAllowed,
    this.overrideReason,
    this.overrideReasons = const <String>[],
    this.createdAt,
    this.updatedAt,
    this.decidedAt,
    this.decidedBy,
    this.decisionReason,
    this.payload = const <String, dynamic>{},
  });

  final String id;
  final String type;
  final String status;
  final String? centreId;
  final String? centreName;
  final String? requesterName;
  final String? summary;
  final int? ageDays;
  final bool? overrideAllowed;
  final String? overrideReason;
  final List<String> overrideReasons;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? decidedAt;
  final String? decidedBy;
  final String? decisionReason;
  final Map<String, dynamic> payload;

  bool get isPending => status.toUpperCase().contains('PENDING');

  String get readableType => type.replaceAll('_', ' ');

  AdminRequestItem copyWith({
    String? status,
    DateTime? decidedAt,
    String? decidedBy,
    String? decisionReason,
  }) {
    return AdminRequestItem(
      id: id,
      type: type,
      status: status ?? this.status,
      centreId: centreId,
      centreName: centreName,
      requesterName: requesterName,
      summary: summary,
      ageDays: ageDays,
      overrideAllowed: overrideAllowed,
      overrideReason: overrideReason,
      overrideReasons: overrideReasons,
      createdAt: createdAt,
      updatedAt: updatedAt,
      decidedAt: decidedAt ?? this.decidedAt,
      decidedBy: decidedBy ?? this.decidedBy,
      decisionReason: decisionReason ?? this.decisionReason,
      payload: payload,
    );
  }

  factory AdminRequestItem.fromJson(Object? raw) {
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final rawReasons = map['overrideReasons'];
    final rawPayload = map['payload'];
    return AdminRequestItem(
      id: map['id']?.toString() ?? '',
      type: map['type']?.toString() ?? 'UNKNOWN',
      status: map['status']?.toString() ?? 'UNKNOWN',
      centreId: map['centreId']?.toString(),
      centreName: map['centreName']?.toString(),
      requesterName: map['requesterName']?.toString(),
      summary: map['summary']?.toString(),
      ageDays: (map['ageDays'] as num?)?.toInt(),
      overrideAllowed: map['overrideAllowed'] as bool?,
      overrideReason: map['overrideReason']?.toString(),
      overrideReasons: rawReasons is List
          ? rawReasons.map((e) => e.toString()).toList(growable: false)
          : const <String>[],
      createdAt: AdminDateFormatUtils.tryParseUtc(map['createdAt']),
      updatedAt: AdminDateFormatUtils.tryParseUtc(map['updatedAt']),
      decidedAt: AdminDateFormatUtils.tryParseUtc(map['decidedAt']),
      decidedBy: map['decidedBy']?.toString(),
      decisionReason: map['decisionReason']?.toString(),
      payload: rawPayload is Map
          ? rawPayload.map((k, v) => MapEntry(k.toString(), v))
          : const <String, dynamic>{},
    );
  }
}
