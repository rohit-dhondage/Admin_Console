import '../../../../core/utils/date_format_utils.dart';

/// ASSUMED SHAPE - TODO(contract)
/// `admin-openapi.yaml` (v0.5.0) omits response schemas for `/admin/centres`.
class AdminCentreItem {
  const AdminCentreItem({
    required this.id,
    this.code,
    required this.name,
    this.city,
    this.active = true,
    this.headPreacherId,
    this.headPreacherName,
    this.hasHeadPreacher,
    this.hasActiveIm,
    this.memberCount,
    this.updatedAt,
  });

  final String id;
  final String? code;
  final String name;
  final String? city;
  final bool active;
  final String? headPreacherId;
  final String? headPreacherName;
  final bool? hasHeadPreacher;
  final bool? hasActiveIm;
  final int? memberCount;
  final DateTime? updatedAt;

  bool get resolvedHasHeadPreacher =>
      hasHeadPreacher ?? (headPreacherId != null && headPreacherId!.isNotEmpty);

  AdminCentreItem copyWith({
    String? name,
    String? city,
    bool? active,
    String? headPreacherId,
    String? headPreacherName,
    bool? hasHeadPreacher,
  }) {
    return AdminCentreItem(
      id: id,
      code: code,
      name: name ?? this.name,
      city: city ?? this.city,
      active: active ?? this.active,
      headPreacherId: headPreacherId ?? this.headPreacherId,
      headPreacherName: headPreacherName ?? this.headPreacherName,
      hasHeadPreacher: hasHeadPreacher ?? this.hasHeadPreacher,
      hasActiveIm: hasActiveIm,
      memberCount: memberCount,
      updatedAt: updatedAt,
    );
  }

  factory AdminCentreItem.fromJson(Object? raw) {
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return AdminCentreItem(
      id: map['id']?.toString() ?? '',
      code: map['code']?.toString(),
      name: map['name']?.toString() ?? '',
      city: map['city']?.toString(),
      active: map['active'] as bool? ?? true,
      headPreacherId: map['headPreacherId']?.toString(),
      headPreacherName: map['headPreacherName']?.toString(),
      hasHeadPreacher: map['hasHeadPreacher'] as bool?,
      hasActiveIm: map['hasActiveIm'] as bool?,
      memberCount: (map['memberCount'] as num?)?.toInt(),
      updatedAt: AdminDateFormatUtils.tryParseUtc(map['updatedAt']),
    );
  }
}
