import 'package:flutter/foundation.dart';

import '../data/database.dart';
import '../data/models.dart';

/// State of the count in progress. Every change is written to the draft.
class CountController extends ChangeNotifier {
  CountController(this.db, {this.now = DateTime.now});

  final AppDatabase db;
  final DateTime Function() now;

  Currency _currency = Currency.cup;
  List<Denomination> _denominations = const [];
  Map<int, int> _quantities = {};
  bool _saving = false;
  int _loads = 0;
  int _generation = 0;

  Currency get currency => _currency;
  List<Denomination> get denominations => _denominations;

  /// Changes whenever quantities are re-read, so text fields can reset.
  int get generation => _generation;

  int quantityOf(int value) => _quantities[value] ?? 0;

  Iterable<CountLine> get _lines => _quantities.entries.map(
    (e) => CountLine(value: e.key, quantity: e.value),
  );
  int get total => totalOf(_lines);
  int get bills => billsOf(_lines);
  bool get canSave => total > 0 && !_saving;

  Future<void> load() async {
    final load = ++_loads;
    final c = _currency;
    final all = await db.denominations(c);
    final draft = await db.draft(c);
    if (load != _loads) return; // a newer load replaced this one
    _denominations = all.where((d) => d.active).toList();
    _quantities = draft;
    _generation++;
    notifyListeners();
  }

  Future<void> select(Currency c) {
    if (c == _currency) return Future.value();
    _currency = c;
    // Drop the old rows now so nothing typed in them lands in the new currency.
    _denominations = const [];
    _quantities = {};
    notifyListeners();
    return load();
  }

  Future<void> setQuantity(int value, int quantity) {
    if (quantity == 0) {
      _quantities.remove(value);
    } else {
      _quantities[value] = quantity;
    }
    notifyListeners();
    return db.setDraftQuantity(_currency, value, quantity);
  }

  Future<void> clear() async {
    await db.clearDraft(_currency);
    await load();
  }

  Future<void> save(String note) async {
    if (!canSave) return;
    _saving = true;
    notifyListeners();
    try {
      final c = _currency;
      await db.saveCount(c, Map.of(_quantities), note: note.trim(), now: now());
      // Reset here instead of re-reading: a failed read after a successful
      // save must not look like a failed save and invite a duplicate.
      if (c == _currency) {
        _loads++;
        _quantities = {};
        _generation++;
      }
    } finally {
      _saving = false;
      notifyListeners();
    }
  }
}
