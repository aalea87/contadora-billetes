import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'models.dart';

const _seed = {
  Currency.cup: [
    1,
    3,
    5,
    10,
    20,
    50,
    100,
    200,
    500,
    1000,
    2000,
    5000,
    10000,
    20000,
  ],
  Currency.usd: [1, 2, 5, 10, 20, 50, 100],
};

const _settingsTable =
    'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)';

class AppDatabase {
  AppDatabase._(this._db);

  final Database _db;

  static Future<AppDatabase> open({
    DatabaseFactory? factory,
    String? path,
  }) async {
    // The browser has no native SQLite: it runs as wasm and stores in IndexedDB.
    final f = factory ?? (kIsWeb ? databaseFactoryFfiWeb : databaseFactory);
    final db = await f.openDatabase(
      path ?? p.join(await f.getDatabasesPath(), 'contadora.db'),
      options: OpenDatabaseOptions(
        version: 2,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _create,
        onUpgrade: (db, from, to) async {
          if (from < 2) await db.execute(_settingsTable);
        },
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _create(Database db, int version) async {
    await db.execute('''
      CREATE TABLE denominations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        currency TEXT NOT NULL,
        value INTEGER NOT NULL,
        active INTEGER NOT NULL DEFAULT 1,
        custom INTEGER NOT NULL DEFAULT 0,
        UNIQUE (currency, value)
      )''');
    await db.execute('''
      CREATE TABLE counts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        created_at INTEGER NOT NULL,
        currency TEXT NOT NULL,
        note TEXT NOT NULL,
        total INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE count_lines (
        count_id INTEGER NOT NULL REFERENCES counts (id) ON DELETE CASCADE,
        value INTEGER NOT NULL,
        quantity INTEGER NOT NULL,
        custom INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE draft_lines (
        currency TEXT NOT NULL,
        value INTEGER NOT NULL,
        quantity INTEGER NOT NULL,
        UNIQUE (currency, value)
      )''');
    await db.execute(_settingsTable);
    for (final MapEntry(key: currency, value: values) in _seed.entries) {
      for (final value in values) {
        await db.insert('denominations', {
          'currency': currency.code,
          'value': value,
        });
      }
    }
  }

  Future<void> close() => _db.close();

  Future<Map<String, String>> settings() async => {
    for (final r in await _db.query('settings'))
      r['key'] as String: r['value'] as String,
  };

  Future<void> setSetting(String key, String value) => _db.insert('settings', {
    'key': key,
    'value': value,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<List<Denomination>> denominations(Currency c) async {
    final rows = await _db.query(
      'denominations',
      where: 'currency = ?',
      whereArgs: [c.code],
      orderBy: 'value DESC',
    );
    return [
      for (final r in rows)
        Denomination(
          id: r['id'] as int,
          currency: c,
          value: r['value'] as int,
          active: r['active'] == 1,
          custom: r['custom'] == 1,
        ),
    ];
  }

  Future<void> addDenomination(Currency c, int value) async {
    RangeError.checkValueInInterval(value, 1, maxDenomination, 'value');
    await _db.transaction((txn) async {
      final existing = await txn.query(
        'denominations',
        where: 'currency = ? AND value = ?',
        whereArgs: [c.code, value],
      );
      if (existing.isNotEmpty) throw StateError('duplicate denomination');
      await txn.insert('denominations', {
        'currency': c.code,
        'value': value,
        'custom': 1,
      });
    });
  }

  Future<void> setDenominationActive(int id, bool active) =>
      _db.transaction((txn) async {
        await txn.update(
          'denominations',
          {'active': active ? 1 : 0},
          where: 'id = ?',
          whereArgs: [id],
        );
        if (!active) {
          await txn.rawDelete(
            'DELETE FROM draft_lines WHERE (currency, value) IN '
            '(SELECT currency, value FROM denominations WHERE id = ?)',
            [id],
          );
        }
      });

  Future<Map<int, int>> draft(Currency c) async {
    final rows = await _db.query(
      'draft_lines',
      where: 'currency = ?',
      whereArgs: [c.code],
    );
    return {for (final r in rows) r['value'] as int: r['quantity'] as int};
  }

  Future<void> setDraftQuantity(Currency c, int value, int quantity) async {
    RangeError.checkValueInInterval(quantity, 0, maxQuantity, 'quantity');
    if (quantity == 0) {
      await _db.delete(
        'draft_lines',
        where: 'currency = ? AND value = ?',
        whereArgs: [c.code, value],
      );
    } else {
      await _db.insert('draft_lines', {
        'currency': c.code,
        'value': value,
        'quantity': quantity,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> clearDraft(Currency c) =>
      _db.delete('draft_lines', where: 'currency = ?', whereArgs: [c.code]);

  /// Saves the quantities and clears the draft of [c] atomically.
  Future<int> saveCount(
    Currency c,
    Map<int, int> quantities, {
    String note = '',
    required DateTime now,
  }) async {
    for (final q in quantities.values) {
      RangeError.checkValueInInterval(q, 0, maxQuantity, 'quantity');
    }
    return _db.transaction((txn) async {
      final custom = {
        for (final r in await txn.query(
          'denominations',
          where: 'currency = ? AND custom = 1',
          whereArgs: [c.code],
        ))
          r['value'] as int,
      };
      final lines = [
        for (final MapEntry(:key, :value) in quantities.entries)
          if (value > 0)
            CountLine(
              value: key,
              quantity: value,
              custom: custom.contains(key),
            ),
      ];
      final total = totalOf(lines);
      if (total == 0) throw StateError('empty count');
      final id = await txn.insert('counts', {
        'created_at': now.millisecondsSinceEpoch,
        'currency': c.code,
        'note': note,
        'total': total,
      });
      for (final line in lines) {
        await txn.insert('count_lines', {
          'count_id': id,
          'value': line.value,
          'quantity': line.quantity,
          'custom': line.custom ? 1 : 0,
        });
      }
      await txn.delete(
        'draft_lines',
        where: 'currency = ?',
        whereArgs: [c.code],
      );
      return id;
    });
  }

  Future<List<SavedCount>> counts({Currency? currency}) async {
    final rows = await _db.query(
      'counts',
      where: currency == null ? null : 'currency = ?',
      whereArgs: currency == null ? null : [currency.code],
      orderBy: 'created_at DESC, id DESC',
    );
    return [
      for (final r in rows)
        SavedCount(
          id: r['id'] as int,
          createdAt: DateTime.fromMillisecondsSinceEpoch(
            r['created_at'] as int,
          ),
          currency: Currency.values.byName(
            (r['currency'] as String).toLowerCase(),
          ),
          note: r['note'] as String,
          total: r['total'] as int,
        ),
    ];
  }

  Future<List<CountLine>> countLines(int countId) async {
    final rows = await _db.query(
      'count_lines',
      where: 'count_id = ?',
      whereArgs: [countId],
      orderBy: 'value DESC',
    );
    return [
      for (final r in rows)
        CountLine(
          value: r['value'] as int,
          quantity: r['quantity'] as int,
          custom: r['custom'] == 1,
        ),
    ];
  }

  Future<void> deleteCount(int id) =>
      _db.delete('counts', where: 'id = ?', whereArgs: [id]);
}
