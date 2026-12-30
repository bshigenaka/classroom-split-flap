import 'package:flutter/material.dart';

/// Formats a time the way period times are saved, such as '09:55 AM'.
String formatPeriodTime(TimeOfDay time) {
  final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
  final suffix = time.period == DayPeriod.am ? 'AM' : 'PM';
  return '${hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')} $suffix';
}

/// Reads a saved period time. Also accepts hour 0, which older versions saved
/// for 12 o'clock ('00:00 AM', '0:05 PM'). Returns null if it can't be read.
TimeOfDay? parsePeriodTime(String text) {
  final match = RegExp(r'^(\d{1,2}):(\d{2}) ?([AP])M$', caseSensitive: false)
      .firstMatch(text.trim());
  if (match == null) return null;
  final hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2)!);
  if (hour > 12 || minute > 59) return null;
  final isPm = match.group(3)!.toUpperCase() == 'P';
  return TimeOfDay(hour: hour % 12 + (isPm ? 12 : 0), minute: minute);
}
