import 'package:flutter/material.dart';

import 'database.dart';
import 'models.dart';

/// User preferences. Listeners see a change before it reaches the disk.
class Settings extends ChangeNotifier {
  Settings._(this._db, this._values);

  final AppDatabase _db;
  final Map<String, String> _values;

  /// Unreadable preferences must not keep the app from opening.
  static Future<Settings> load(AppDatabase db) async {
    try {
      return Settings._(db, await db.settings());
    } catch (error) {
      debugPrint('$error');
      return Settings._(db, {});
    }
  }

  ThemeMode get themeMode =>
      ThemeMode.values.asNameMap()[_values['theme']] ?? ThemeMode.light;
  bool get largeText => _values['largeText'] == 'true';
  bool get compactSummary => _values['compactSummary'] == 'true';
  bool get confirmClear => _values['confirmClear'] != 'false';
  bool get askNote => _values['askNote'] != 'false';
  bool get ascending => _values['ascending'] == 'true';
  bool get groupUsed => _values['groupUsed'] == 'true';
  bool get reconcile => _values['reconcile'] != 'false';
  bool get bundleButton => _values['bundleButton'] == 'true';

  /// Currency to open with; null means the last one used.
  Currency? get fixedCurrency =>
      Currency.values.asNameMap()[_values['startCurrency']];
  Currency get initialCurrency =>
      fixedCurrency ??
      Currency.values.asNameMap()[_values['lastCurrency']] ??
      Currency.cup;

  Future<void> setThemeMode(ThemeMode mode) => _put('theme', mode.name);
  Future<void> setLargeText(bool on) => _put('largeText', '$on');
  Future<void> setCompactSummary(bool on) => _put('compactSummary', '$on');
  Future<void> setConfirmClear(bool on) => _put('confirmClear', '$on');
  Future<void> setAskNote(bool on) => _put('askNote', '$on');
  Future<void> setAscending(bool on) => _put('ascending', '$on');
  Future<void> setGroupUsed(bool on) => _put('groupUsed', '$on');
  Future<void> setReconcile(bool on) => _put('reconcile', '$on');
  Future<void> setBundleButton(bool on) => _put('bundleButton', '$on');
  Future<void> setFixedCurrency(Currency? c) =>
      _put('startCurrency', c?.name ?? 'last');
  Future<void> setLastCurrency(Currency c) => _put('lastCurrency', c.name);

  Future<void> _put(String key, String value) {
    _values[key] = value;
    notifyListeners();
    return _db.setSetting(key, value);
  }
}
