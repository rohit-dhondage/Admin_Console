import 'package:intl/intl.dart';

/// Safe date/time formatting helpers with `'—'` fallback for missing server values.
abstract final class AdminDateFormatUtils {
  static final DateFormat _dateTimeFmt = DateFormat('d MMM yyyy, HH:mm');
  static final DateFormat _dateFmt = DateFormat('d MMM yyyy');

  static DateTime? tryParseUtc(Object? raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw.toUtc();
    final str = raw.toString().trim();
    if (str.isEmpty) return null;
    return DateTime.tryParse(str)?.toUtc();
  }

  /// Displays UTC timestamps shifted to IST (`UTC+05:30`) with `'—'` when null.
  static String formatIstDateTime(DateTime? utc) {
    if (utc == null) return '—';
    final ist = utc.toUtc().add(const Duration(hours: 5, minutes: 30));
    return '${_dateTimeFmt.format(ist)} IST';
  }

  static String formatDate(DateTime? date) {
    if (date == null) return '—';
    return _dateFmt.format(date);
  }
}
