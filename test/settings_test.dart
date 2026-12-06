import 'dart:io';

import 'package:contadora_billetes/data/database.dart';
import 'package:contadora_billetes/data/models.dart';
import 'package:contadora_billetes/data/settings.dart';
import 'package:contadora_billetes/main.dart';
import 'package:contadora_billetes/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late Settings settings;
  setUp(() async {
    db = await openTestDb();
    settings = await Settings.load(db);
  });
  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester t) async {
    await t.pumpWidget(ContadoraApp(db: db, settings: settings));
    await t.pumpAndSettle();
  }

  Future<void> openSettings(WidgetTester t) async {
    await t.tap(find.byTooltip('Configuración'));
    await t.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester t, Finder target) async {
    await t.scrollUntilVisible(
      target,
      200,
      scrollable: find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await t.pumpAndSettle();
  }

  Finder qty(int v) => find.byKey(ValueKey('qty-CUP-$v'));

  test('valores por defecto y persistencia', () async {
    expect(settings.themeMode, ThemeMode.light);
    expect(settings.largeText, isFalse);
    expect(settings.compactSummary, isFalse);
    expect(settings.confirmClear, isTrue);
    expect(settings.askNote, isTrue);
    expect(settings.ascending, isFalse);
    expect(settings.groupUsed, isFalse);
    expect(settings.reconcile, isTrue);
    expect(settings.bundleButton, isFalse);
    expect(settings.fixedCurrency, isNull);
    expect(settings.initialCurrency, Currency.cup);
    await settings.setThemeMode(ThemeMode.dark);
    await settings.setAskNote(false);
    await settings.setLastCurrency(Currency.usd);
    final again = await Settings.load(db);
    expect(again.themeMode, ThemeMode.dark);
    expect(again.askNote, isFalse);
    expect(again.initialCurrency, Currency.usd);
    await again.setFixedCurrency(Currency.cup);
    expect(again.initialCurrency, Currency.cup);
    await again.setFixedCurrency(null);
    expect(again.initialCurrency, Currency.usd);
  });

  test('una base de la versión 1 se actualiza sin perder datos', () async {
    final dir = await Directory.systemTemp.createTemp('fajo');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/v1.db';
    final old = await databaseFactoryFfiNoIsolate.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE draft_lines (currency TEXT, value INTEGER, '
            'quantity INTEGER)',
          );
          await db.execute(
            'CREATE TABLE denominations (id INTEGER PRIMARY KEY, '
            'currency TEXT, value INTEGER, active INTEGER, custom INTEGER)',
          );
          await db.execute(
            'CREATE TABLE counts (id INTEGER PRIMARY KEY, created_at INTEGER, '
            'currency TEXT, note TEXT, total INTEGER)',
          );
        },
      ),
    );
    await old.insert('draft_lines', {
      'currency': 'CUP',
      'value': 100,
      'quantity': 3,
    });
    await old.insert('denominations', {
      'currency': 'CUP',
      'value': 500,
      'active': 1,
      'custom': 0,
    });
    await old.insert('counts', {
      'created_at': 0,
      'currency': 'CUP',
      'note': 'vieja',
      'total': 5,
    });
    await old.close();
    final upgraded = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    addTearDown(upgraded.close);
    expect(await upgraded.draft(Currency.cup), {100: 3});
    final kept = (await upgraded.counts()).single;
    expect((kept.note, kept.total, kept.expected), ('vieja', 5, null));
    final den = (await upgraded.denominations(Currency.cup)).single;
    expect((den.value, den.bundle, den.bundleSize), (500, null, 50));
    await upgraded.setDenominationBundle(den.id, 25);
    expect((await upgraded.denominations(Currency.cup)).single.bundleSize, 25);
    await upgraded.setDraftExpected(Currency.cup, 400);
    expect(await upgraded.draftExpected(Currency.cup), 400);
    await upgraded.setSetting('theme', 'dark');
    expect(await upgraded.settings(), {'theme': 'dark'});
  });

  testWidgets('apariencia: tema y texto se aplican al instante', (t) async {
    await pumpApp(t);
    await openSettings(t);
    await t.tap(find.text('Oscuro'));
    await t.tap(find.text('Grande'));
    await t.pumpAndSettle();
    final context = t.element(find.byType(SettingsScreen));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(MediaQuery.textScalerOf(context).scale(10), closeTo(13, 0.01));
  });

  testWidgets('sin confirmación al limpiar ni nota al guardar', (t) async {
    await settings.setConfirmClear(false);
    await settings.setAskNote(false);
    await db.setDraftQuantity(Currency.cup, 100, 2);
    await pumpApp(t);
    await t.tap(find.text('Guardar cuenta'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect((await db.counts()).single.total, 200);
    await t.pump(const Duration(seconds: 5)); // the notice covers the buttons
    await t.pumpAndSettle();
    await t.enterText(qty(100), '4');
    await t.tap(find.text('Limpiar'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(await db.draft(Currency.cup), isEmpty);
  });

  testWidgets('orden de menor a mayor desde configuración', (t) async {
    await pumpApp(t);
    await openSettings(t);
    await scrollTo(t, find.text('Menor primero'));
    await t.tap(find.text('Menor primero'));
    await t.pumpAndSettle();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(t.getTopLeft(qty(1)).dy, lessThan(t.getTopLeft(qty(3)).dy));
  });

  testWidgets('agrupa los billetes con cantidad al dejar la fila', (t) async {
    await settings.setGroupUsed(true);
    await pumpApp(t);
    double top(int v) => t.getTopLeft(qty(v)).dy;
    bool focused(int v) => t
        .widget<EditableText>(
          find.descendant(of: qty(v), matching: find.byType(EditableText)),
        )
        .focusNode
        .hasFocus;
    await t.showKeyboard(qty(500));
    t.testTextInput.enterText('4');
    await t.pumpAndSettle();
    expect(top(500), greaterThan(top(20000)), reason: 'quieta al escribir');
    final start = top(500);
    await t.testTextInput.receiveAction(TextInputAction.next);
    await t.pump(); // focus moves
    await t.pump(); // rows reorder
    await t.pump(const Duration(milliseconds: 300));
    final midway = top(500);
    await t.pumpAndSettle();
    expect(midway, lessThan(start), reason: 'ya salió');
    expect(midway, greaterThan(top(500)), reason: 'aún no llegó');
    expect(top(500), lessThan(top(20000)));
    expect(focused(200), isTrue, reason: '"siguiente" conserva el foco');
    await t.testTextInput.receiveAction(TextInputAction.next);
    await t.pumpAndSettle();
    expect(focused(100), isTrue);
    await t.enterText(qty(500), '');
    await t.pumpAndSettle();
    expect(top(500), lessThan(top(20000)), reason: 'quieta al borrar');
    await t.showKeyboard(qty(1000)); // may be scrolled out of view
    await t.pumpAndSettle();
    expect(top(500), greaterThan(top(20000)));
  });

  testWidgets('desde configuración: ocultar y añadir denominaciones', (
    t,
  ) async {
    await pumpApp(t);
    await openSettings(t);
    await scrollTo(t, find.text('Denominaciones CUP'));
    await t.tap(find.text('Denominaciones CUP'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('den-20000')));
    await t.pumpAndSettle();
    await t.tap(find.text('Añadir'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '50000');
    await t.tap(find.text('Aceptar'));
    await t.pumpAndSettle();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(qty(20000), findsNothing);
    expect(qty(50000), findsOneWidget);
    expect(find.text('No verificada'), findsOneWidget);
  });

  testWidgets('resumen compacto: ocupa menos y conserva todo', (t) async {
    await db.setDraftQuantity(Currency.cup, 20000, 9999999);
    await pumpApp(t);
    final normal = t.getTopLeft(qty(20000)).dy;
    await settings.setCompactSummary(true);
    await t.pumpAndSettle();
    expect(t.getTopLeft(qty(20000)).dy, lessThan(normal - 50));
    expect(find.text('9 999 999 billetes'), findsOneWidget);
    await t.tap(find.text('USD'));
    await t.pumpAndSettle();
    expect(find.text('TOTAL · USD'), findsOneWidget);
  });

  testWidgets('resumen compacto: el monto queda pegado a la derecha', (
    t,
  ) async {
    await settings.setCompactSummary(true);
    await pumpApp(t);
    final screen = t.getSize(find.byType(ContadoraApp)).width;
    // 14 of card margin plus 14 of padding.
    expect(
      t.getTopRight(find.byKey(const ValueKey('total'))).dx,
      closeTo(screen - 28, 0.5),
    );
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('resumen compacto en pantalla pequeña, letra x$scale', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      await settings.setCompactSummary(true);
      await db.setDraftQuantity(Currency.cup, 20000, 9999999);
      await pumpApp(t);
      expect(t.takeException(), isNull);
      await t.tap(find.text('USD'));
      await t.pumpAndSettle();
      expect(find.text('TOTAL · USD'), findsOneWidget);
    });
  }

  testWidgets('abre con la última moneda usada', (t) async {
    await pumpApp(t);
    await t.tap(find.text('USD'));
    await t.pumpAndSettle();
    await t.pumpWidget(const SizedBox());
    settings = await Settings.load(db);
    await pumpApp(t);
    expect(find.text('TOTAL · USD'), findsOneWidget);
  });

  testWidgets('pantalla pequeña, letra x2 más Grande, oscuro: sin desbordes', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await settings.setLargeText(true);
    await settings.setThemeMode(ThemeMode.dark);
    await pumpApp(t);
    expect(t.takeException(), isNull);
    await openSettings(t);
    await t.drag(find.byType(ListView), const Offset(0, -2000));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
