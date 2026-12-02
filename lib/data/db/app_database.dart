import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/format_utils.dart';
import '../models/bond_item_model.dart';
import '../models/bond_model.dart';
import '../models/stack_model.dart';
import '../models/sync_models.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _openDatabase();
    return _db!;
  }

  Future<Database> _openDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, AppConstants.dbName);
    return openDatabase(
      fullPath,
      version: AppConstants.dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE stacks (
            id INTEGER PRIMARY KEY,
            stack_name TEXT,
            start_serial INTEGER,
            end_serial INTEGER
          )
        ''');

        await db.execute('''
          CREATE TABLE bonds (
            id INTEGER PRIMARY KEY,
            stack_id INTEGER,
            type TEXT,
            type_label TEXT,
            bond_serial TEXT,
            bond_serial_num INTEGER,
            date TEXT,
            operation_name TEXT,
            received_from TEXT,
            car_number TEXT,
            note TEXT,
            is_missing INTEGER,
            status TEXT,
            status_label TEXT,
            has_image INTEGER,
            image_url TEXT,
            local_image_path TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE bond_items (
            id INTEGER PRIMARY KEY,
            bond_id INTEGER,
            item_description TEXT,
            quantity REAL
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_bonds_serial ON bonds(bond_serial)',
        );
        await db.execute(
          'CREATE INDEX idx_bonds_serial_num ON bonds(bond_serial_num)',
        );
        await db.execute(
          'CREATE INDEX idx_bonds_stack_id ON bonds(stack_id)',
        );
        await db.execute(
          'CREATE INDEX idx_bonds_status ON bonds(status)',
        );
        await db.execute(
          'CREATE INDEX idx_bonds_received_from ON bonds(received_from)',
        );
        await db.execute(
          'CREATE INDEX idx_bond_items_bond_id ON bond_items(bond_id)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE bonds ADD COLUMN local_image_path TEXT',
          );
        }
      },
    );
  }

  /// Atomically overwrites all local tables inside a single SQLite transaction.
  Future<void> replaceAllData(SyncSnapshot snapshot) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('bond_items');
      await txn.delete('bonds');
      await txn.delete('stacks');

      await _batchInsert(
        txn,
        'stacks',
        snapshot.stacks.map((e) => e.toDb()).toList(),
      );
      await _batchInsert(
        txn,
        'bonds',
        snapshot.bonds.map((e) => e.toDb()).toList(),
      );
      await _batchInsert(
        txn,
        'bond_items',
        snapshot.bondItems.map((e) => e.toDb()).toList(),
      );
    });
  }

  Future<void> _batchInsert(
    Transaction txn,
    String table,
    List<Map<String, dynamic>> rows,
  ) async {
    if (rows.isEmpty) return;
    const chunkSize = 500;
    for (var i = 0; i < rows.length; i += chunkSize) {
      final end = (i + chunkSize < rows.length) ? i + chunkSize : rows.length;
      final batch = txn.batch();
      for (var j = i; j < end; j++) {
        batch.insert(table, rows[j]);
      }
      await batch.commit(noResult: true);
    }
  }

  Future<SyncCounts> getCounts() async {
    final db = await database;
    final stacksCount =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM stacks'),
        ) ??
        0;
    final bondsCount =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM bonds'),
        ) ??
        0;
    final itemsCount =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM bond_items'),
        ) ??
        0;
    return SyncCounts(
      stacks: stacksCount,
      bonds: bondsCount,
      bondItems: itemsCount,
    );
  }

  Future<List<Bond>> searchBondsBySerial(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) return [];

    final db = await database;
    final serialNum = FormatUtils.parseSerialNum(query);

    if (serialNum != null) {
      final rows = await db.query(
        'bonds',
        where: 'bond_serial = ? OR bond_serial_num = ?',
        whereArgs: [query, serialNum],
        orderBy: 'CASE WHEN bond_serial = ? THEN 0 ELSE 1 END, id ASC',
      );
      // Note: SQLite CASE param above needs exact args if used in orderBy,
      // so let's sort in Dart for clarity and zero SQLite binding pitfalls.
      final bonds = rows.map(Bond.fromDb).toList();
      bonds.sort((a, b) {
        final aExact = a.bondSerial == query ? 0 : 1;
        final bExact = b.bondSerial == query ? 0 : 1;
        if (aExact != bExact) return aExact.compareTo(bExact);
        return a.id.compareTo(b.id);
      });
      return bonds;
    }

    final rows = await db.query(
      'bonds',
      where: 'bond_serial = ? OR bond_serial LIKE ?',
      whereArgs: [query, '%$query%'],
      orderBy: 'bond_serial ASC, id ASC',
      limit: 50,
    );
    return rows.map(Bond.fromDb).toList();
  }

  Future<List<Bond>> searchBondsByReceiver(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) return [];
    final db = await database;
    final rows = await db.query(
      'bonds',
      where: 'received_from LIKE ?',
      whereArgs: ['%$query%'],
      orderBy: 'COALESCE(bond_serial_num, 2147483647) ASC, id ASC',
      limit: 100,
    );
    return rows.map(Bond.fromDb).toList();
  }

  Future<List<Bond>> searchBondsByItemDescription(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) return [];
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT DISTINCT b.*
      FROM bonds b
      INNER JOIN bond_items bi ON bi.bond_id = b.id
      WHERE bi.item_description LIKE ?
      ORDER BY COALESCE(b.bond_serial_num, 2147483647) ASC, b.id ASC
      LIMIT 100
      ''',
      ['%$query%'],
    );
    return rows.map(Bond.fromDb).toList();
  }

  Future<List<BondItem>> getBondItems(int bondId) async {
    final db = await database;
    final rows = await db.query(
      'bond_items',
      where: 'bond_id = ?',
      whereArgs: [bondId],
      orderBy: 'id ASC',
    );
    return rows.map(BondItem.fromDb).toList();
  }

  Future<BondStack?> getStackById(int stackId) async {
    final db = await database;
    final rows = await db.query(
      'stacks',
      where: 'id = ?',
      whereArgs: [stackId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return BondStack.fromDb(rows.first);
  }

  Future<List<BondStack>> getStacksMatchingSerialNum(int serialNum) async {
    final db = await database;
    final rows = await db.query(
      'stacks',
      where: 'start_serial <= ? AND end_serial >= ?',
      whereArgs: [serialNum, serialNum],
      orderBy: 'id ASC',
    );
    return rows.map(BondStack.fromDb).toList();
  }

  Future<StackStats> getStackStats(int stackId) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT
        COUNT(*) AS total,
        COALESCE(SUM(CASE WHEN status = 'normal' THEN 1 ELSE 0 END), 0) AS normal,
        COALESCE(SUM(CASE WHEN status = 'cancelled' THEN 1 ELSE 0 END), 0) AS cancelled,
        COALESCE(SUM(CASE WHEN status = 'missing' THEN 1 ELSE 0 END), 0) AS missing,
        COALESCE(SUM(CASE WHEN has_image = 1 THEN 1 ELSE 0 END), 0) AS with_image
      FROM bonds
      WHERE stack_id = ?
      ''',
      [stackId],
    );
    if (rows.isEmpty) return StackStats.empty;
    return StackStats.fromDb(rows.first);
  }

  Future<List<Bond>> getBondsInStack(int stackId) async {
    final db = await database;
    final rows = await db.query(
      'bonds',
      where: 'stack_id = ?',
      whereArgs: [stackId],
      orderBy: 'COALESCE(bond_serial_num, 2147483647) ASC, bond_serial ASC, id ASC',
    );
    return rows.map(Bond.fromDb).toList();
  }

  Future<List<Bond>> getNearbyUnassignedBonds(
    int? serialNum, {
    int window = AppConstants.nearbySerialWindow,
  }) async {
    final db = await database;
    if (serialNum != null) {
      final rows = await db.query(
        'bonds',
        where: 'stack_id IS NULL AND bond_serial_num BETWEEN ? AND ?',
        whereArgs: [serialNum - window, serialNum + window],
        orderBy: 'bond_serial_num ASC, id ASC',
      );
      return rows.map(Bond.fromDb).toList();
    }
    final rows = await db.query(
      'bonds',
      where: 'stack_id IS NULL',
      orderBy: 'id ASC',
      limit: 50,
    );
    return rows.map(Bond.fromDb).toList();
  }

  Future<List<StackWithStats>> getAllStacksWithStats() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        s.id,
        s.stack_name,
        s.start_serial,
        s.end_serial,
        COUNT(b.id) AS total,
        COALESCE(SUM(CASE WHEN b.status = 'normal' THEN 1 ELSE 0 END), 0) AS normal,
        COALESCE(SUM(CASE WHEN b.status = 'cancelled' THEN 1 ELSE 0 END), 0) AS cancelled,
        COALESCE(SUM(CASE WHEN b.status = 'missing' THEN 1 ELSE 0 END), 0) AS missing,
        COALESCE(SUM(CASE WHEN b.has_image = 1 THEN 1 ELSE 0 END), 0) AS with_image
      FROM stacks s
      LEFT JOIN bonds b ON b.stack_id = s.id
      GROUP BY s.id, s.stack_name, s.start_serial, s.end_serial
      ORDER BY s.start_serial ASC, s.id ASC
    ''');

    return rows.map((row) {
      return StackWithStats(
        stack: BondStack.fromDb(row),
        stats: StackStats.fromDb(row),
      );
    }).toList();
  }

  Future<List<String>> getDistinctImageUrls() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT DISTINCT image_url
      FROM bonds
      WHERE image_url IS NOT NULL AND TRIM(image_url) != ''
    ''');
    return rows
        .map((r) => r['image_url']?.toString().trim() ?? '')
        .where((u) => u.isNotEmpty)
        .toList();
  }
}
