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
    final deleted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CountDetailScreen(db: widget.db, count: count),
      ),
    );
    if (deleted == true && mounted) {
      setState(() {
        _counts = _query();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Historial')),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: SegmentedButton<Currency?>(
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
                return ListView.builder(
                  itemCount: counts.length,
                  itemBuilder: (context, i) {
                    final c = counts[i];
                    return ListTile(
                      title: Text('${formatInt(c.total)} ${c.currency.code}'),
                      subtitle: Text(
                        [
                          formatDate(c.createdAt),
                          if (c.note.isNotEmpty) c.note,
                        ].join(' · '),
                      ),
                      onTap: () => _open(c),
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
