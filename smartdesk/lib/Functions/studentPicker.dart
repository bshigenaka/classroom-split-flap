import 'dart:math';

import '../model/nameandid.dart';

/// Picks a random student without choosing the same one twice in a row.
///
/// The last pick is remembered per class, by student id, for as long as the app
/// is open. Use [instance] in the app: the screens are rebuilt when the user
/// moves between them, so the memory can't live in a widget's state.
class StudentPicker {
  StudentPicker({Random? random}) : _random = random ?? Random();

  static final StudentPicker instance = StudentPicker();

  final Random _random;
  final Map<String, int> _lastPickedId = {};

  /// Returns null when [students] is empty. A class with only one student
  /// always returns that student.
  StudenNameID? pick(String className, List<StudenNameID> students) {
    if (students.isEmpty) return null;

    final lastId = _lastPickedId[className];
    final others = students.where((s) => s.id != lastId).toList();
    final candidates = others.isEmpty ? students : others;

    final picked = candidates[_random.nextInt(candidates.length)];
    _lastPickedId[className] = picked.id;
    return picked;
  }
}
