import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database.dart';
import '../data/models.dart';
import '../data/settings.dart';
import '../format.dart';
import '../theme.dart';
import 'confirm.dart';
import 'count_controller.dart';
import 'denominations_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';
import 'slide_on_move.dart';
import 'widgets.dart';

class CountScreen extends StatefulWidget {
  const CountScreen({super.key, required this.db, required this.settings});

  final AppDatabase db;
  final Settings settings;

  @override
  State<CountScreen> createState() => _CountScreenState();
}

class _CountScreenState extends State<CountScreen> {
  late final _controller = CountController(
    widget.db,
    currency: widget.settings.initialCurrency,
  );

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
    if (widget.settings.confirmClear &&
        !await confirm(context, '¿Limpiar la cuenta de $code?', 'Limpiar')) {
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

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            SettingsScreen(db: widget.db, settings: widget.settings),
      ),
    );
    // Denominations may have changed from there.
    await _run(_controller.load(), 'No se pudo leer la cuenta.');
  }

  /// Rows in the order the user chose.
  List<Denomination> get _ordered {
    final all = widget.settings.ascending
        ? _controller.denominations.reversed.toList()
        : _controller.denominations;
    if (!widget.settings.groupUsed) return all;
    return [
      ...all.where((d) => _controller.isUsed(d.value)),
      ...all.where((d) => !_controller.isUsed(d.value)),
    ];
  }

  Future<void> _save() async {
    final note = widget.settings.askNote ? await _askNote() : '';
    if (note == null) return;
    if (await _run(
      _controller.save(note),
      'No se pudo guardar. La cuenta se conserva.',
    )) {
      _show('Cuenta guardada');
    }
  }

  /// Null when the user cancels.
  Future<String?> _askNote() async {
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
    return accepted == true ? note : null;
  }

  @override
  Widget build(BuildContext context) {
    // Read above the Scaffold, which consumes the inset for its body.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [BrandMark(), SizedBox(width: 10), Text('fajo')],
        ),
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
          IconButton(
            tooltip: 'Configuración',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_controller, widget.settings]),
          builder: (context, _) => LayoutBuilder(
            builder: (context, box) {
              final scaler = MediaQuery.textScalerOf(context);
              final slim = typing || box.maxHeight < scaler.scale(420);
              // Too short for rows plus buttons: keep only rows and total.
              final compact = box.maxHeight < scaler.scale(180);
              return Column(
                children: [
                  TotalCard(
                    currency: _controller.currency,
                    total: _controller.total,
                    bills: _controller.bills,
                    slim: slim,
                    compact: widget.settings.compactSummary,
                    header: typing || compact ? null : _currencies(),
                  ),
                  Expanded(child: _rows()),
                  if (!compact) _buttons(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _currencies() => SegmentedButton<Currency>(
    showSelectedIcon: false,
    style: SegmentedButton.styleFrom(
      foregroundColor: ivory,
      selectedForegroundColor: green,
      selectedBackgroundColor: ivory,
      side: const BorderSide(color: Color(0x55F6F2E9)),
      padding: widget.settings.compactSummary
          ? const EdgeInsets.symmetric(horizontal: 4)
          : null,
    ),
    segments: [
      for (final c in Currency.values)
        ButtonSegment(value: c, label: Text(c.code)),
    ],
    selected: {_controller.currency},
    onSelectionChanged: (s) {
      _run(_controller.select(s.single), 'No se pudo cambiar de moneda.');
      _run(
        widget.settings.setLastCurrency(s.single),
        'No se pudo recordar la moneda.',
      );
    },
  );

  // Not a lazy list: "next" on the keyboard must reach off-screen rows.
  // Its own traversal group: off-screen rows sit "below" the buttons, which
  // would otherwise take the focus first.
  Widget _rows() => FocusTraversalGroup(
    child: SingleChildScrollView(
      key: ValueKey((_controller.currency, _controller.generation)),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      // The iOS number pad has no close key; dragging the list closes it.
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(),
      // Built bottom-up so that upper rows paint last: a row sliding up passes
      // over the others instead of under them.
      child: Column(
        verticalDirection: VerticalDirection.up,
        children: [
          TextButton.icon(
            onPressed: _openDenominations,
            icon: const Icon(Icons.add),
            label: const Text('Denominaciones'),
          ),
          for (final d in _ordered.reversed)
            _BillRow(
              key: ValueKey(d.id),
              denomination: d,
              quantity: _controller.quantityOf(d.value),
              onChanged: (q) => _run(
                _controller.setQuantity(d.value, q),
                'No se pudo guardar el borrador.',
              ),
              onDone: _controller.settle,
            ),
        ],
      ),
    ),
  );

  Widget _buttons() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
    child: Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: _clear,
            child: const Text('Limpiar'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: FilledButton(
            onPressed: _controller.canSave ? _save : null,
            child: const Text('Guardar cuenta', textAlign: TextAlign.center),
          ),
        ),
      ],
    ),
  );
}

class _BillRow extends StatefulWidget {
  const _BillRow({
    super.key,
    required this.denomination,
    required this.quantity,
    required this.onChanged,
    required this.onDone,
  });

  final Denomination denomination;
  final int quantity;
  final ValueChanged<int> onChanged;

  /// The quantity field lost focus.
  final VoidCallback onDone;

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
    final used = widget.quantity > 0;
    final theme = Theme.of(context);
    return SlideOnMove(
      child: Card(
        margin: const EdgeInsets.only(bottom: 4),
        color: used
            ? theme.cardTheme.color
            : theme.cardTheme.color?.withValues(alpha: 0.6),
        child: Container(
          // The gold edge marks the denominations that add to the total.
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: used ? gold : Colors.transparent,
                width: 4,
              ),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // One line: a wrapped amount is harder to read and too tall.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        formatInt(d.value),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (d.custom)
                      Text(
                        'No verificada',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onFocusChange: (focused) {
                    if (!focused) widget.onDone();
                  },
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
                      decoration: InputDecoration(
                        hintText: '0',
                        isDense: true,
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: theme.colorScheme.primary,
                            width: 2,
                          ),
                        ),
                      ),
                      onChanged: (text) =>
                          widget.onChanged(int.tryParse(text) ?? 0),
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 4,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(used ? formatInt(d.value * widget.quantity) : ''),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
