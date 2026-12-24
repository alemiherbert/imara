/// Dates and small figures as people say them.
library;

import 'package:intl/intl.dart';

String day(DateTime d) => DateFormat('EEE d MMM').format(d); // Sat 26 Dec
String dayLong(DateTime d) => DateFormat('EEEE d MMMM').format(d); // Saturday 26 December
String dayShort(DateTime d) => DateFormat('d MMM').format(d); // 26 Dec
String dayYear(DateTime d) => DateFormat('d MMM yyyy').format(d); // 26 Dec 1986
String weekdayName(int weekday) => DateFormat('EEEE').format(DateTime(2024, 1, weekday)); // 1 Jan 2024 was a Monday

/// Basis points as a percentage: 1000 → "10%", 1250 → "12.5%".
String pct(int bp) {
  final whole = bp ~/ 100, frac = bp % 100;
  return frac == 0 ? '$whole%' : '$whole.${(frac % 10 == 0 ? frac ~/ 10 : frac).toString()}%';
}

String plural(int n, String one, [String? many]) => '$n ${n == 1 ? one : many ?? '${one}s'}';

/// "today", "tomorrow", "in 3 days", or the date.
String when(DateTime d, DateTime today) {
  final days = DateTime(d.year, d.month, d.day).difference(today).inDays;
  return switch (days) {
    0 => 'Today',
    1 => 'Tomorrow',
    -1 => 'Yesterday',
    _ => day(d),
  };
}

/// A phone number in groups, as it is read out: 0772 413 906.
String phone(String s) {
  final d = s.replaceAll(RegExp(r'\D'), '');
  if (d.length != 10) return s;
  return '${d.substring(0, 4)} ${d.substring(4, 7)} ${d.substring(7)}';
}
