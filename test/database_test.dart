import 'package:contadora_billetes/data/database.dart';
import 'package:contadora_billetes/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  setUp(() async => db = await openTestDb());
  tearDown(() => db.close());

  test('semilla', () async {
    final cup = await db.denominations(Currency.cup);
    expect(cup.map((d) => d.value), [
      20000, 10000, 5000, 2000, 1000, 500, 200, 100, 50, 20, 10, 5, 3, 1, //
    ]);
    expect(cup.every((d) => d.active && !d.custom), isTrue);
    expect((await db.denominations(Currency.usd)).map((d) => d.value), [
      100, 50, 20, 10, 5, 2, 1, //
    ]);
  });

  test('denominación nueva: marcada, validada y sin duplicados', () async {
    await db.addDenomination(Currency.cup, 50000);
    expect((await db.denominations(Currency.cup)).first.custom, isTrue);
    await expectLater(
      db.addDenomination(Currency.cup, 50000),
      throwsStateError,
    );
    await expectLater(db.addDenomination(Currency.cup, 0), throwsArgumentError);
    await expectLater(
      db.addDenomination(Currency.cup, 1000001),
      throwsArgumentError,
    );
  });

  test('borrador por moneda; ocultar lo limpia', () async {
    await db.setDraftQuantity(Currency.cup, 100, 5);
    await db.setDraftQuantity(Currency.usd, 100, 7);
    await db.setDraftQuantity(Currency.cup, 100, 6);
    expect(await db.draft(Currency.cup), {100: 6});
    final d = (await db.denominations(Currency.cup))
        .firstWhere((d) => d.value == 100);
    await db.setDenominationActive(d.id, false);
    expect(await db.draft(Currency.cup), isEmpty);
    expect(await db.draft(Currency.usd), {100: 7});
  });

  test('guardar, historial estable y borrado en cascada', () async {
    await db.addDenomination(Currency.cup, 50000);
    await db.setDraftQuantity(Currency.cup, 50000, 2);
    final id = await db.saveCount(
      Currency.cup,
      {50000: 2, 100: 3, 50: 0},
      note: 'caja',
      now: DateTime(2026, 12, 3, 10),
    );
    expect(await db.draft(Currency.cup), isEmpty);
    final d = (await db.denominations(Currency.cup)).first;
    await db.setDenominationActive(d.id, false);
    final saved = (await db.counts()).single;
    expect(
      (saved.total, saved.note, saved.currency),
      (100300, 'caja', Currency.cup),
    );
    final lines = await db.countLines(id);
    expect(lines.map((l) => (l.value, l.quantity, l.custom)), [
      (50000, 2, true),
      (100, 3, false),
    ]);
    expect(await db.counts(currency: Currency.usd), isEmpty);
    await db.deleteCount(id);
    expect(await db.countLines(id), isEmpty);
  });

  test('no guarda una cuenta vacía', () async {
    await expectLater(
      db.saveCount(Currency.cup, {100: 0}, now: DateTime(2026)),
      throwsStateError,
    );
  });
}
