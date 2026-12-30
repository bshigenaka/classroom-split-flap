import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:smartdesk/Functions/periodTime.dart';

void main() {
  test('every time of day survives saving, and the countdown can read it', () {
    for (var hour = 0; hour < 24; hour++) {
      for (var minute = 0; minute < 60; minute++) {
        final time = TimeOfDay(hour: hour, minute: minute);
        final text = formatPeriodTime(time);
        expect(parsePeriodTime(text), time);
        final parsed = DateFormat('h:mm a').parse(text);
        expect(TimeOfDay.fromDateTime(parsed), time);
      }
    }
  });

  test('reads times saved by older versions', () {
    expect(parsePeriodTime('09:55 AM'), const TimeOfDay(hour: 9, minute: 55));
    expect(parsePeriodTime('9:05 PM'), const TimeOfDay(hour: 21, minute: 5));
    expect(parsePeriodTime('00:00 AM'), const TimeOfDay(hour: 0, minute: 0));
    expect(parsePeriodTime('0:05 PM'), const TimeOfDay(hour: 12, minute: 5));
    expect(parsePeriodTime('nonsense'), isNull);
  });
}
