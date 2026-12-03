import 'package:contadora_billetes/data/database.dart';
import 'package:contadora_billetes/data/models.dart';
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
    await t.pumpWidget(ContadoraApp(db: db));
    await t.pumpAndSettle();
  }

  Finder qty(int v) => find.byKey(ValueKey('qty-CUP-$v'));

  testWidgets('cuenta, guarda y limpia el borrador', (t) async {
    await pumpApp(t);
    await t.enterText(qty(1000), '250');
    await t.enterText(qty(500), '40');
    await t.pumpAndSettle();
    expect(find.text('TOTAL 270 000 CUP'), findsOneWidget);
    expect(find.text('290 billetes'), findsOneWidget);
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Guardar').last);
    await t.pumpAndSettle();
    expect((await db.counts()).single.total, 270000);
    expect(find.text('TOTAL 0 CUP'), findsOneWidget);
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
    expect(find.text('TOTAL 500 CUP'), findsOneWidget);
    await t.tap(find.text('USD'));
    await t.pumpAndSettle();
    expect(find.text('TOTAL 0 USD'), findsOneWidget);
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
