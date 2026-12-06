import 'package:flutter/material.dart';

import '../data/database.dart';
import '../data/models.dart';
import '../format.dart';
import 'confirm.dart';
import 'widgets.dart';

/// Pops `true` when the count was deleted.
class CountDetailScreen extends StatefulWidget {
  const CountDetailScreen({super.key, required this.db, required this.count});

  final AppDatabase db;
  final SavedCount count;

  @override
  State<CountDetailScreen> createState() => _CountDetailScreenState();
}

class _CountDetailScreenState extends State<CountDetailScreen> {
  late final _lines = widget.db.countLines(widget.count.id);

  Future<void> _delete() async {
    if (!await confirm(context, '¿Eliminar esta cuenta?', 'Eliminar')) return;
    try {
      await widget.db.deleteCount(widget.count.id);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      debugPrint('$error');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('No se pudo eliminar.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.count;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle')),
      body: SafeArea(
        child: FutureBuilder(
          future: _lines,
          builder: (context, snapshot) {
            final lines = snapshot.data;
            return ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                TotalCard(
                  currency: count.currency,
                  total: count.total,
                  bills: lines == null ? null : billsOf(lines),
                  footer: [
                    formatDate(count.createdAt),
                    if (count.note.isNotEmpty) count.note,
                  ].join(' · '),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (snapshot.hasError)
                        const Text('No se pudo leer el desglose.'),
                      if (lines != null)
                        Card(
                          child: Column(
                            children: [
                              for (final line in lines)
                                ListTile(
                                  title: Text(
                                    '${formatInt(line.value)} × '
                                    '${formatInt(line.quantity)}',
                                  ),
                                  subtitle: line.custom
                                      ? const Text('No verificada')
                                      : null,
                                  trailing: Text(
                                    formatInt(line.subtotal),
                                    style: text.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.error,
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        onPressed: _delete,
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Eliminar cuenta'),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
