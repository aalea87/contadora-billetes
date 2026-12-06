/// Non-negative integer with a space every three digits: 270000 -> "270 000".
String formatInt(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ' ');

String _two(int n) => n.toString().padLeft(2, '0');

String _date(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';

String formatTime(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

String formatDate(DateTime d) => '${_date(d)} ${formatTime(d)}';

/// History group header.
String formatDay(DateTime d, DateTime now) {
  final day = DateTime(d.year, d.month, d.day);
  if (day == DateTime(now.year, now.month, now.day)) return 'HOY';
  if (day == DateTime(now.year, now.month, now.day - 1)) return 'AYER';
  return _date(d);
}

/// Verdict of counted [total] against [expected].
String formatDifference(int total, int expected) {
  if (total == expected) return 'Cuadra ✓';
  return total > expected
      ? 'Sobra ${formatInt(total - expected)}'
      : 'Falta ${formatInt(expected - total)}';
}
