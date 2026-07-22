import 'package:intl/intl.dart';

/// ISO-week-string helpers ("2026-W28"), ported 1:1 from the original's
/// getWeekDateRange()/window.onload week math so displayed date ranges stay
/// identical after migration.
String isoWeekId(DateTime date) {
  final year = date.year;
  final jan1 = DateTime(year, 1, 1);
  final diffDays = date.difference(jan1).inDays;
  final weekNumber = (diffDays / 7).ceil();
  return '$year-W${weekNumber.toString().padLeft(2, '0')}';
}

String currentWeekId() => isoWeekId(DateTime.now());

DateTime isoWeekStart(String weekId) {
  final parts = weekId.split('-W');
  final year = int.parse(parts[0]);
  final week = int.parse(parts[1]);
  final simple = DateTime(year, 1, 1 + (week - 1) * 7);
  final jsDow = simple.weekday % 7; // Dart Sunday=7 -> 0, matches JS getDay()
  final start = jsDow <= 4 ? simple.add(Duration(days: 1 - jsDow)) : simple.add(Duration(days: 8 - jsDow));
  return DateTime(start.year, start.month, start.day);
}

DateTime isoWeekEnd(String weekId) => isoWeekStart(weekId).add(const Duration(days: 6));

String shiftWeek(String weekId, int deltaWeeks) {
  final shifted = isoWeekStart(weekId).add(Duration(days: 7 * deltaWeeks));
  return isoWeekId(shifted);
}

String weekRangeLabel(String weekId) {
  final fmt = DateFormat('d MMM');
  return '(${fmt.format(isoWeekStart(weekId))} - ${fmt.format(isoWeekEnd(weekId))})';
}
