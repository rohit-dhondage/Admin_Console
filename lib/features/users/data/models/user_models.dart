import '../../../../core/utils/date_format_utils.dart';

/// ASSUMED SHAPE - TODO(contract)
/// `admin-openapi.yaml` (v0.5.0) omits response schemas for `/admin/users`.
class AdminUserItem {
  const AdminUserItem({
    required this.id,
    this.uniqueId,
    this.fullName,
    this.email,
    this.mobileNumber,
    this.role,
    this.isIm,
    this.accountStatus,
    this.residenceStatus,
    this.centreId,
    this.centreName,
    this.groupName,
    this.counsellorId,
    this.counsellorName,
    this.createdAt,
    this.lastLoginAt,
  });

  final String id;
  final String? uniqueId;
  final String? fullName;
  final String? email;
  final String? mobileNumber;
  final String? role;
  final bool? isIm;
  final String? accountStatus;
  final String? residenceStatus;
  final String? centreId;
  final String? centreName;
  final String? groupName;
  final String? counsellorId;
  final String? counsellorName;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;

  bool get isSuspended => (accountStatus ?? '').toUpperCase() == 'SUSPENDED';
  bool get isDeactivated => (accountStatus ?? '').toUpperCase() == 'DEACTIVATED';
  bool get isPreacher => (role ?? '').toUpperCase() == 'PREACHER';

  AdminUserItem copyWith({
    String? accountStatus,
    String? mobileNumber,
    String? role,
  }) {
    return AdminUserItem(
      id: id,
      uniqueId: uniqueId,
      fullName: fullName,
      email: email,
      mobileNumber: mobileNumber ?? this.mobileNumber,
      role: role ?? this.role,
      isIm: isIm,
      accountStatus: accountStatus ?? this.accountStatus,
      residenceStatus: residenceStatus,
      centreId: centreId,
      centreName: centreName,
      groupName: groupName,
      counsellorId: counsellorId,
      counsellorName: counsellorName,
      createdAt: createdAt,
      lastLoginAt: lastLoginAt,
    );
  }

  factory AdminUserItem.fromJson(Object? raw) {
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return AdminUserItem(
      id: map['id']?.toString() ?? '',
      uniqueId: map['uniqueId']?.toString(),
      fullName: map['fullName']?.toString(),
      email: map['email']?.toString(),
      mobileNumber: map['mobileNumber']?.toString(),
      role: map['role']?.toString(),
      isIm: map['isIm'] as bool?,
      accountStatus: map['accountStatus']?.toString(),
      residenceStatus: map['residenceStatus']?.toString(),
      centreId: map['centreId']?.toString(),
      centreName: map['centreName']?.toString(),
      groupName: map['groupName']?.toString(),
      counsellorId: map['counsellorId']?.toString(),
      counsellorName: map['counsellorName']?.toString(),
      createdAt: AdminDateFormatUtils.tryParseUtc(map['createdAt']),
      lastLoginAt: AdminDateFormatUtils.tryParseUtc(map['lastLoginAt']),
    );
  }
}

/// ASSUMED SHAPE - TODO(contract)
/// Response from `POST /admin/counsellor-reassignments`.
class BulkReassignResult {
  const BulkReassignResult({
    this.reassignedCount,
    this.fromCounsellorId,
    this.toCounsellorId,
    this.message,
  });

  final int? reassignedCount;
  final String? fromCounsellorId;
  final String? toCounsellorId;
  final String? message;

  factory BulkReassignResult.fromJson(Object? raw) {
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return BulkReassignResult(
      reassignedCount: (map['reassignedCount'] as num?)?.toInt(),
      fromCounsellorId: map['fromCounsellorId']?.toString(),
      toCounsellorId: map['toCounsellorId']?.toString(),
      message: map['message']?.toString(),
    );
  }
}
