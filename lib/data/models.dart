enum Currency {
  cup,
  usd;

  String get code => name.toUpperCase();
}

const int maxQuantity = 9999999;
const int maxDenomination = 1000000;
const int maxExpected = 999999999999;

/// Bills added at once by the bundle button, by denomination.
int bundleOf(int value) => switch (value) {
  <= 200 => 100,
  500 || 1000 => 50,
  2000 || 5000 => 20,
  _ => 10,
};

class Denomination {
  const Denomination({
    required this.id,
    required this.currency,
    required this.value,
    required this.active,
    required this.custom,
    this.bundle,
  });

  final int id;
  final Currency currency;
  final int value;
  final bool active;

  /// Bills added per tap of the bundle button, when the user changed it:
  /// 0 hides the button. Null keeps the default, [bundleOf].
  final int? bundle;

  /// Bills one tap adds; null when this denomination has no button.
  int? get bundleSize {
    final size = bundle ?? bundleOf(value);
    return size == 0 ? null : size;
  }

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
    this.expected,
  });

  final int id;
  final DateTime createdAt;
  final Currency currency;
  final String note;
  final int total;

  /// What the till should have held; null when it was not checked.
  final int? expected;
}

int totalOf(Iterable<CountLine> lines) =>
    lines.fold(0, (sum, line) => sum + line.subtotal);

int billsOf(Iterable<CountLine> lines) =>
    lines.fold(0, (sum, line) => sum + line.quantity);
