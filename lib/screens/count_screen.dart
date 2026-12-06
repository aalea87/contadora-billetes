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

  final _buttonsKey = GlobalKey();
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _undo;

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

  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _show(
    String message, {
    SnackBarAction? action,
  }) {
    if (!mounted) return null;
    // Floating above the buttons, so a notice never hides them.
    final buttons = _buttonsKey.currentContext?.size?.height ?? 0;
    final messenger = ScaffoldMessenger.of(context)..removeCurrentSnackBar();
    return messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        action: action,
        persist: false,
        duration: Duration(seconds: action == null ? 3 : 6),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(14, 0, 14, buttons),
      ),
    );
  }

  /// Withdraws the offer to undo, once there is new work it could clash with.
  void _dropUndo() {
    if (_undo == null) return;
    _undo = null;
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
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
    _dropUndo();
    Cleared? cleared;
    await _run(() async {
      cleared = await _controller.clear();
    }(), 'No se pudo limpiar.');
    final undo = cleared;
    if (undo == null) return;
    final offer = _show(
      'Cuenta ${undo.currency.code} limpiada',
      action: SnackBarAction(
        label: 'Deshacer',
        onPressed: () {
          _undo = null;
          _run(_controller.restore(undo), 'No se pudo recuperar la cuenta.');
        },
      ),
    );
    _undo = offer;
    offer?.closed.then((_) {
      if (_undo == offer) _undo = null;
    });
  }

  Future<void> _editExpected() async {
    var input = '${_controller.expected ?? ''}';
    final amount = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text('Debería haber (${_controller.currency.code})'),
        content: TextFormField(
          key: const ValueKey('expected'),
          initialValue: input,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter('$maxExpected'.length),
          ],
          decoration: const InputDecoration(labelText: 'Monto esperado'),
          onChanged: (text) => input = text,
          onFieldSubmitted: (_) =>
              Navigator.pop(context, int.tryParse(input) ?? 0),
        ),
        actions: [
          if (_controller.expected != null)
            TextButton(
              onPressed: () => Navigator.pop(context, 0),
              child: const Text('Quitar'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, int.tryParse(input) ?? 0),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
    if (amount == null) return; // cancelled; 0 removes the check
    _dropUndo();
    await _run(
      _controller.setExpected(amount == 0 ? null : amount),
      'No se pudo guardar el monto esperado.',
    );
  }

  Future<void> _openDenominations() async {
    _dropUndo();
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            DenominationsScreen(db: widget.db, currency: _controller.currency),
      ),
    );
    await _run(_controller.load(), 'No se pudo leer la cuenta.');
  }

  Future<void> _openHistory() async {
    _dropUndo();
    final loaded = await Navigator.push<Currency>(
      context,
      MaterialPageRoute<Currency>(builder: (_) => HistoryScreen(db: widget.db)),
    );
    if (loaded == null || !mounted) return;
    await _run(
      loaded == _controller.currency
          ? _controller.load()
          : _controller.select(loaded),
      'No se pudo leer la cuenta.',
    );
    _run(
      widget.settings.setLastCurrency(loaded),
      'No se pudo recordar la moneda.',
    );
    _show('Cuenta cargada. Al guardar se creará una nueva.');
  }

  Future<void> _openSettings() async {
    _dropUndo();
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
    _dropUndo();
    final note = widget.settings.askNote ? await _askNote() : '';
    if (note == null) return;
    if (await _run(
      _controller.save(note, reconcile: widget.settings.reconcile),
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
            onPressed: _openHistory,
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
              final header = typing || compact ? null : _currencies();
              return Column(
                children: [
                  TotalCard(
                    currency: _controller.currency,
                    total: _controller.total,
                    bills: _controller.bills,
                    slim: slim,
                    compact: widget.settings.compactSummary,
                    header: header,
                    reconcile: widget.settings.reconcile
                        ? Reconciliation(
                            total: _controller.total,
                            expected: _controller.expected,
                            onTap: _editExpected,
                            short:
                                header == null ||
                                (slim && !widget.settings.compactSummary),
                          )
                        : null,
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
      _dropUndo();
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
              compact: widget.settings.compactSummary,
              bundle: widget.settings.bundleButton ? d.bundleSize : null,
              onChanged: (q) {
                _dropUndo();
                _run(
                  _controller.setQuantity(d.value, q),
                  'No se pudo guardar el borrador.',
                );
              },
              onDone: _controller.settle,
            ),
        ],
      ),
    ),
  );

  Widget _buttons() => Padding(
    key: _buttonsKey,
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
    required this.compact,
    this.bundle,
  });

  final Denomination denomination;
  final int quantity;
  final ValueChanged<int> onChanged;

  /// The quantity field lost focus.
  final VoidCallback onDone;

  /// Subtotal under the amount, instead of in a column of its own.
  final bool compact;

  /// Bills added by the bundle button; null hides it.
  final int? bundle;

  @override
  State<_BillRow> createState() => _BillRowState();
}

class _BillRowState extends State<_BillRow> {
  late final _text = TextEditingController(
    text: widget.quantity == 0 ? '' : '${widget.quantity}',
  );

  @override
  void didUpdateWidget(_BillRow old) {
    super.didUpdateWidget(old);
    // Changed from outside the field, by the bundle button.
    if ((int.tryParse(_text.text) ?? 0) != widget.quantity) {
      final text = widget.quantity == 0 ? '' : '${widget.quantity}';
      _text.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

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
                flex: widget.compact ? 4 : 3,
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
                    // Under the value, not in a column of its own: the width
                    // goes to the field and the bundle button.
                    if (widget.compact && used)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatInt(d.value * widget.quantity),
                          key: ValueKey('subtotal-${d.value}'),
                          style: theme.textTheme.bodySmall,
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
                flex: widget.compact ? 5 : 3,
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
              if (widget.bundle case final bundle?) _bundleButton(bundle),
              if (!widget.compact)
                Expanded(
                  flex: widget.bundle == null ? 4 : 3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      used ? formatInt(d.value * widget.quantity) : '',
                      key: ValueKey('subtotal-${d.value}'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // Out of keyboard traversal: "next" must go from field to field. Tapping it
  // does not regroup rows, which would move the button from under the finger.
  Widget _bundleButton(int bundle) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      descendantsAreTraversable: false,
      child: SizedBox(
        width: 54,
        child: OutlinedButton(
          key: ValueKey('bundle-${widget.denomination.value}'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(54, 44),
            padding: const EdgeInsets.symmetric(horizontal: 4),
          ),
          onPressed: widget.quantity + bundle > maxQuantity
              ? null
              : () => widget.onChanged(widget.quantity + bundle),
          child: FittedBox(
            child: Text(
              '+$bundle',
              semanticsLabel:
                  'Sumar $bundle billetes de ${widget.denomination.value}',
            ),
          ),
        ),
      ),
    ),
  );
}
