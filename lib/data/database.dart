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

const _expectedTable =
    'CREATE TABLE draft_expected '
    '(currency TEXT PRIMARY KEY, amount INTEGER NOT NULL)';
const _bundleColumn = 'ALTER TABLE denominations ADD COLUMN bundle INTEGER';
const _expectedColumn = 'ALTER TABLE counts ADD COLUMN expected INTEGER';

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
        version: 4,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _create,
        onUpgrade: (db, from, to) async {
          if (from < 2) await db.execute(_settingsTable);
          if (from < 3) {
            await db.execute(_expectedTable);
            await db.execute(_expectedColumn);
          }
          if (from < 4) await db.execute(_bundleColumn);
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
        bundle INTEGER,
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
    await db.execute(_expectedTable);
    await db.execute(_expectedColumn);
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
          bundle: r['bundle'] as int?,
        ),
    ];
  }

  /// [bundle]: null restores the default, 0 hides the button.
  Future<void> setDenominationBundle(int id, int? bundle) {
    if (bundle != null) {
      RangeError.checkValueInInterval(bundle, 0, maxQuantity, 'bundle');
    }
    return _db.update(
      'denominations',
      {'bundle': bundle},
      where: 'id = ?',
      whereArgs: [id],
    );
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

  Future<int?> draftExpected(Currency c) async {
    final rows = await _db.query(
      'draft_expected',
      where: 'currency = ?',
      whereArgs: [c.code],
    );
    return rows.isEmpty ? null : rows.single['amount'] as int;
  }

  Future<void> setDraftExpected(Currency c, int? amount) async {
    if (amount == null) {
      await _db.delete(
        'draft_expected',
        where: 'currency = ?',
        whereArgs: [c.code],
      );
    } else {
      RangeError.checkValueInInterval(amount, 1, maxExpected, 'amount');
      await _db.insert('draft_expected', {
        'currency': c.code,
        'amount': amount,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> clearDraft(Currency c) =>
      _db.transaction((txn) => _deleteDraft(txn, c));

  static Future<void> _deleteDraft(Transaction txn, Currency c) async {
    for (final table in ['draft_lines', 'draft_expected']) {
      await txn.delete(table, where: 'currency = ?', whereArgs: [c.code]);
    }
  }

  /// Puts back a cleared draft, unless a new one has been started since.
  Future<void> restoreDraft(
    Currency c,
    Map<int, int> quantities,
    int? expected,
  ) => _db.transaction((txn) async {
    for (final table in ['draft_lines', 'draft_expected']) {
      final started = await txn.query(
        table,
        where: 'currency = ?',
        whereArgs: [c.code],
      );
      if (started.isNotEmpty) return;
    }
    for (final MapEntry(:key, :value) in quantities.entries) {
      await txn.insert('draft_lines', {
        'currency': c.code,
        'value': key,
        'quantity': value,
      });
    }
    if (expected != null) {
      await txn.insert('draft_expected', {
        'currency': c.code,
        'amount': expected,
      });
    }
  });

  /// Saves the quantities and clears the draft of [c] atomically.
  Future<int> saveCount(
    Currency c,
    Map<int, int> quantities, {
    String note = '',
    int? expected,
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
        'expected': expected,
      });
      for (final line in lines) {
        await txn.insert('count_lines', {
          'count_id': id,
          'value': line.value,
          'quantity': line.quantity,
          'custom': line.custom ? 1 : 0,
        });
      }
      await _deleteDraft(txn, c);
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
          expected: r['expected'] as int?,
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

  /// Makes the saved count the draft of its currency, replacing any draft
  /// there. The count itself stays. Hidden denominations it used come back,
  /// or their bills would count without showing.
  Future<Currency> draftFromCount(int countId) => _db.transaction((txn) async {
    final rows = await txn.query(
      'counts',
      where: 'id = ?',
      whereArgs: [countId],
    );
    if (rows.isEmpty) throw StateError('no such count');
    final c = Currency.values.byName(
      (rows.single['currency'] as String).toLowerCase(),
    );
    final lines = await txn.query(
      'count_lines',
      where: 'count_id = ?',
      whereArgs: [countId],
    );
    await _deleteDraft(txn, c);
    for (final line in lines) {
      final value = line['value'] as int;
      await txn.insert('draft_lines', {
        'currency': c.code,
        'value': value,
        'quantity': line['quantity'],
      });
      await txn.insert('denominations', {
        'currency': c.code,
        'value': value,
        'custom': line['custom'],
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await txn.update(
        'denominations',
        {'active': 1},
        where: 'currency = ? AND value = ?',
        whereArgs: [c.code, value],
      );
    }
    final expected = rows.single['expected'] as int?;
    if (expected != null) {
      await txn.insert('draft_expected', {
        'currency': c.code,
        'amount': expected,
      });
    }
    return c;
  });

  Future<void> deleteCount(int id) =>
      _db.delete('counts', where: 'id = ?', whereArgs: [id]);
}
