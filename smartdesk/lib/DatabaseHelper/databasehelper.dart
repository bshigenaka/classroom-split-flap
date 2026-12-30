import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../model/student.dart';

class DatabaseHelper {
  static final _databaseName = "smartdesk.db";
  static final _databaseVersion = 5;

  static final table = 'student';
  static final columnId = 'id';
  static final columnName = 'name';
  static final columnClass = 'class';

  static final table1 = 'periods';
  static final table1Type = 'tabletype';
  static final table1Id = 'id';
  static final table1Period = 'period';
  static final table1Time = 'time';

  // Students already chosen in the current round. A higher id is a later pick.
  static final tablePicks = 'picks';
  static final picksStudentId = 'student_id';


  // Private constructor to prevent instantiation
  DatabaseHelper._privateConstructor();
  static final DatabaseHelper instance = DatabaseHelper._privateConstructor();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// Closes the database so that the next use opens the file again, as a
  /// relaunch does.
  @visibleForTesting
  Future<void> reopenForTest() async {
    await _database?.close();
    _database = null;
  }

  Future<Database> _initDatabase() async {
    sqfliteFfiInit();
    final databaseFactory = databaseFactoryFfi;
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final path = join(documentsDirectory.path, _databaseName);
    return await databaseFactory.openDatabase(path,
        options: OpenDatabaseOptions(version: _databaseVersion, onCreate: _onCreate, onUpgrade: _onUpgrade));
  }

  // Version 5 added the picks table. Students and periods are left alone.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 5) await _createPicksTable(db);
  }

  // The table can already exist: opening the database with an older copy of the
  // app sets its version back, and this then runs again.
  Future<void> _createPicksTable(Database db) async {
    await db.execute('''
          CREATE TABLE IF NOT EXISTS $tablePicks (
        $columnId INTEGER PRIMARY KEY,
        $picksStudentId INTEGER NOT NULL UNIQUE
      )
    ''');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
          CREATE TABLE $table (
        $columnId INTEGER PRIMARY KEY,
        $columnName TEXT NOT NULL,
        $columnClass TEXT NOT NULL
      )
    ''');

    await db.execute('''
          CREATE TABLE $table1 (
        $columnId INTEGER PRIMARY KEY,
        $table1Type TEXT NOT NULL,
        $table1Period TEXT NOT NULL,
        $table1Time TEXT NOT NULL
      )
    ''');

    await _createPicksTable(db);
  }


  Future<bool> updateColumnName(int id, String newName) async {
    Database db = await instance.database;
    int rowsUpdated = await db.update(
      table,
      {'$columnName': newName},
      where: '$columnId = ?',
      whereArgs: [id],
    );
    print('Rows updated: $rowsUpdated');
    return true;


  }


  Future<bool> updatePeriod(int id, String period, String time) async {
    Database db = await instance.database;
    int rowsUpdated = await db.update(
      table1,
      {'$table1Period': period, '$table1Time': time},
      where: '$table1Id = ?',
      whereArgs: [id],
    );
    print('Rows updated: $rowsUpdated');
    return true;


  }

  Future<void> deletePeriod(int id) async {
    Database db = await instance.database;
    await db.delete(table1, where: '$table1Id = ?', whereArgs: [id]);
  }

  Future<bool> delete(int id) async {
    Database db = await instance.database;
    // SQLite can give a deleted student's id to the next one added, who must
    // not start out as already picked.
    await db.delete(tablePicks, where: '$picksStudentId = ?', whereArgs: [id]);
    int rowsdeleted = await db.delete(
      table,
      where: '$columnId = ?',
      whereArgs: [id],
    );
    print('Rows updated: $rowsdeleted');
    return true;


  }


  /// Moves every student of one class to a class with another name.
  Future<void> renameClass(String oldName, String newName) async {
    Database db = await instance.database;
    await db.update(table, {columnClass: newName},
        where: '$columnClass = ?', whereArgs: [oldName]);
  }

  Future<int> insert(Map<String, dynamic> row) async {
    Database db = await instance.database;
    return await db.insert(table, row);
  }

  Future<int> insertPeriod(Map<String, dynamic> row) async {
    Database db = await instance.database;
    return await db.insert(table1, row);
  }

  Future<List<Map<String, dynamic>>> queryAllRows() async {
    Database db = await instance.database;
    return await db.query(table);
  }
  Future<List<Map<String, dynamic>>> queryAllRowsPeriod() async {
    Database db = await instance.database;
    return await db.query(table1);
  }

  Future<List<Student>> queryClass(String className,
      [DatabaseExecutor? executor]) async {
    final db = executor ?? await instance.database;
    final rows = await db.query(table,
        where: '$columnClass = ?', whereArgs: [className], orderBy: columnId);
    return rows.map((row) => Student.fromMap(row)).toList();
  }

  /// Ids of the students picked this round in a class, oldest pick first.
  Future<List<int>> queryPickedIds(String className,
      [DatabaseExecutor? executor]) async {
    final db = executor ?? await instance.database;
    final rows = await db.rawQuery('''
      SELECT p.$picksStudentId FROM $tablePicks p
      JOIN $table s ON s.$columnId = p.$picksStudentId
      WHERE s.$columnClass = ? ORDER BY p.$columnId
    ''', [className]);
    return rows.map((row) => row[picksStudentId] as int).toList();
  }

  /// Lets [choose] pick from a class and saves the choice. Choosing someone who
  /// was already picked starts a new round.
  Future<Student?> pickStudent(String className,
      Student? Function(List<Student> students, List<int> pickedIds) choose) async {
    Database db = await instance.database;
    return await db.transaction((txn) async {
      final pickedIds = await queryPickedIds(className, txn);
      final student = choose(await queryClass(className, txn), pickedIds);
      if (student == null) return null;
      if (pickedIds.contains(student.id)) await clearPicks(className, txn);
      await txn.insert(tablePicks, {picksStudentId: student.id});
      return student;
    });
  }

  /// Forgets the picks of one class, or of every class when it is null.
  Future<void> clearPicks(String? className, [DatabaseExecutor? executor]) async {
    final db = executor ?? await instance.database;
    if (className == null) {
      await db.delete(tablePicks);
    } else {
      await db.delete(tablePicks,
          where: '$picksStudentId IN '
              '(SELECT $columnId FROM $table WHERE $columnClass = ?)',
          whereArgs: [className]);
    }
  }

}

