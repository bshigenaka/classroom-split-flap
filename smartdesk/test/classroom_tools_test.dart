import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smartdesk/DatabaseHelper/databasehelper.dart';
import 'package:smartdesk/model/settingmanager.dart';
import 'package:smartdesk/widgets/periodTable.dart';
import 'package:smartdesk/widgets/screenfour.dart';
import 'package:smartdesk/widgets/screenthree.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Stands in for the display and records what is sent to it.
class FakePort {
  final sent = <String>[];
  void writeBytesFromString(String message) => sent.add(message);
}

/// Lets real database work finish, then rebuilds.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<List<Map<String, dynamic>>> periodRows(WidgetTester tester) async =>
    (await tester.runAsync(DatabaseHelper.instance.queryAllRowsPeriod))!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  // One database for the whole file, created with the schema that shipped
  // before periods could be added or renamed, and filled with old data.
  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('smartdesk_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => dir.path);
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(
      p.join(dir.path, 'smartdesk.db'),
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: (db, _) async {
          await db.execute('CREATE TABLE student (id INTEGER PRIMARY KEY, '
              'name TEXT NOT NULL, class TEXT NOT NULL)');
          await db.execute('CREATE TABLE periods (id INTEGER PRIMARY KEY, '
              'tabletype TEXT NOT NULL, period TEXT NOT NULL, '
              'time TEXT NOT NULL)');
        },
      ),
    );
    for (final name in ['Ana', 'Ben', 'Cy']) {
      await db.insert('student', {'name': name, 'class': 'Math'});
    }
    for (final row in [
      ['Table 1', 'Period 1', '09:55 AM'],
      ['Table 1', 'Period 2', '0:05 PM'],
      ['Table 2', 'Period 1', '00:00 AM'],
    ]) {
      await db.insert('periods',
          {'tabletype': row[0], 'period': row[1], 'time': row[2]});
    }
    await db.close();
  });

  tearDownAll(() async {
    await (await DatabaseHelper.instance.database).close();
    await dir.delete(recursive: true);
  });

  testWidgets('periods can be renamed and added next to saved ones',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AllTables()));
    await settle(tester);
    await tester.tap(find.text('Table 1'));
    await settle(tester);
    expect(find.text('Period 1  09:55 AM'), findsOneWidget);
    expect(find.text('Period 2  0:05 PM'), findsOneWidget);

    // Rename only: the saved time must stay as it was.
    await tester.tap(find.byTooltip('Edit Period 2'));
    await settle(tester);
    await tester.enterText(find.byType(TextFormField), ' Lunch ');
    await tester.tap(find.text('SAVE'));
    await settle(tester);
    expect(find.text('Lunch  0:05 PM'), findsOneWidget,
        reason: 'the table stays open and shows the new name');

    // Add: name and time are required, and a name can't be used twice.
    await tester.tap(find.text('Add period'));
    await settle(tester);
    await tester.tap(find.text('SAVE'));
    await settle(tester);
    expect(find.text('Please enter the period name'), findsOneWidget);
    expect(find.text('Please choose a time'), findsOneWidget);
    await tester.tap(find.text('Choose time'));
    await settle(tester);
    await tester.tap(find.text('OK'));
    await settle(tester);
    await tester.enterText(find.byType(TextFormField), 'period 1');
    await tester.tap(find.text('SAVE'));
    await settle(tester);
    expect(find.text('Table 1 already has this period'), findsOneWidget);
    expect(await periodRows(tester), hasLength(3));
    await tester.enterText(find.byType(TextFormField), 'Homeroom');
    await tester.tap(find.text('SAVE'));
    await settle(tester);
    expect(find.textContaining('Homeroom  '), findsOneWidget);

    final rows = await periodRows(tester);
    expect(rows, hasLength(4));
    expect(rows.take(3).map((r) => [r['tabletype'], r['period'], r['time']]), [
      ['Table 1', 'Period 1', '09:55 AM'],
      ['Table 1', 'Lunch', '0:05 PM'],
      ['Table 2', 'Period 1', '00:00 AM'],
    ]);
    expect(rows.last['tabletype'], 'Table 1');
    expect(rows.last['period'], 'Homeroom');
  });

  testWidgets('the timer screen lists added and renamed periods',
      (tester) async {
    await tester.runAsync(() => DatabaseHelper.instance.insertPeriod({
          'tabletype': 'Table 1',
          'period': 'WWWWWWWWWWWWWWWWWWWW',
          'time': '10:58 AM',
        }));
    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ScreenFour())));
    await settle(tester);
    await tester.tap(find.text('Period 1 - 09:55 AM'));
    await settle(tester);
    expect(find.text('Lunch - 0:05 PM'), findsWidgets);
    expect(find.textContaining('Homeroom - '), findsWidgets);
    await tester.tap(find.textContaining('Homeroom - ').last);
    await settle(tester);
    expect(find.textContaining('Homeroom - '), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a round of picks carries on across screens, and can be reset',
      (tester) async {
    final port = FakePort();
    SettingManager.port = port;

    Future<void> openScreen() async {
      // A new key rebuilds the screen, as moving between screens does.
      await tester.pumpWidget(MaterialApp(
          key: UniqueKey(), home: const Scaffold(body: Screenthree())));
      await settle(tester);
      await tester.tap(find.text('Select Class'), warnIfMissed: false);
      await settle(tester);
      await tester.tap(find.text('Math').last);
      await settle(tester);
    }

    Future<String> pick() async {
      port.sent.clear();
      await tester.tap(find.text('Select Random Student'));
      await settle(tester);
      await tester.pump(const Duration(seconds: 5));
      expect(port.sent, hasLength(2));
      expect(port.sent.first, '');
      expect(find.text('Selected Student : ${port.sent.last}'), findsOneWidget);
      return port.sent.last;
    }

    await openScreen();
    expect(find.text('3 of 3 students left to pick'), findsOneWidget);
    final names = [await pick(), await pick()];
    expect(find.text('1 of 3 students left to pick'), findsOneWidget);

    await openScreen();
    expect(find.text('1 of 3 students left to pick'), findsOneWidget);
    names.add(await pick());
    expect(names.toSet(), {'Ana', 'Ben', 'Cy'});
    expect(find.text('Everyone has been picked. The next pick starts over.'),
        findsOneWidget);

    expect(await pick(), isNot(names.last));
    expect(find.text('2 of 3 students left to pick'), findsOneWidget);

    await tester.tap(find.text('Reset picks'));
    await settle(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(find.text('2 of 3 students left to pick'), findsOneWidget);
    await tester.tap(find.text('Reset picks'));
    await settle(tester);
    await tester.tap(find.text('Only Math'));
    await settle(tester);
    expect(find.text('3 of 3 students left to pick'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
