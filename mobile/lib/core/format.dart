import 'package:intl/intl.dart';

/// «20 000 ₸» — неразрывные пробелы, только целые тенге.
String formatMoney(int amount) {
  final neg = amount < 0;
  final digits = amount.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
    buf.write(digits[i]);
  }
  return '${neg ? '-' : ''}$buf ₸';
}

/// «2 640» — целое с неразрывным пробелом между разрядами (калории и т. п.).
String formatNum(int n) {
  final digits = n.abs().toString();
  final buf = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
    buf.write(digits[i]);
  }
  return buf.toString();
}

/// Часовой пояс зала — Asia/Almaty (UTC+5, без перехода на летнее время).
DateTime almatyNow() => DateTime.now().toUtc().add(const Duration(hours: 5));

DateTime almatyToday() {
  final n = almatyNow();
  return DateTime(n.year, n.month, n.day);
}

String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

DateTime parseDate(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// Момент времени с сервера → время зала.
DateTime toAlmaty(DateTime t) => t.toUtc().add(const Duration(hours: 5));

class Fmt {
  Fmt._();

  static String dayMonth(DateTime d, String lang) => DateFormat('d MMMM', lang).format(d);
  static String dayMonthShort(DateTime d, String lang) => DateFormat('d MMM', lang).format(d);
  static String full(DateTime d, String lang) => DateFormat('d MMMM yyyy', lang).format(d);
  static String weekdayShort(DateTime d, String lang) => DateFormat('E', lang).format(d);
  static String weekdayLong(DateTime d, String lang) => DateFormat('EEEE', lang).format(d);
  static String monthYear(DateTime d, String lang) => DateFormat('LLLL yyyy', lang).format(d);
  static String dateTime(DateTime d, String lang) => DateFormat('d MMM, HH:mm', lang).format(d);

  /// Секунды → «03:05».
  static String mmss(int seconds) {
    final s = seconds < 0 ? 0 : seconds;
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  static String weight(double kg) => kg == kg.roundToDouble() ? kg.toStringAsFixed(0) : kg.toStringAsFixed(1);
}
