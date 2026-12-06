import 'package:flutter/material.dart';

import '../data/database.dart';
import '../data/models.dart';
import '../data/settings.dart';
import 'denominations_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.db, required this.settings});

  final AppDatabase db;
  final Settings settings;

  Future<void> _apply(BuildContext context, Future<void> change) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await change;
    } catch (error) {
      debugPrint('$error');
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo guardar la preferencia.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Configuración')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
          children: [
            const _Section('APARIENCIA'),
            _Choice<ThemeMode>(
              icon: Icons.palette_outlined,
              title: 'Tema',
              options: const {
                ThemeMode.light: 'Claro',
                ThemeMode.dark: 'Oscuro',
                ThemeMode.system: 'Sistema',
              },
              selected: settings.themeMode,
              onChanged: (v) => _apply(context, settings.setThemeMode(v)),
            ),
            _Choice<bool>(
              icon: Icons.format_size,
              title: 'Tamaño del texto',
              options: const {false: 'Normal', true: 'Grande'},
              selected: settings.largeText,
              onChanged: (v) => _apply(context, settings.setLargeText(v)),
            ),
            _toggle(
              icon: Icons.view_compact_outlined,
              title: 'Diseño compacto',
              detail: 'Resumen y filas ocupan menos y dejan ver más billetes',
              value: settings.compactSummary,
              onChanged: (v) => _apply(context, settings.setCompactSummary(v)),
            ),
            const _Section('COMPORTAMIENTO'),
            _toggle(
              icon: Icons.balance,
              title: 'Cuadre de caja',
              detail: 'Compara lo contado con lo que debería haber',
              value: settings.reconcile,
              onChanged: (v) => _apply(context, settings.setReconcile(v)),
            ),
            _toggle(
              icon: Icons.library_add_outlined,
              title: 'Botón de fajo',
              detail: 'Avanzado: un toque suma un fajo. Su tamaño se define en cada denominación',
              value: settings.bundleButton,
              onChanged: (v) => _apply(context, settings.setBundleButton(v)),
            ),
            _toggle(
              icon: Icons.delete_sweep_outlined,
              title: 'Confirmar al limpiar',
              detail: 'Pregunta antes de borrar la cuenta actual',
              value: settings.confirmClear,
              onChanged: (v) => _apply(context, settings.setConfirmClear(v)),
            ),
            _toggle(
              icon: Icons.edit_note,
              title: 'Pedir nota al guardar',
              detail: 'Si se desactiva, la cuenta se guarda con un toque',
              value: settings.askNote,
              onChanged: (v) => _apply(context, settings.setAskNote(v)),
            ),
            _Choice<bool>(
              icon: Icons.swap_vert,
              title: 'Orden de billetes',
              options: const {false: 'Mayor primero', true: 'Menor primero'},
              selected: settings.ascending,
              onChanged: (v) => _apply(context, settings.setAscending(v)),
            ),
            _toggle(
              icon: Icons.vertical_align_top,
              title: 'Agrupar billetes con cantidad',
              detail: 'Al pasar a otra fila, los que tienen cantidad suben',
              value: settings.groupUsed,
              onChanged: (v) => _apply(context, settings.setGroupUsed(v)),
            ),
            _denominations(context),
            _Choice<Currency?>(
              icon: Icons.payments_outlined,
              title: 'Moneda al abrir',
              detail: 'Se aplica la próxima vez que abras la app',
              options: {
                null: 'Última usada',
                for (final c in Currency.values) c: c.code,
              },
              selected: settings.fixedCurrency,
              onChanged: (v) => _apply(context, settings.setFixedCurrency(v)),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _denominations(BuildContext context) => Card(
    child: Column(
      children: [
        for (final c in Currency.values)
          ListTile(
            leading: const Icon(Icons.checklist),
            title: Text(
              'Denominaciones ${c.code}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text('Elige cuáles usar o añade nuevas'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => DenominationsScreen(db: db, currency: c),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _toggle({
    required IconData icon,
    required String title,
    required String detail,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => Card(
    child: SwitchListTile(
      secondary: Icon(icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(detail),
      value: value,
      onChanged: onChanged,
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
    child: Semantics(
      header: true,
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

/// Card with a title and one segment per option.
class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.detail,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (detail != null)
            Padding(
              padding: const EdgeInsets.only(left: 40),
              child: Text(detail!),
            ),
          const SizedBox(height: 10),
          SegmentedButton<T>(
            showSelectedIcon: false,
            segments: [
              for (final MapEntry(:key, :value) in options.entries)
                ButtonSegment(
                  value: key,
                  label: Text(value, textAlign: TextAlign.center),
                ),
            ],
            selected: {selected},
            onSelectionChanged: (s) => onChanged(s.single),
          ),
        ],
      ),
    ),
  );
}
