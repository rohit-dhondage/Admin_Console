import '../../../../core/utils/date_format_utils.dart';

/// ASSUMED SHAPE - TODO(contract)
/// `admin-openapi.yaml` (v0.5.0) omits the response schema for `GET /admin/dashboard`.
class PendingRequestBucket {
  const PendingRequestBucket({
    required this.type,
    this.count,
    this.olderThan7DaysCount,
    this.maxAgeDays,
  });

  final String type;
  final int? count;
  final int? olderThan7DaysCount;
  final int? maxAgeDays;

  factory PendingRequestBucket.fromJson(Object? raw) {
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return PendingRequestBucket(
      type: map['type']?.toString() ?? 'UNKNOWN',
      count: (map['count'] as num?)?.toInt(),
      olderThan7DaysCount: (map['olderThan7DaysCount'] as num?)?.toInt(),
      maxAgeDays: (map['maxAgeDays'] as num?)?.toInt(),
    );
  }
}

/// ASSUMED SHAPE - TODO(contract)
/// Response from `GET /admin/dashboard`.
class AdminDashboardSummary {
  const AdminDashboardSummary({
    this.pendingTotal,
    this.pendingOlderThan7Days,
    this.pendingByType = const <PendingRequestBucket>[],
    this.centresWithoutHeadPreacher,
    this.centresWithoutIm,
    this.lastJobName,
    this.lastJobStatus,
    this.lastJobRanAt,
  });

  final int? pendingTotal;
  final int? pendingOlderThan7Days;
  final List<PendingRequestBucket> pendingByType;
  final int? centresWithoutHeadPreacher;
  final int? centresWithoutIm;
  final String? lastJobName;
  final String? lastJobStatus;
  final DateTime? lastJobRanAt;

  factory AdminDashboardSummary.fromJson(Object? raw) {
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final rawBuckets = map['pendingByType'];
    final buckets = <PendingRequestBucket>[];
    if (rawBuckets is List) {
      for (final item in rawBuckets) {
        buckets.add(PendingRequestBucket.fromJson(item));
      }
    } else if (rawBuckets is Map) {
      rawBuckets.forEach((key, value) {
        if (value is num) {
          buckets.add(
            PendingRequestBucket(type: key.toString(), count: value.toInt()),
          );
        } else if (value is Map) {
          buckets.add(
            PendingRequestBucket.fromJson(<String, dynamic>{
              'type': key.toString(),
              ...value.map((k, v) => MapEntry(k.toString(), v)),
            }),
          );
        }
      });
    }

    final rawJob = map['lastJob'];
    final jobMap = rawJob is Map
        ? rawJob.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};

    return AdminDashboardSummary(
      pendingTotal: (map['pendingTotal'] as num?)?.toInt(),
      pendingOlderThan7Days: (map['pendingOlderThan7Days'] as num?)?.toInt(),
      pendingByType: buckets,
      centresWithoutHeadPreacher:
          (map['centresWithoutHeadPreacher'] as num?)?.toInt(),
      centresWithoutIm: (map['centresWithoutIm'] as num?)?.toInt(),
      lastJobName: map['lastJobName']?.toString() ?? jobMap['name']?.toString(),
      lastJobStatus:
          map['lastJobStatus']?.toString() ?? jobMap['status']?.toString(),
      lastJobRanAt: AdminDateFormatUtils.tryParseUtc(
        map['lastJobRanAt'] ?? jobMap['ranAt'],
      ),
    );
  }
}
