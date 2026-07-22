import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Visually sections the Daily Schedule Planner's hourly rows into three
/// bands matching kPlannerHours ('08:00 AM' .. '12:00 AM').
enum DayTimeBlock { morning, afternoon, evening }

const _morningHours = {'08:00 AM', '09:00 AM', '10:00 AM', '11:00 AM', '12:00 PM'};
const _afternoonHours = {'01:00 PM', '02:00 PM', '03:00 PM', '04:00 PM', '05:00 PM', '06:00 PM'};
// Everything else ('07:00 PM' .. '12:00 AM') is evening/night.

DayTimeBlock timeBlockForHour(String hour) {
  if (_morningHours.contains(hour)) return DayTimeBlock.morning;
  if (_afternoonHours.contains(hour)) return DayTimeBlock.afternoon;
  return DayTimeBlock.evening;
}

extension DayTimeBlockX on DayTimeBlock {
  Color get background {
    switch (this) {
      case DayTimeBlock.morning:
        return AppColors.successBg; // soft green
      case DayTimeBlock.afternoon:
        return const Color(0xFFFFEDD5); // soft orange
      case DayTimeBlock.evening:
        return const Color(0xFFDBEAFE); // soft blue
    }
  }

  IconData get icon {
    switch (this) {
      case DayTimeBlock.morning:
        return Icons.local_florist_outlined;
      case DayTimeBlock.afternoon:
        return Icons.wb_sunny_outlined;
      case DayTimeBlock.evening:
        return Icons.nightlight_round;
    }
  }

  String get label {
    switch (this) {
      case DayTimeBlock.morning:
        return 'Morning';
      case DayTimeBlock.afternoon:
        return 'Afternoon';
      case DayTimeBlock.evening:
        return 'Evening / Night';
    }
  }
}
