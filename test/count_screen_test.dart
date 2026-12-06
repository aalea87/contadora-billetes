import 'package:contadora_billetes/data/database.dart';
import 'package:contadora_billetes/data/models.dart';
import 'package:contadora_billetes/data/settings.dart';
import 'package:contadora_billetes/main.dart';
import 'package:contadora_billetes/screens/count_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  setUp(() async => db = await openTestDb());
  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester t) async {
    await t.pumpWidget(ContadoraApp(db: db, settings: await Settings.load(db)));
    await t.pumpAndSettle();
  }

  void expectTotal(WidgetTester t, String amount, String code) {
    expect(t.widget<Text>(find.byKey(const ValueKey('total'))).data, amount);
    expect(find.text('TOTAL · $code'), findsOneWidget);
  }

  Finder qty(int v) => find.byKey(ValueKey('qty-CUP-$v'));

  testWidgets('cuenta, guarda y limpia el borrador', (t) async {
    await pumpApp(t);
    await t.enterText(qty(1000), '250');
    await t.enterText(qty(500), '40');
    await t.pumpAndSettle();
    expectTotal(t, '270 000', 'CUP');
    expect(find.text('290 billetes'), findsOneWidget);
    await t.tap(find.text('Guardar cuenta'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Guardar').last);
    await t.pumpAndSettle();
    expect((await db.counts()).single.total, 270000);
    expectTotal(t, '0', 'CUP');
    expect(t.widget<TextField>(qty(1000)).controller!.text, '');
  });

  testWidgets('entrada: solo dígitos y máximo 7', (t) async {
    await pumpApp(t);
    await t.enterText(qty(1), '-1.5abc');
    await t.pumpAndSettle();
    expect(await db.draft(Currency.cup), {1: 15});
    await t.enterText(qty(1), '123456789');
    await t.pumpAndSettle();
    expect(await db.draft(Currency.cup), {1: 1234567});
  });

  testWidgets('cada moneda conserva su borrador, también al reabrir', (
    t,
  ) async {
    await db.setDraftQuantity(Currency.cup, 100, 5);
    await pumpApp(t);
    expectTotal(t, '500', 'CUP');
    await t.tap(find.text('USD'));
    await t.pumpAndSettle();
    expectTotal(t, '0', 'USD');
    await t.tap(find.text('CUP'));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(qty(100)).controller!.text, '5');
  });

  testWidgets('pantalla pequeña con teclado y total enorme', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    t.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(t.view.reset);
    await db.setDraftQuantity(Currency.cup, 20000, 9999999);
    await pumpApp(t);
    expect(
      t.getBottomLeft(find.byKey(const ValueKey('total'))).dy,
      lessThanOrEqualTo(308),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('el total queda arriba de las filas', (t) async {
    await pumpApp(t);
    expect(
      t.getBottomLeft(find.byKey(const ValueKey('total'))).dy,
      lessThan(t.getTopLeft(qty(20000)).dy),
    );
  });

  testWidgets('horizontal sin teclado: caben filas y se puede cambiar moneda', (
    t,
  ) async {
    t.view.physicalSize = const Size(568, 320);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await pumpApp(t);
    final rows = find.ancestor(
      of: qty(20000),
      matching: find.byType(SingleChildScrollView),
    );
    expect(t.getSize(rows.first).height, greaterThanOrEqualTo(60));
    expect(find.text('USD'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('horizontal con teclado: sin desbordes y total visible', (
    t,
  ) async {
    t.view.physicalSize = const Size(640, 360);
    t.view.devicePixelRatio = 1;
    t.view.viewInsets = const FakeViewPadding(bottom: 200);
    addTearDown(t.view.reset);
    await db.setDraftQuantity(Currency.cup, 20000, 9999999);
    await pumpApp(t);
    expect(
      t.getBottomLeft(find.byKey(const ValueKey('total'))).dy,
      lessThanOrEqualTo(160),
    );
    expect(t.takeException(), isNull);
  });

  void smallPhone(WidgetTester t, double scale) {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    t.view.viewInsets = const FakeViewPadding(bottom: 260);
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
  }

  testWidgets('doble toque en Guardar deja el diálogo abierto', (t) async {
    await db.setDraftQuantity(Currency.cup, 100, 2);
    await pumpApp(t);
    final button = t.getCenter(find.text('Guardar cuenta'));
    await t.tapAt(button);
    await t.pump(const Duration(milliseconds: 80));
    await t.tapAt(button);
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('con teclado y letra x$scale cabe una fila entera', (t) async {
      smallPhone(t, scale);
      await pumpApp(t);
      final rows = find.ancestor(
        of: qty(20000),
        matching: find.byType(SingleChildScrollView),
      );
      final row = find.ancestor(of: qty(20000), matching: find.byType(Row));
      expect(
        t.getSize(rows.first).height,
        greaterThanOrEqualTo(t.getSize(row.first).height + 8),
      );
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('diálogo de guardar sin desbordes con letra grande', (t) async {
    await db.setDraftQuantity(Currency.cup, 100, 2);
    await pumpApp(t);
    smallPhone(t, 1);
    t.view.viewInsets = FakeViewPadding.zero;
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar cuenta'));
    await t.pumpAndSettle();
    t.view.viewInsets = const FakeViewPadding(bottom: 260);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('arrastrar la lista cierra el teclado', (t) async {
    await pumpApp(t);
    await t.tap(qty(20000));
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isTrue);
    await t.drag(find.text('20 000'), const Offset(0, -150));
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isFalse);
  });

  test('si solo falla releer tras guardar, no se ofrece duplicar', () async {
    final flaky = _ReadsFailAfterSave(db);
    final c = CountController(flaky);
    await c.load();
    await c.setQuantity(100, 2);
    await c.save('');
    expect(c.total, 0);
    expect(c.canSave, isFalse);
    expect(await db.counts(), hasLength(1));
  });

  test('doble guardado crea una sola cuenta', () async {
    final c = CountController(db);
    await c.load();
    await c.setQuantity(100, 2);
    await Future.wait([c.save(''), c.save('')]);
    expect(await db.counts(), hasLength(1));
  });

  test('si guardar falla, la cuenta se conserva', () async {
    final c = CountController(db);
    await c.load();
    await c.setQuantity(100, 2);
    await db.close();
    await expectLater(c.save(''), throwsA(anything));
    expect(c.total, 200);
    expect(c.canSave, isTrue);
  });
}

class _ReadsFailAfterSave implements AppDatabase {
  _ReadsFailAfterSave(this.real);

  final AppDatabase real;
  bool saved = false;

  @override
  Future<List<Denomination>> denominations(Currency c) =>
      saved ? Future.error(StateError('read')) : real.denominations(c);

  @override
  Future<Map<int, int>> draft(Currency c) => real.draft(c);

  @override
  Future<int?> draftExpected(Currency c) => real.draftExpected(c);

  @override
  Future<void> setDraftQuantity(Currency c, int value, int quantity) =>
      real.setDraftQuantity(c, value, quantity);

  @override
  Future<int> saveCount(
    Currency c,
    Map<int, int> quantities, {
    String note = '',
    int? expected,
    required DateTime now,
  }) async {
    final id = await real.saveCount(c, quantities, note: note, now: now);
    saved = true;
    return id;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
