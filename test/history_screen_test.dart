import 'package:contadora_billetes/data/database.dart';
import 'package:contadora_billetes/data/models.dart';
import 'package:contadora_billetes/screens/history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  setUp(() async => db = await openTestDb());
  tearDown(() => db.close());

  Future<void> pump(WidgetTester t) async {
    await t.pumpWidget(MaterialApp(home: HistoryScreen(db: db)));
    await t.pumpAndSettle();
  }

  testWidgets('estado vacío', (t) async {
    await pump(t);
    expect(find.text('Todavía no hay cuentas guardadas'), findsOneWidget);
  });

  testWidgets('filtra, muestra detalle y elimina', (t) async {
    await db.saveCount(
      Currency.cup,
      {1000: 250},
      note: 'caja',
      now: DateTime(2026, 12, 1),
    );
    await db.saveCount(
      Currency.usd,
      {20: 2},
      note: 'dólares',
      now: DateTime(2026, 12, 2),
    );
    await pump(t);
    expect(
      t.getTopLeft(find.text('40 USD')).dy,
      lessThan(t.getTopLeft(find.text('250 000 CUP')).dy),
    );
    await t.tap(
      find.descendant(
        of: find.byType(SegmentedButton<Currency?>),
        matching: find.text('CUP'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('40 USD'), findsNothing);
    await t.tap(find.text('250 000 CUP'));
    await t.pumpAndSettle();
    expect(find.text('1 000 × 250'), findsOneWidget);
    expect(find.text('250 billetes'), findsOneWidget);
    await t.tap(find.text('Eliminar cuenta'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Eliminar').last);
    await t.pumpAndSettle();
    expect(find.text('Todavía no hay cuentas guardadas'), findsOneWidget);
    expect(await db.counts(), hasLength(1));
  });
}
