import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database.dart';
import '../data/models.dart';
import '../format.dart';
import 'confirm.dart';

class DenominationsScreen extends StatefulWidget {
  const DenominationsScreen({
    super.key,
    required this.db,
    required this.currency,
  });

  final AppDatabase db;
  final Currency currency;

  @override
  State<DenominationsScreen> createState() => _DenominationsScreenState();
}

class _DenominationsScreenState extends State<DenominationsScreen> {
  List<Denomination> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.db.denominations(widget.currency);
      if (mounted) setState(() => _items = items);
    } catch (error) {
      _fail(error, 'No se pudieron leer las denominaciones.');
    }
  }

  void _fail(Object error, String message) {
    debugPrint('$error');
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggle(Denomination d, bool active) async {
    try {
      if (!active &&
          (await widget.db.draft(widget.currency)).containsKey(d.value)) {
        if (!mounted ||
            !await confirm(
              context,
              'Se quitará de la cuenta actual',
              'Ocultar',
            )) {
          return;
        }
      }
      await widget.db.setDenominationActive(d.id, active);
    } catch (error) {
      _fail(error, 'No se pudo cambiar la denominación.');
    }
    await _load();
  }

  Future<void> _editBundle(Denomination d) async {
    final choice = await showDialog<int>(
      context: context,
      builder: (_) => _BundleDialog(denomination: d),
    );
    if (choice == null) return; // cancelled
    try {
      await widget.db.setDenominationBundle(d.id, choice < 0 ? null : choice);
    } catch (error) {
      _fail(error, 'No se pudo guardar el fajo.');
    }
    await _load();
  }

  Future<void> _add() async {
    await showDialog<void>(
      context: context,
      builder: (_) => _AddDialog(db: widget.db, currency: widget.currency),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Denominaciones ${widget.currency.code}')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _add,
      icon: const Icon(Icons.add),
      label: const Text('Añadir'),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 88), // clear of the button
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
          child: Text(
            'Activa los billetes que usas. El fajo es cuántos billetes suma '
            'cada toque del botón de fajo.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        for (final d in _items)
          Card(
            child: SwitchListTile(
              key: ValueKey('den-${d.value}'),
              title: Text(
                formatInt(d.value),
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              // The bundle is a separate, labelled control: next to the
              // amount, a bare "+500" read as part of the denomination.
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (d.custom)
                    Text(
                      'No verificada',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    key: ValueKey('bundle-edit-${d.value}'),
                    onPressed: () => _editBundle(d),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(
                      d.bundleSize == null
                          ? 'Fajo: ninguno'
                          : 'Fajo: +${d.bundleSize}',
                      semanticsLabel: d.bundleSize == null
                          ? 'Sin botón de fajo para ${d.value}'
                          : 'Fajo de ${d.bundleSize} billetes para ${d.value}',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ),
                ],
              ),
              value: d.active,
              onChanged: (active) => _toggle(d, active),
            ),
          ),
      ],
    ),
  );
}

class _AddDialog extends StatefulWidget {
  const _AddDialog({required this.db, required this.currency});

  final AppDatabase db;
  final Currency currency;

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  String _input = '';
  String? _error;
  bool _saving = false;

  Future<void> _accept() async {
    if (_saving) return;
    final value = int.tryParse(_input);
    if (value == null || value < 1 || value > maxDenomination) {
      setState(
        () =>
            _error = 'Escribe un valor entre 1 y ${formatInt(maxDenomination)}',
      );
      return;
    }
    _saving = true;
    try {
      await widget.db.addDenomination(widget.currency, value);
      if (mounted) Navigator.pop(context);
    } on StateError {
      if (mounted) setState(() => _error = 'Esa denominación ya existe');
    } catch (error) {
      debugPrint('$error');
      if (mounted) setState(() => _error = 'No se pudo guardar');
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('Nueva denominación ${widget.currency.code}'),
    content: TextField(
      autofocus: true,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: 'Valor del billete',
        errorText: _error,
        errorMaxLines: 2,
      ),
      onChanged: (text) => _input = text,
      onSubmitted: (_) => _accept(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _accept, child: const Text('Aceptar')),
    ],
  );
}

/// Pops the new bundle size: 0 for no button, -1 for the default, null to
/// cancel.
class _BundleDialog extends StatefulWidget {
  const _BundleDialog({required this.denomination});

  final Denomination denomination;

  @override
  State<_BundleDialog> createState() => _BundleDialogState();
}

class _BundleDialogState extends State<_BundleDialog> {
  late String _input = '${widget.denomination.bundleSize ?? ''}';
  String? _error;

  void _accept() {
    final size = int.tryParse(_input);
    if (size == null || size < 1 || size > maxQuantity) {
      setState(
        () => _error = 'Escribe un número entre 1 y ${formatInt(maxQuantity)}',
      );
      return;
    }
    Navigator.pop(context, size);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('Fajo de ${formatInt(widget.denomination.value)}'),
    content: TextFormField(
      key: const ValueKey('bundle-size'),
      initialValue: _input,
      autofocus: true,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter('$maxQuantity'.length),
      ],
      decoration: InputDecoration(
        labelText: 'Billetes por toque',
        helperText: 'Se usa con "Botón de fajo", en Configuración',
        helperMaxLines: 2,
        errorText: _error,
        errorMaxLines: 2,
      ),
      onChanged: (text) => _input = text,
      onFieldSubmitted: (_) => _accept(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, 0),
        child: const Text('Sin fajo'),
      ),
      if (widget.denomination.bundle != null)
        TextButton(
          onPressed: () => Navigator.pop(context, -1),
          child: const Text('Restablecer'),
        ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _accept, child: const Text('Aceptar')),
    ],
  );
}
