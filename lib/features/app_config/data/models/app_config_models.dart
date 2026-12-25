import '../../../../core/utils/date_format_utils.dart';

/// ASSUMED SHAPE - TODO(contract)
/// `admin-openapi.yaml` (v0.5.0) omits response schemas for `/admin/app-config`.
/// Confirm final field names with backend; only this file should need updates.
class AdminAppConfig {
  const AdminAppConfig({
    this.minimumAppVersion = '',
    this.maintenanceMode = false,
    this.maintenanceMessage,
    this.updatedAt,
    this.updatedBy,
  });

  final String minimumAppVersion;
  final bool maintenanceMode;
  final String? maintenanceMessage;
  final DateTime? updatedAt;
  final String? updatedBy;

  AdminAppConfig copyWith({
    String? minimumAppVersion,
    bool? maintenanceMode,
    String? maintenanceMessage,
    bool clearMaintenanceMessage = false,
    DateTime? updatedAt,
    String? updatedBy,
  }) {
    return AdminAppConfig(
      minimumAppVersion: minimumAppVersion ?? this.minimumAppVersion,
      maintenanceMode: maintenanceMode ?? this.maintenanceMode,
      maintenanceMessage: clearMaintenanceMessage
          ? null
          : (maintenanceMessage ?? this.maintenanceMessage),
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }

  factory AdminAppConfig.fromJson(Object? raw) {
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return AdminAppConfig(
      minimumAppVersion: map['minimumAppVersion']?.toString() ?? '',
      maintenanceMode: map['maintenanceMode'] as bool? ?? false,
      maintenanceMessage: map['maintenanceMessage']?.toString(),
      updatedAt: AdminDateFormatUtils.tryParseUtc(map['updatedAt']),
      updatedBy: map['updatedBy']?.toString(),
    );
  }
}
