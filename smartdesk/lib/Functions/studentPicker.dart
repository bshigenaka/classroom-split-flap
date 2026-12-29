import 'dart:math';

import '../DatabaseHelper/databasehelper.dart';
import '../model/student.dart';

/// How far a class is through its current round of picks.
class PickProgress {
  const PickProgress({required this.remaining, required this.total});

  final int remaining;
  final int total;
}

/// Picks random students so that everyone in a class is chosen once before
/// anyone is chosen again. Picks are saved in the database, so a round carries
/// on after the app is closed.
class StudentPicker {
  StudentPicker({Random? random}) : _random = random ?? Random();

  static final StudentPicker instance = StudentPicker();

  final Random _random;
  final DatabaseHelper _helper = DatabaseHelper.instance;

  // Survives a manual reset, so the next pick isn't the student just chosen.
  final Map<String, int> _lastPickedId = {};

  /// Returns null when the class has no students. A new round starts by itself
  /// once everyone has been picked, and never opens with the student who closed
  /// the last one, unless they are the only student.
  Future<Student?> pick(String className) {
    return _helper.pickStudent(className, (students, pickedIds) {
      if (students.isEmpty) return null;

      final last = pickedIds.isEmpty ? _lastPickedId[className] : pickedIds.last;
      var pool = students.where((s) => !pickedIds.contains(s.id)).toList();
      if (pool.isEmpty) pool = students;
      final notLast = pool.where((s) => s.id != last).toList();
      if (notLast.isNotEmpty) pool = notLast;

      final picked = pool[_random.nextInt(pool.length)];
      _lastPickedId[className] = picked.id!;
      return picked;
    });
  }

  Future<PickProgress> progress(String className) async {
    final students = await _helper.queryClass(className);
    final pickedIds = await _helper.queryPickedIds(className);
    return PickProgress(
      remaining: students.where((s) => !pickedIds.contains(s.id)).length,
      total: students.length,
    );
  }

  /// Puts everyone back in the pool, for one class or, without [className],
  /// for every class.
  Future<void> reset([String? className]) => _helper.clearPicks(className);
}
