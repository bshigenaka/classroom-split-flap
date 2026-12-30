import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smartdesk/DatabaseHelper/databasehelper.dart';
import 'package:smartdesk/model/periods.dart';
import 'package:smartdesk/model/settingmanager.dart';
import 'package:smartdesk/screens/mainmenu.dart';
import 'package:smartdesk/widgets/periodDialog.dart';
import 'package:smartdesk/widgets/periodTable.dart';
import 'package:smartdesk/widgets/renameClassDialog.dart';
import 'package:smartdesk/widgets/screenfour.dart';
import 'package:smartdesk/widgets/screenthree.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fake_display.dart';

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

  testWithDisplay('tables 3 and 4 can be filled, up to 8 periods, and used',
      (tester) async {
    final display = await connectFakeDisplay(tester);
    await tester.binding.setSurfaceSize(const Size(850, 600));
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: ScreenFour())));
    await settle(tester);
    for (final table in periodTables) {
      expect(find.text(table), findsOneWidget);
    }

    // An empty table must not send a period of the table chosen before it.
    await tester.tap(find.text('Table 3'));
    await settle(tester);
    expect(find.textContaining('No periods yet'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '1');
    await tester.tap(find.text('Send'));
    await settle(tester);
    expect(find.text('Please Add a Period First'), findsOneWidget);
    expect(display.sent, isEmpty);
    await tester.tap(find.text('OK'));
    await settle(tester);

    // Seven periods are added directly, and the eighth by hand.
    for (var i = 1; i <= 7; i++) {
      await tester.runAsync(() => DatabaseHelper.instance.insertPeriod({
            'tabletype': 'Table 3',
            'period': 'P$i',
            'time': '11:59 PM',
          }));
    }
    await tester.tap(find.text('View Period'));
    await settle(tester);
    final list = find.descendant(
        of: find.byType(AllTables), matching: find.byType(ListView));
    await tester.tap(
        find.descendant(of: list, matching: find.text('Table 3')));
    await settle(tester);
    Future<void> scrollTo(Finder finder) async {
      await tester.dragUntilVisible(finder, list, const Offset(0, -60));
      await settle(tester);
    }

    await scrollTo(find.text('Add period'));
    await tester.tap(find.text('Add period'));
    await settle(tester);
    await tester.enterText(
        find.descendant(
            of: find.byType(PeriodDialog), matching: find.byType(TextFormField)),
        'P8');
    await tester.tap(find.text('Choose time'));
    await settle(tester);
    await tester.tap(find.text('OK'));
    await settle(tester);
    await tester.tap(find.text('SAVE'));
    await settle(tester);
    await scrollTo(find.text('Table 3 is full (8 periods)'));
    expect(find.text('Add period'), findsNothing);

    // Deleting one makes room again, and touches nothing else.
    final before = await periodRows(tester);
    await tester.tap(find.byTooltip('Delete P8'));
    await settle(tester);
    await tester.tap(find.text('DELETE'));
    await settle(tester);
    expect(find.text('Add period'), findsOneWidget);
    expect((await periodRows(tester)).map((r) => r['id']),
        before.where((r) => r['period'] != 'P8').map((r) => r['id']));
    expect(await tester.runAsync(DatabaseHelper.instance.queryAllRows),
        hasLength(3));

    // Closing returns to the same table, with the new periods.
    await tester.tap(find.text('CLOSE'));
    await settle(tester);
    await tester.tap(find.text('P1 - 11:59 PM'));
    await settle(tester);
    await tester.tap(find.text('P3 - 11:59 PM').last);
    await settle(tester);
    expect(find.text('P3 - 11:59 PM'), findsOneWidget);
    await tester.tap(find.text('Table 1'));
    await settle(tester);
    await tester.tap(find.text('Table 3'));
    await settle(tester);
    expect(find.text('P3 - 11:59 PM'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWithDisplay('a round of picks carries on across screens, and can be reset',
      (tester) async {
    final port = await connectFakeDisplay(tester);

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

  testWithDisplay('classes can have letters, and be renamed', (tester) async {
    await connectFakeDisplay(tester);
    await tester.binding.setSurfaceSize(const Size(850, 600));
    SettingManager.mode = 3;
    await tester.pumpWidget(const MaterialApp(home: MainMenu()));
    await settle(tester);

    for (final entry in {'Zoe': ' P1 ', 'Yan': 'p1'}.entries) {
      await tester.tap(find.text('Add Student'));
      await settle(tester);
      final fields = find.descendant(
          of: find.byType(AlertDialog), matching: find.byType(TextFormField));
      await tester.enterText(fields.at(0), entry.value);
      await tester.enterText(fields.at(1), entry.key);
      await tester.tap(find.text('ADD'));
      await settle(tester);
    }
    Future<List<String>> classOf(List<String> names) async => [
          for (final row in (await tester
              .runAsync(DatabaseHelper.instance.queryAllRows))!)
            if (names.contains(row['name'])) row['class'] as String
        ];
    expect(await classOf(['Zoe', 'Yan']), ['P1', 'P1']);

    await tester.tap(find.text('View Students'));
    await settle(tester);
    await tester.tap(find.byTooltip('Rename class P1'));
    await settle(tester);
    final field = find.descendant(
        of: find.byType(RenameClassDialog), matching: find.byType(TextFormField));
    await tester.enterText(field, 'math');
    await tester.tap(find.text('SAVE'));
    await settle(tester);
    expect(find.text('Another class already has this name'), findsOneWidget);
    await tester.enterText(field, 'P2');
    await tester.tap(find.text('SAVE'));
    await settle(tester);
    expect(find.text('Class: P2'), findsOneWidget);
    expect(await classOf(['Zoe', 'Yan']), ['P2', 'P2']);
    expect(await classOf(['Ana', 'Ben', 'Cy']), ['Math', 'Math', 'Math']);
    expect(tester.takeException(), isNull);
  });
}
