import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smartdesk/DatabaseHelper/databasehelper.dart';
import 'package:smartdesk/Functions/studentPicker.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final helper = DatabaseHelper.instance;
  late Directory dir;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('smartdesk_picker');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => dir.path);
  });

  setUp(() async {
    final db = await helper.database;
    await db.delete('student');
    await db.delete('picks');
    for (final name in ['Ana', 'Ben', 'Cy', 'Di']) {
      await helper.insert({'name': name, 'class': 'Math'});
    }
    await helper.insert({'name': 'Eli', 'class': 'Art'});
    await helper.insert({'name': 'Fay', 'class': 'Art'});
  });

  tearDownAll(() async {
    await (await helper.database).close();
    await dir.delete(recursive: true);
  });

  Future<String> pick(StudentPicker picker, [String c = 'Math']) async =>
      (await picker.pick(c))!.name;

  test('everyone is picked once per round, with no repeat between rounds',
      () async {
    String? last;
    for (var round = 0; round < 40; round++) {
      final names = <String>[];
      for (var i = 0; i < 4; i++) {
        // A new picker each time has no memory, as after a relaunch.
        names.add(await pick(StudentPicker(random: Random(round * 4 + i))));
      }
      expect(names.toSet(), hasLength(4), reason: 'round $round: $names');
      expect(names.first, isNot(last));
      last = names.last;
    }
  });

  test('progress counts down, and reset covers one class or all', () async {
    final picker = StudentPicker();
    Future<List<int>> left() async => [
          (await picker.progress('Math')).remaining,
          (await picker.progress('Art')).remaining
        ];
    await pick(picker);
    await pick(picker);
    await pick(picker, 'Art');
    expect(await left(), [2, 1]);
    await picker.reset('Math');
    expect(await left(), [4, 1]);
    await pick(picker);
    await picker.reset();
    expect(await left(), [4, 2]);
  });

  test('the pick right after a reset is not the student just picked', () async {
    for (var i = 0; i < 50; i++) {
      final picker = StudentPicker(random: Random(i));
      final before = await pick(picker);
      await picker.reset('Math');
      expect(await pick(picker), isNot(before));
      await picker.reset();
    }
  });

  test('students can be added and deleted in the middle of a round', () async {
    final picker = StudentPicker();
    for (var i = 0; i < 4; i++) {
      await pick(picker);
    }
    await helper.insert({'name': 'New', 'class': 'Math'});
    expect(await pick(picker), 'New');

    // New has the highest id, which SQLite gives to the next student added.
    final id = (await helper.queryClass('Math')).last.id!;
    await helper.delete(id);
    expect(await helper.insert({'name': 'Newer', 'class': 'Math'}), id);
    expect(await pick(picker), 'Newer');
  });

  test('picks are in the file, and survive a visit from the older app',
      () async {
    final name = await pick(StudentPicker());
    final path = p.join(dir.path, 'smartdesk.db');

    // The older app opens the same file as version 4.
    final old = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(version: 4, singleInstance: false));
    final rows = await old.rawQuery('SELECT s.name FROM picks p '
        'JOIN student s ON s.id = p.student_id');
    expect(rows.map((r) => r['name']), [name]);
    await old.close();

    // Coming back to version 5 runs the upgrade again.
    await helper.reopenForTest();
    expect((await StudentPicker().progress('Math')).remaining, 3);
  });

  test('handles an empty class, one student and overlapping picks', () async {
    final picker = StudentPicker();
    expect(await picker.pick('None'), isNull);
    await helper.insert({'name': 'Solo', 'class': 'Solo'});
    expect(await pick(picker, 'Solo'), 'Solo');
    expect(await pick(picker, 'Solo'), 'Solo');
    final names = await Future.wait([for (var i = 0; i < 4; i++) pick(picker)]);
    expect(names.toSet(), hasLength(4));
  });
}
