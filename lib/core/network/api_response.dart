/// Assumed shared pagination metadata (`ASSUMED SHAPE - TODO(contract)`).
class PaginationMeta {
  const PaginationMeta({
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
  });

  final int page;
  final int size;
  final int totalElements;
  final int totalPages;

  bool get hasNextPage => page + 1 < totalPages;
  bool get hasPreviousPage => page > 0;

  factory PaginationMeta.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const PaginationMeta(
        page: 0,
        size: 20,
        totalElements: 0,
        totalPages: 1,
      );
    }
    final size = (json['size'] as num?)?.toInt() ?? 20;
    final totalElements = (json['totalElements'] as num?)?.toInt() ?? 0;
    final computedPages =
        totalElements == 0 ? 1 : ((totalElements + size - 1) ~/ size);
    return PaginationMeta(
      page: (json['page'] as num?)?.toInt() ?? 0,
      size: size,
      totalElements: totalElements,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? computedPages,
    );
  }
}

/// Assumed generic API success wrapper (`ASSUMED SHAPE - TODO(contract)`):
/// `{ success, message, data, meta }`.
class ApiEnvelope<T> {
  const ApiEnvelope({
    required this.success,
    required this.message,
    required this.data,
    this.meta,
  });

  final bool success;
  final String message;
  final T data;
  final PaginationMeta? meta;

  static ApiEnvelope<T> fromJson<T>(
    Map<String, dynamic> json,
    T Function(Object? rawData) parser,
  ) {
    final rawMeta = json['meta'];
    final meta = rawMeta is Map
        ? PaginationMeta.fromJson(
            rawMeta.map((k, v) => MapEntry(k.toString(), v)),
          )
        : null;
    return ApiEnvelope<T>(
      success: json['success'] as bool? ?? true,
      message: json['message']?.toString() ?? '',
      data: parser(json['data']),
      meta: meta,
    );
  }
}

/// Simple result wrapper used across all Admin repositories.
sealed class AdminResult<T> {
  const AdminResult();
}

final class AdminSuccess<T> extends AdminResult<T> {
  const AdminSuccess(this.value, {this.meta, this.message = ''});

  final T value;
  final PaginationMeta? meta;
  final String message;
}

final class AdminError<T> extends AdminResult<T> {
  const AdminError(this.failure);

  final Object failure;
}
