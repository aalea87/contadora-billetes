import 'package:contadora_billetes/data/database.dart';
import 'package:contadora_billetes/data/models.dart';
import 'package:contadora_billetes/data/settings.dart';
import 'package:contadora_billetes/main.dart';
import 'package:contadora_billetes/screens/denominations_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

  Finder qty(int v) => find.byKey(ValueKey('qty-CUP-$v'));
  String fieldText(WidgetTester t, int v) =>
      t.widget<TextField>(qty(v)).controller!.text;
  String verdict(WidgetTester t) =>
      t.widget<Text>(find.byKey(const ValueKey('difference'))).data!;

  Future<void> tap(WidgetTester t, Finder target) async {
    await t.tap(target);
    await t.pumpAndSettle();
  }

  // The denominations list is lazy: bring the row in before touching it.
  Future<void> tapEdit(WidgetTester t, int value) async {
    final edit = find.byKey(ValueKey('bundle-edit-$value'));
    final list = find
        .descendant(
          of: find.byType(DenominationsScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await t.drag(list, const Offset(0, 3000)); // back to the top first
    await t.scrollUntilVisible(edit, 100, scrollable: list);
    expect(edit, findsOneWidget);
    await t.ensureVisible(edit);
    await t.pumpAndSettle();
    await tap(t, edit);
  }

  Future<void> expectAmount(WidgetTester t, String amount) async {
    await tap(t, find.byKey(const ValueKey('reconcile')));
    await t.enterText(find.byKey(const ValueKey('expected')), amount);
    await tap(t, find.text('Aceptar'));
  }

  test('tamaño del fajo según la denominación', () {
    expect(
      [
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
        7,
      ].map(bundleOf),
      [100, 100, 100, 100, 100, 100, 100, 100, 50, 50, 20, 20, 10, 10, 100],
    );
  });

  testWidgets('cuadre: falta, cuadra, sobra y queda en el historial', (
    t,
  ) async {
    await db.setDraftQuantity(Currency.cup, 100, 2);
    await pumpApp(t);
    await expectAmount(t, '500');
    expect(verdict(t), 'Falta 300');
    await t.enterText(qty(100), '5');
    await t.pumpAndSettle();
    expect(verdict(t), 'Cuadra ✓');
    await t.enterText(qty(100), '6');
    await t.pumpAndSettle();
    expect(verdict(t), 'Sobra 100');
    expect(await db.draftExpected(Currency.cup), 500);
    await tap(t, find.text('USD'));
    expect(find.byKey(const ValueKey('difference')), findsNothing);
    await tap(t, find.text('CUP'));
    expect(verdict(t), 'Sobra 100');
    await tap(t, find.text('Guardar cuenta'));
    await tap(t, find.widgetWithText(FilledButton, 'Guardar').last);
    expect((await db.counts()).single.expected, 500);
    expect(await db.draftExpected(Currency.cup), isNull);
    await tap(t, find.byTooltip('Historial'));
    expect(find.textContaining('Sobra 100'), findsOneWidget);
  });

  testWidgets('cuadre desactivado: no se muestra ni se guarda', (t) async {
    await db.setDraftQuantity(Currency.cup, 100, 2);
    await db.setDraftExpected(Currency.cup, 900);
    await settings.setReconcile(false);
    await settings.setAskNote(false);
    await pumpApp(t);
    expect(find.byKey(const ValueKey('reconcile')), findsNothing);
    await tap(t, find.text('Guardar cuenta'));
    expect((await db.counts()).single.expected, isNull);
  });

  testWidgets('deshacer recupera cantidades y monto esperado', (t) async {
    await settings.setConfirmClear(false);
    await db.setDraftQuantity(Currency.cup, 100, 2);
    await db.setDraftExpected(Currency.cup, 900);
    await pumpApp(t);
    await tap(t, find.text('Limpiar'));
    expect(await db.draft(Currency.cup), isEmpty);
    expect(
      t.getBottomLeft(find.text('Cuenta CUP limpiada')).dy,
      lessThan(t.getTopLeft(find.text('Limpiar')).dy),
      reason: 'el aviso no tapa los botones',
    );
    await tap(t, find.text('Deshacer'));
    expect(await db.draft(Currency.cup), {100: 2});
    expect(fieldText(t, 100), '2');
    expect(verdict(t), 'Falta 700');
  });

  testWidgets('deshacer se retira al empezar otra cuenta y caduca', (t) async {
    await settings.setConfirmClear(false);
    await db.setDraftQuantity(Currency.cup, 100, 2);
    await pumpApp(t);
    await tap(t, find.text('Limpiar'));
    await t.enterText(qty(500), '1');
    await t.pumpAndSettle();
    expect(find.text('Deshacer'), findsNothing);
    await tap(t, find.text('Limpiar'));
    expect(find.text('Deshacer'), findsOneWidget);
    await t.pump(const Duration(seconds: 7));
    await t.pumpAndSettle();
    expect(find.text('Deshacer'), findsNothing);
  });

  test('deshacer nunca pisa una cuenta nueva', () async {
    await db.setDraftQuantity(Currency.cup, 500, 1);
    await db.restoreDraft(Currency.cup, {100: 2}, 900);
    expect(await db.draft(Currency.cup), {500: 1});
    expect(await db.draftExpected(Currency.cup), isNull);
  });

  testWidgets('el botón de fajo suma sin romper "siguiente"', (t) async {
    await pumpApp(t);
    expect(find.byKey(const ValueKey('bundle-500')), findsNothing);
    await settings.setBundleButton(true);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('bundle-500')));
    await t.pumpAndSettle();
    await tap(t, find.byKey(const ValueKey('bundle-500')));
    await tap(t, find.byKey(const ValueKey('bundle-500')));
    expect(fieldText(t, 500), '100');
    expect(await db.draft(Currency.cup), {500: 100});
    await t.showKeyboard(qty(1000));
    await t.testTextInput.receiveAction(TextInputAction.next);
    await t.pumpAndSettle();
    final focused = t.widget<EditableText>(
      find.descendant(of: qty(500), matching: find.byType(EditableText)),
    );
    expect(focused.focusNode.hasFocus, isTrue);
    await settings.setBundleButton(false);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('bundle-500')), findsNothing);
    expect(settings.bundleButton, isFalse);
  });

  for (final compact in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('pantalla pequeña x$scale compacto=$compact', (t) async {
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearAllTestValues);
        await settings.setCompactSummary(compact);
        await settings.setConfirmClear(false);
        await settings.setBundleButton(true);
        await db.setDraftQuantity(Currency.cup, 20000, 9999999);
        await db.setDraftExpected(Currency.cup, maxExpected);
        await pumpApp(t);
        expect(t.takeException(), isNull);
        t.view.viewInsets = const FakeViewPadding(bottom: 260);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        t.view.viewInsets = FakeViewPadding.zero;
        await t.pumpAndSettle();
        await tap(t, find.text('Limpiar'));
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'diseño compacto: subtotal bajo el valor; expandido: a la derecha',
    (t) async {
      await db.setDraftQuantity(Currency.cup, 5000, 20);
      await pumpApp(t);
      final subtotal = find.byKey(const ValueKey('subtotal-5000'));
      final field = qty(5000);
      expect(t.getTopLeft(subtotal).dx, greaterThan(t.getTopRight(field).dx));
      final expandedHeight = t
          .getSize(find.byKey(const ValueKey('qty-CUP-5000')))
          .height;
      await settings.setCompactSummary(true);
      await t.pumpAndSettle();
      expect(t.getTopLeft(subtotal).dx, lessThan(t.getTopLeft(field).dx));
      expect(
        t.getTopLeft(subtotal).dy,
        greaterThan(t.getTopLeft(find.text('5 000')).dy),
      );
      expect(t.getSize(field).height, expandedHeight);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('tamaño del fajo por denominación desde Denominaciones', (
    t,
  ) async {
    await settings.setBundleButton(true);
    await pumpApp(t);
    await t.ensureVisible(find.text('Denominaciones'));
    await tap(t, find.text('Denominaciones'));
    await tapEdit(t, 500);
    await t.enterText(find.byKey(const ValueKey('bundle-size')), '25');
    await tap(t, find.text('Aceptar'));
    expect(find.text('Fajo: +25'), findsOneWidget);
    await tapEdit(t, 1000);
    await tap(t, find.text('Sin fajo'));
    expect(find.text('Fajo: ninguno'), findsOneWidget);
    await tapEdit(t, 5000);
    await t.enterText(find.byKey(const ValueKey('bundle-size')), '0');
    await tap(t, find.text('Aceptar'));
    expect(find.text('Escribe un número entre 1 y 9 999 999'), findsOneWidget);
    await tap(t, find.text('Cancelar'));
    await tap(t, find.byType(BackButton));
    for (final (value, shown) in [(500, true), (1000, false), (200, true)]) {
      final button = find.byKey(ValueKey('bundle-$value'));
      await t.ensureVisible(shown ? button : qty(value));
      expect(button, shown ? findsOneWidget : findsNothing, reason: '$value');
    }
    await t.ensureVisible(find.byKey(const ValueKey('bundle-500')));
    await t.pumpAndSettle();
    await tap(t, find.byKey(const ValueKey('bundle-500')));
    expect(fieldText(t, 500), '25');
    await t.ensureVisible(find.text('Denominaciones'));
    await tap(t, find.text('Denominaciones'));
    await tapEdit(t, 500);
    await tap(t, find.text('Restablecer'));
    expect(find.text('Fajo: +50'), findsWidgets);
  });

  test(
    'cargar una cuenta guardada: reemplaza el borrador y reactiva billetes',
    () async {
      final hidden = (await db.denominations(Currency.cup))
          .firstWhere((d) => d.value == 500);
      final id = await db.saveCount(
        Currency.cup,
        {500: 3, 100: 2},
        note: 'caja',
        expected: 2000,
        now: DateTime(2026, 12, 1),
      );
      await db.setDenominationActive(hidden.id, false);
      await db.setDraftQuantity(Currency.cup, 20, 9);
      await db.setDraftQuantity(Currency.usd, 5, 1);
      expect(await db.draftFromCount(id), Currency.cup);
      expect(await db.draft(Currency.cup), {500: 3, 100: 2});
      expect(await db.draftExpected(Currency.cup), 2000);
      expect(await db.draft(Currency.usd), {
        5: 1,
      }, reason: 'otra moneda intacta');
      final back = (await db.denominations(Currency.cup))
          .firstWhere((d) => d.value == 500);
      expect(back.active, isTrue);
      expect(
        await db.counts(),
        hasLength(1),
        reason: 'la original se conserva',
      );
      await expectLater(db.draftFromCount(999), throwsStateError);
    },
  );

  testWidgets('historial: continuar una cuenta la carga en Contar', (t) async {
    await db.saveCount(
      Currency.usd,
      {20: 3},
      note: 'dólares',
      now: DateTime(2026, 12, 1),
    );
    await pumpApp(t);
    await tap(t, find.byTooltip('Historial'));
    await tap(t, find.text('60 USD'));
    await tap(t, find.text('Continuar esta cuenta'));
    expect(find.text('TOTAL · USD'), findsOneWidget);
    expect(
      t
          .widget<TextField>(find.byKey(const ValueKey('qty-USD-20')))
          .controller!
          .text,
      '3',
    );
    expect(
      find.text('Cuenta cargada. Al guardar se creará una nueva.'),
      findsOneWidget,
    );
    expect(await db.counts(), hasLength(1));
    expect(settings.initialCurrency, Currency.usd);
  });

  testWidgets('continuar pide confirmar si ya hay una cuenta en curso', (
    t,
  ) async {
    await db.saveCount(Currency.cup, {100: 3}, now: DateTime(2026, 12, 1));
    await db.setDraftQuantity(Currency.cup, 500, 7);
    await pumpApp(t);
    await tap(t, find.byTooltip('Historial'));
    await tap(t, find.text('300 CUP'));
    await tap(t, find.text('Continuar esta cuenta'));
    expect(find.textContaining('Ya tienes una cuenta de CUP'), findsOneWidget);
    await tap(t, find.text('Cancelar'));
    expect(await db.draft(Currency.cup), {500: 7});
    await tap(t, find.text('Continuar esta cuenta'));
    await tap(t, find.widgetWithText(FilledButton, 'Reemplazar'));
    expect(await db.draft(Currency.cup), {100: 3});
    expect(fieldText(t, 100), '3');
  });
}
