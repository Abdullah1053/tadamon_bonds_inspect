import 'package:intl/intl.dart';

class FormatUtils {
  FormatUtils._();

  /// Parses a bond serial string into an integer if it is strictly numeric.
  /// Returns null for non-numeric or empty serials.
  static int? parseSerialNum(String? serial) {
    if (serial == null) return null;
    final trimmed = serial.trim();
    if (trimmed.isEmpty) return null;
    return int.tryParse(trimmed);
  }

  /// Formats a numeric quantity cleanly (e.g., 5.0 -> "5", 5.25 -> "5.25").
  static String formatQuantity(double qty) {
    if (qty == qty.roundToDouble()) {
      return qty.toInt().toString();
    }
    return qty.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  /// Formats an ISO-8601 timestamp in local time with Arabic-friendly readability.
  static String formatTimestamp(String? isoString) {
    if (isoString == null || isoString.trim().isEmpty) {
      return 'لم تتم المزامنة بعد';
    }
    final parsed = DateTime.tryParse(isoString);
    if (parsed == null) return isoString;
    final local = parsed.toLocal();
    return DateFormat('yyyy/MM/dd - hh:mm a', 'ar').format(local);
  }

  /// Normalizes a base URL by removing trailing slashes.
  static String normalizeBaseUrl(String url) {
    var trimmed = url.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }
}
