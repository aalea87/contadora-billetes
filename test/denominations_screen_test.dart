import 'package:contadora_billetes/data/database.dart';
import 'package:contadora_billetes/data/models.dart';
import 'package:contadora_billetes/screens/denominations_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  setUp(() async => db = await openTestDb());
  tearDown(() => db.close());

  Future<void> pump(WidgetTester t) async {
    await t.pumpWidget(
      MaterialApp(
        home: DenominationsScreen(db: db, currency: Currency.cup),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('añadir valida y marca como no verificada', (t) async {
    await pump(t);
    await t.tap(find.text('Añadir'));
    await t.pumpAndSettle();
    for (final (input, message) in [
      ('', 'Escribe un valor entre 1 y 1 000 000'),
      ('0', 'Escribe un valor entre 1 y 1 000 000'),
      ('1000001', 'Escribe un valor entre 1 y 1 000 000'),
      ('100', 'Esa denominación ya existe'),
    ]) {
      await t.enterText(find.byType(TextField), input);
      await t.tap(find.text('Aceptar'));
      await t.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
    }
    expect(await db.denominations(Currency.cup), hasLength(14));
    await t.enterText(find.byType(TextField), '50000');
    await t.tap(find.text('Aceptar'));
    await t.pumpAndSettle();
    expect(find.text('No verificada'), findsOneWidget);
  });

  testWidgets('ocultar con borrador: cancelar no cambia nada', (t) async {
    await db.setDraftQuantity(Currency.cup, 20000, 3);
    await pump(t);
    await t.tap(find.byKey(const ValueKey('den-20000')));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(await db.draft(Currency.cup), {20000: 3});
    expect((await db.denominations(Currency.cup)).first.active, isTrue);
  });

  testWidgets('diálogo de añadir usable en pantalla pequeña', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await pump(t);
    await t.tap(find.text('Añadir'));
    await t.pumpAndSettle();
    t.view.viewInsets = const FakeViewPadding(bottom: 260);
    await t.pumpAndSettle();
    await t.tap(find.text('Aceptar'));
    await t.pumpAndSettle();
    expect(t.getSize(find.byType(TextField)).height, greaterThanOrEqualTo(56));
    expect(t.takeException(), isNull);
  });
}
