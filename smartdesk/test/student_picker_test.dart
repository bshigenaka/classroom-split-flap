import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:smartdesk/Functions/studentPicker.dart';
import 'package:smartdesk/model/nameandid.dart';

List<StudenNameID> students(List<int> ids) =>
    [for (final id in ids) StudenNameID(id: id, name: 'S$id')];

void main() {
  test('never picks the same student twice in a row, and reaches everyone', () {
    final picker = StudentPicker(random: Random(1));
    final roster = students([1, 2, 3, 4]);
    final seen = <int>{};
    int? last;
    for (var i = 0; i < 2000; i++) {
      final id = picker.pick('A', roster)!.id;
      expect(id, isNot(last));
      seen.add(id);
      last = id;
    }
    expect(seen, {1, 2, 3, 4});
  });

  test('remembers the last student of each class separately', () {
    final picker = StudentPicker(random: Random(2));
    int? lastA;
    int? lastB;
    for (var i = 0; i < 500; i++) {
      final a = picker.pick('A', students([1, 2, 3]))!.id;
      final b = picker.pick('B', students([4, 5, 6]))!.id;
      expect(a, isNot(lastA));
      expect(b, isNot(lastB));
      lastA = a;
      lastB = b;
    }
  });

  test('handles one student, no students and a removed student', () {
    final picker = StudentPicker();
    expect(picker.pick('A', []), isNull);
    expect(picker.pick('A', students([1]))!.id, 1);
    expect(picker.pick('A', students([1]))!.id, 1);
    expect(picker.pick('A', students([2]))!.id, 2);
  });
}
