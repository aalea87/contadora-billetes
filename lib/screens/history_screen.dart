import 'package:flutter/material.dart';

import '../data/database.dart';
import '../data/models.dart';
import '../format.dart';
import 'count_detail_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Currency? _filter;
  late Future<List<SavedCount>> _counts = _query();

  // shortcut: loads every count at once; page it if histories reach thousands.
  Future<List<SavedCount>> _query() => widget.db.counts(currency: _filter);

  Future<void> _open(SavedCount count) async {
    final result = await Navigator.push<Object>(
      context,
      MaterialPageRoute(
        builder: (_) => CountDetailScreen(db: widget.db, count: count),
      ),
    );
    if (!mounted) return;
    // Loaded to continue: hand its currency on to the counting screen.
    if (result is Currency) {
      Navigator.pop(context, result);
    } else if (result == true) {
      setState(() {
        _counts = _query();
      });
    }
  }

  Widget _card(SavedCount c) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      title: Text.rich(
        TextSpan(
          text: formatInt(c.total),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          children: [
            TextSpan(
              text: ' ${c.currency.code}',
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
      subtitle: Text(
        [
          formatTime(c.createdAt),
          c.note.isEmpty ? 'Sin nota' : c.note,
          if (c.expected case final expected?)
            formatDifference(c.total, expected),
        ].join(' · '),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _open(c),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Historial')),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: SegmentedButton<Currency?>(
              showSelectedIcon: false,
              expandedInsets: const EdgeInsets.symmetric(horizontal: 14),
              segments: [
                const ButtonSegment(value: null, label: Text('Todas')),
                for (final c in Currency.values)
                  ButtonSegment(value: c, label: Text(c.code)),
              ],
              selected: {_filter},
              onSelectionChanged: (s) => setState(() {
                _filter = s.single;
                _counts = _query();
              }),
            ),
          ),
          Expanded(
            child: FutureBuilder(
              future: _counts,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('No se pudo leer el historial.'),
                  );
                }
                final counts = snapshot.data;
                if (counts == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (counts.isEmpty) {
                  return const Center(
                    child: Text('Todavía no hay cuentas guardadas'),
                  );
                }
                final now = DateTime.now();
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                  itemCount: counts.length,
                  itemBuilder: (context, i) {
                    final c = counts[i];
                    final day = formatDay(c.createdAt, now);
                    final first =
                        i == 0 ||
                        formatDay(counts[i - 1].createdAt, now) != day;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (first)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
                            child: Text(
                              day,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(letterSpacing: 1.2),
                            ),
                          ),
                        _card(c),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
