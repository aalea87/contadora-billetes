import 'package:flutter/material.dart';

import '../data/database.dart';
import '../data/models.dart';
import '../format.dart';
import 'confirm.dart';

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
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(formatDate(count.createdAt)),
            if (count.note.isNotEmpty)
              Text(count.note, style: text.titleMedium),
            const Divider(),
            FutureBuilder(
              future: _lines,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('No se pudo leer el desglose.');
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in snapshot.data ?? const <CountLine>[])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${formatInt(line.value)} × '
                              '${formatInt(line.quantity)} = '
                              '${formatInt(line.subtotal)}',
                              style: text.bodyLarge,
                            ),
                            if (line.custom)
                              Text('No verificada', style: text.labelSmall),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
            const Divider(),
            Text(
              'TOTAL ${formatInt(count.total)} ${count.currency.code}',
              style: text.headlineSmall,
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Eliminar'),
            ),
          ],
        ),
      ),
    );
  }
}
