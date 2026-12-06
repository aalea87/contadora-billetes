import 'package:contadora_billetes/data/models.dart';
import 'package:contadora_billetes/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('totales', () {
    const lines = [
      CountLine(value: 1000, quantity: 250),
      CountLine(value: 500, quantity: 40),
    ];
    expect(totalOf(lines), 270000);
    expect(billsOf(lines), 290);
    expect(totalOf(const []), 0);
    expect(
      const CountLine(value: maxDenomination, quantity: maxQuantity).subtotal,
      9999999000000,
    );
  });

  test('formato', () {
    expect(formatInt(0), '0');
    expect(formatInt(999), '999');
    expect(formatInt(270000), '270 000');
    expect(formatInt(9999999000000), '9 999 999 000 000');
    expect(formatDate(DateTime(2026, 1, 5, 9, 7)), '05/01/2026 09:07');
  });

  test('día y hora del historial', () {
    final now = DateTime(2026, 3, 1, 8);
    expect(formatDay(DateTime(2026, 3, 1, 23, 59), now), 'HOY');
    expect(formatDay(DateTime(2026, 2, 28, 0, 1), now), 'AYER');
    expect(formatDay(DateTime(2026, 2, 27), now), '27/02/2026');
    expect(formatTime(DateTime(2026, 1, 5, 9, 7)), '09:07');
  });
}
