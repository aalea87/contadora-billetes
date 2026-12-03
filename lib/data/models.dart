enum Currency {
  cup,
  usd;

  String get code => name.toUpperCase();
}

const int maxQuantity = 9999999;
const int maxDenomination = 1000000;

class Denomination {
  const Denomination({
    required this.id,
    required this.currency,
    required this.value,
    required this.active,
    required this.custom,
  });

  final int id;
  final Currency currency;
  final int value;
  final bool active;

  /// Added by the user, shown as "No verificada".
  final bool custom;
}

class CountLine {
  const CountLine({
    required this.value,
    required this.quantity,
    this.custom = false,
  });

  final int value;
  final int quantity;
  final bool custom;

  int get subtotal => value * quantity;
}

class SavedCount {
  const SavedCount({
    required this.id,
    required this.createdAt,
    required this.currency,
    required this.note,
    required this.total,
  });

  final int id;
  final DateTime createdAt;
  final Currency currency;
  final String note;
  final int total;
}

int totalOf(Iterable<CountLine> lines) =>
    lines.fold(0, (sum, line) => sum + line.subtotal);

int billsOf(Iterable<CountLine> lines) =>
    lines.fold(0, (sum, line) => sum + line.quantity);
