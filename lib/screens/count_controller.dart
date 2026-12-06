import 'package:flutter/foundation.dart';

import '../data/database.dart';
import '../data/models.dart';

/// What [CountController.clear] removed, to undo it.
typedef Cleared = ({
  Currency currency,
  Map<int, int> quantities,
  int? expected,
});

/// State of the count in progress. Every change is written to the draft.
class CountController extends ChangeNotifier {
  CountController(
    this.db, {
    this.now = DateTime.now,
    this._currency = Currency.cup,
  });

  final AppDatabase db;
  final DateTime Function() now;

  Currency _currency;
  List<Denomination> _denominations = const [];
  Map<int, int> _quantities = {};
  Set<int> _used = {};
  int? _expected;
  bool _saving = false;
  int _loads = 0;
  int _generation = 0;

  Currency get currency => _currency;
  List<Denomination> get denominations => _denominations;

  /// Changes whenever quantities are re-read, so text fields can reset.
  int get generation => _generation;

  int quantityOf(int value) => _quantities[value] ?? 0;

  /// Had a quantity at the last [settle]. Lags behind typing on purpose, so a
  /// grouped row does not move while it is being edited.
  bool isUsed(int value) => _used.contains(value);

  void settle() {
    _used = _quantities.keys.toSet();
    notifyListeners();
  }

  Iterable<CountLine> get _lines => _quantities.entries.map(
    (e) => CountLine(value: e.key, quantity: e.value),
  );
  int get total => totalOf(_lines);
  int get bills => billsOf(_lines);
  bool get canSave => total > 0 && !_saving;
  int? get expected => _expected;

  Future<void> setExpected(int? amount) async {
    final c = _currency;
    await db.setDraftExpected(c, amount);
    if (c != _currency) return;
    _expected = amount;
    notifyListeners();
  }

  Future<void> load() async {
    final load = ++_loads;
    final c = _currency;
    final all = await db.denominations(c);
    final draft = await db.draft(c);
    final expected = await db.draftExpected(c);
    if (load != _loads) return; // a newer load replaced this one
    _denominations = all.where((d) => d.active).toList();
    _quantities = draft;
    _expected = expected;
    _generation++;
    settle();
  }

  Future<void> select(Currency c) {
    if (c == _currency) return Future.value();
    _currency = c;
    // Drop the old rows now so nothing typed in them lands in the new currency.
    _denominations = const [];
    _quantities = {};
    _used = {};
    _expected = null;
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

  /// Null when there was nothing to clear.
  Future<Cleared?> clear() async {
    final cleared = (
      currency: _currency,
      quantities: Map.of(_quantities),
      expected: _expected,
    );
    await db.clearDraft(cleared.currency);
    await load();
    return cleared.quantities.isEmpty && cleared.expected == null
        ? null
        : cleared;
  }

  Future<void> restore(Cleared cleared) async {
    await db.restoreDraft(
      cleared.currency,
      cleared.quantities,
      cleared.expected,
    );
    await load();
  }

  Future<void> save(String note, {bool reconcile = true}) async {
    if (!canSave) return;
    _saving = true;
    notifyListeners();
    try {
      final c = _currency;
      await db.saveCount(
        c,
        Map.of(_quantities),
        note: note.trim(),
        expected: reconcile ? _expected : null,
        now: now(),
      );
      // Reset here instead of re-reading: a failed read after a successful
      // save must not look like a failed save and invite a duplicate.
      if (c == _currency) {
        _loads++;
        _quantities = {};
        _used = {};
        _expected = null;
        _generation++;
      }
    } finally {
      _saving = false;
      notifyListeners();
    }
  }
}
