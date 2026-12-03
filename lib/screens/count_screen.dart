import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database.dart';
import '../data/models.dart';
import '../format.dart';
import 'confirm.dart';
import 'count_controller.dart';
import 'denominations_screen.dart';
import 'history_screen.dart';

class CountScreen extends StatefulWidget {
  const CountScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<CountScreen> createState() => _CountScreenState();
}

class _CountScreenState extends State<CountScreen> {
  late final _controller = CountController(widget.db);

  @override
  void initState() {
    super.initState();
    _run(_controller.load(), 'No se pudo leer la cuenta.');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _run(Future<void> action, String failure) async {
    try {
      await action;
      return true;
    } catch (error) {
      debugPrint('$error');
      _show(failure);
      return false;
    }
  }

  Future<void> _clear() async {
    final code = _controller.currency.code;
    if (!await confirm(context, '¿Limpiar la cuenta de $code?', 'Limpiar')) {
      return;
    }
    await _run(_controller.clear(), 'No se pudo limpiar.');
  }

  Future<void> _openDenominations() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            DenominationsScreen(db: widget.db, currency: _controller.currency),
      ),
    );
    await _run(_controller.load(), 'No se pudo leer la cuenta.');
  }

  Future<void> _save() async {
    var note = '';
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false, // a double tap must not close it at once
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Guardar cuenta'),
        content: TextField(
          maxLength: 100,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nota (opcional)'),
          onChanged: (text) => note = text,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    if (await _run(
      _controller.save(note),
      'No se pudo guardar. La cuenta se conserva.',
    )) {
      _show('Cuenta guardada');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Read above the Scaffold, which consumes the inset for its body.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contadora'),
        actions: [
          IconButton(
            tooltip: 'Historial',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => HistoryScreen(db: widget.db),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => LayoutBuilder(
            builder: (context, box) {
              // Too short for rows plus buttons: keep only rows and total.
              final compact =
                  box.maxHeight < MediaQuery.textScalerOf(context).scale(180);
              return Column(
                children: [
                  if (!compact && !typing)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: SegmentedButton<Currency>(
                        segments: [
                          for (final c in Currency.values)
                            ButtonSegment(value: c, label: Text(c.code)),
                        ],
                        selected: {_controller.currency},
                        onSelectionChanged: (s) => _run(
                          _controller.select(s.single),
                          'No se pudo cambiar de moneda.',
                        ),
                      ),
                    ),
                  Expanded(child: _rows()),
                  _totalBar(compact, typing),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // Not a lazy list: "next" on the keyboard must reach off-screen rows.
  Widget _rows() => SingleChildScrollView(
    key: ValueKey((_controller.currency, _controller.generation)),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    // The iOS number pad has no close key; dragging the list closes it.
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    physics: const AlwaysScrollableScrollPhysics(),
    child: Column(
      children: [
        for (final d in _controller.denominations)
          _BillRow(
            key: ValueKey(d.id),
            denomination: d,
            quantity: _controller.quantityOf(d.value),
            onChanged: (q) => _run(
              _controller.setQuantity(d.value, q),
              'No se pudo guardar el borrador.',
            ),
          ),
        TextButton.icon(
          onPressed: _openDenominations,
          icon: const Icon(Icons.add),
          label: const Text('Denominaciones'),
        ),
      ],
    ),
  );

  Widget _totalBar(bool compact, bool typing) => Material(
    elevation: 4,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact && !typing)
            Text('${formatInt(_controller.bills)} billetes'),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              'TOTAL ${formatInt(_controller.total)} '
              '${_controller.currency.code}',
              key: const ValueKey('total'),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          if (!compact)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: TextButton(
                    onPressed: _clear,
                    child: const Text('Limpiar'),
                  ),
                ),
                Flexible(
                  child: FilledButton(
                    onPressed: _controller.canSave ? _save : null,
                    child: const Text('Guardar'),
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

class _BillRow extends StatefulWidget {
  const _BillRow({
    super.key,
    required this.denomination,
    required this.quantity,
    required this.onChanged,
  });

  final Denomination denomination;
  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  State<_BillRow> createState() => _BillRowState();
}

class _BillRowState extends State<_BillRow> {
  late final _text = TextEditingController(
    text: widget.quantity == 0 ? '' : '${widget.quantity}',
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.denomination;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatInt(d.value),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (d.custom)
                  Text(
                    'No verificada',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: Theme.of(context).colorScheme.error),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Semantics(
              label: 'Cantidad de billetes de ${d.value}',
              child: TextField(
                key: ValueKey('qty-${d.currency.code}-${d.value}'),
                controller: _text,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                textAlign: TextAlign.end,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter('$maxQuantity'.length),
                ],
                decoration: const InputDecoration(
                  hintText: '0',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (text) => widget.onChanged(int.tryParse(text) ?? 0),
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(formatInt(d.value * widget.quantity)),
            ),
          ),
        ],
      ),
    );
  }
}
