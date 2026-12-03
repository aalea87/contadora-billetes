# Contadora de billetes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Cascarón funcional de una app Flutter que cuenta billetes en CUP y USD y guarda un historial local.

**Architecture:** Una clase `AppDatabase` concentra todo el SQL; un `CountController` (`ChangeNotifier`) mantiene la cuenta en curso; las pantallas son widgets con `setState` y navegación con `Navigator`. Sin capas de repositorio, inyección de dependencias ni paquetes de estado.

**Tech Stack:** Flutter 3.47.9, Dart 3.13.7, `sqflite`, `path`, `flutter_localizations`; `sqflite_common_ffi` solo para pruebas.

**Spec:** `docs/superpowers/specs/2026-12-03-contadora-billetes-design.md`

## Global Constraints

- Plataformas: Android e iOS. En este equipo (Linux) solo se verifica Android.
- Identificador: `com.miimpulso.contadora_billetes` (provisional). Flutter genera en iOS `com.miimpulso.contadoraBilletes`, porque iOS no admite `_`; se deja así.
- Interfaz en español. Funciona sin internet.
- Importes y cantidades enteros. Cantidad: 0 a 9 999 999 (7 dígitos). Denominación: 1 a 1 000 000.
- Semilla CUP: 1, 3, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000. USD: 1, 2, 5, 10, 20, 50, 100.
- Una denominación creada por el usuario se permite y se muestra con el texto `No verificada` (Contar, Denominaciones y Detalle). Se guarda como columna `custom` en `denominations` y se copia a `count_lines`, para que el historial conserve la marca.
- Nunca se suman monedas distintas.
- Trabajar en la rama `feat/cascaron`, no en `main`.

## Review Focus

1. Doble toque en "Guardar": se crea una sola cuenta (Task 4).
2. Texto pegado como `-5`, `1.5`, `abc` o 8+ dígitos: solo entran dígitos, máximo 7 (Task 4).
3. Pantalla pequeña con teclado abierto y totales enormes: el total sigue visible, sin desbordes (Task 4).
4. Cambiar de moneda o reabrir la app: cada borrador reaparece en sus campos, sin mezclarse (Task 4).
5. Denominación nueva vacía, `0`, `1000001` o repetida: mensaje claro y nada se guarda (Task 5).

## Estructura de archivos

```
lib/
  main.dart                          arranque y MaterialApp
  format.dart                        formato de miles y fechas
  data/models.dart                   tipos y cálculos
  data/database.dart                 esquema, semilla y consultas
  screens/count_controller.dart      estado de la cuenta en curso
  screens/count_screen.dart          Contar
  screens/denominations_screen.dart  Denominaciones
  screens/history_screen.dart        Historial
  screens/count_detail_screen.dart   Detalle
test/
  helpers.dart · models_test.dart · database_test.dart
  count_screen_test.dart · denominations_screen_test.dart · history_screen_test.dart
```

---

### Task 1: Proyecto base

**Files:**
- Create: proyecto Flutter en la raíz del repositorio
- Modify: `.gitignore`, `README.md`

**Interfaces:**
- Produces: paquete Dart `contadora_billetes` con las dependencias instaladas.

- [ ] **Step 1: Crear la rama y el proyecto**

```bash
git checkout -b feat/cascaron
flutter create --org com.miimpulso --project-name contadora_billetes --platforms android,ios .
flutter pub add sqflite path
flutter pub add flutter_localizations --sdk=flutter
flutter pub add dev:sqflite_common_ffi
```

- [ ] **Step 2: Corregir `.gitignore`**

La regla `*.lock` existente excluye archivos que una app debe versionar. Añadir al final:

```
!pubspec.lock
!**/ios/Podfile.lock
```

- [ ] **Step 3: Nombre visible y README**

`android:label` en `android/app/src/main/AndroidManifest.xml` y `CFBundleDisplayName` en `ios/Runner/Info.plist`: `Contadora de billetes`. En `README.md`: descripción en una línea y los comandos `flutter run`, `flutter test`.

- [ ] **Step 4: Verificar**

Run: `flutter analyze && flutter test && grep -r "com.miimpulso.contadora_billetes" android/app/build.gradle.kts`
Expected: sin problemas, pruebas en verde y el identificador presente. `git status` muestra `pubspec.lock`.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "chore: scaffold flutter project with spec and plan"
```

---

### Task 2: Modelos, cálculos y formato

**Files:**
- Create: `lib/data/models.dart`, `lib/format.dart`
- Test: `test/models_test.dart`

**Interfaces:**
- Produces:
  - `enum Currency { cup, usd }` con `String get code` (`'CUP'`, `'USD'`)
  - `const int maxQuantity = 9999999; const int maxDenomination = 1000000;`
  - `Denomination({required int id, required Currency currency, required int value, required bool active, required bool custom})`
  - `CountLine({required int value, required int quantity, bool custom = false})`, `int get subtotal`
  - `SavedCount({required int id, required DateTime createdAt, required Currency currency, required String note, required int total})`
  - `int totalOf(Iterable<CountLine> lines)`, `int billsOf(Iterable<CountLine> lines)`
  - `String formatInt(int n)` (miles separados por espacio), `String formatDate(DateTime d)` (`dd/MM/yyyy HH:mm`)

- [ ] **Step 1: Escribir las pruebas**

```dart
test('totales', () {
  const lines = [CountLine(value: 1000, quantity: 250), CountLine(value: 500, quantity: 40)];
  expect(totalOf(lines), 270000);
  expect(billsOf(lines), 290);
  expect(totalOf(const []), 0);
  expect(const CountLine(value: maxDenomination, quantity: maxQuantity).subtotal, 9999999000000);
});

test('formato', () {
  expect(formatInt(0), '0');
  expect(formatInt(999), '999');
  expect(formatInt(270000), '270 000');
  expect(formatInt(9999999000000), '9 999 999 000 000');
  expect(formatDate(DateTime(2026, 1, 5, 9, 7)), '05/01/2026 09:07');
});
```

- [ ] **Step 2:** `flutter test test/models_test.dart` → FAIL (no existen los símbolos).
- [ ] **Step 3:** Implementar los dos archivos, sin paquete `intl`.
- [ ] **Step 4:** `flutter test test/models_test.dart` → PASS.
- [ ] **Step 5:** `git add lib test && git commit -m "feat: add count models and formatting"`

---

### Task 3: Base de datos

**Files:**
- Create: `lib/data/database.dart`, `test/helpers.dart`
- Test: `test/database_test.dart`

**Interfaces:**
- Consumes: Task 2.
- Produces `class AppDatabase`:
  - `static Future<AppDatabase> open({DatabaseFactory? factory, String? path})` (por defecto `contadora.db` en `getDatabasesPath()`)
  - `Future<void> close()`
  - `Future<List<Denomination>> denominations(Currency c)`: todas, valor descendente
  - `Future<void> addDenomination(Currency c, int value)`: `custom = 1`; `ArgumentError` fuera de rango, `StateError` si ya existe
  - `Future<void> setDenominationActive(int id, bool active)`: al ocultar borra su línea de borrador en la misma transacción
  - `Future<Map<int, int>> draft(Currency c)`: valor → cantidad
  - `Future<void> setDraftQuantity(Currency c, int value, int quantity)`: 0 borra la línea; `ArgumentError` fuera de rango
  - `Future<void> clearDraft(Currency c)`
  - `Future<int> saveCount(Currency c, Map<int, int> quantities, {String note = '', required DateTime now})`: en una transacción inserta cuenta y líneas (> 0), copia `custom`, calcula `total` y borra el borrador de `c`; `StateError` si el total es 0
  - `Future<List<SavedCount>> counts({Currency? currency})`: más reciente primero
  - `Future<List<CountLine>> countLines(int countId)`: valor descendente
  - `Future<void> deleteCount(int id)`
- `test/helpers.dart`: `Future<AppDatabase> openTestDb()` con `sqfliteFfiInit()`, `databaseFactoryFfiNoIsolate` e `inMemoryDatabasePath`.

- [ ] **Step 1: Escribir las pruebas** (`db` se abre en `setUp` y se cierra en `tearDown`)

```dart
test('semilla', () async {
  final cup = await db.denominations(Currency.cup);
  expect(cup.map((d) => d.value),
      [20000, 10000, 5000, 2000, 1000, 500, 200, 100, 50, 20, 10, 5, 3, 1]);
  expect(cup.every((d) => d.active && !d.custom), isTrue);
  expect((await db.denominations(Currency.usd)).map((d) => d.value), [100, 50, 20, 10, 5, 2, 1]);
});

test('denominación nueva: marcada, validada y sin duplicados', () async {
  await db.addDenomination(Currency.cup, 50000);
  expect((await db.denominations(Currency.cup)).first.custom, isTrue);
  expect(() => db.addDenomination(Currency.cup, 50000), throwsStateError);
  expect(() => db.addDenomination(Currency.cup, 0), throwsArgumentError);
  expect(() => db.addDenomination(Currency.cup, 1000001), throwsArgumentError);
});

test('borrador por moneda; ocultar lo limpia', () async {
  await db.setDraftQuantity(Currency.cup, 100, 5);
  await db.setDraftQuantity(Currency.usd, 100, 7);
  await db.setDraftQuantity(Currency.cup, 100, 6);
  expect(await db.draft(Currency.cup), {100: 6});
  final d = (await db.denominations(Currency.cup)).firstWhere((d) => d.value == 100);
  await db.setDenominationActive(d.id, false);
  expect(await db.draft(Currency.cup), isEmpty);
  expect(await db.draft(Currency.usd), {100: 7});
});

test('guardar, historial estable y borrado en cascada', () async {
  await db.addDenomination(Currency.cup, 50000);
  await db.setDraftQuantity(Currency.cup, 50000, 2);
  final id = await db.saveCount(Currency.cup, {50000: 2, 100: 3, 50: 0},
      note: 'caja', now: DateTime(2026, 12, 3, 10));
  expect(await db.draft(Currency.cup), isEmpty);
  final d = (await db.denominations(Currency.cup)).first;
  await db.setDenominationActive(d.id, false);
  final saved = (await db.counts()).single;
  expect((saved.total, saved.note, saved.currency), (100300, 'caja', Currency.cup));
  final lines = await db.countLines(id);
  expect(lines.map((l) => (l.value, l.quantity, l.custom)), [(50000, 2, true), (100, 3, false)]);
  expect(await db.counts(currency: Currency.usd), isEmpty);
  await db.deleteCount(id);
  expect(await db.countLines(id), isEmpty);
});

test('no guarda una cuenta vacía', () async {
  expect(() => db.saveCount(Currency.cup, {100: 0}, now: DateTime(2026)), throwsStateError);
});
```

- [ ] **Step 2:** `flutter test test/database_test.dart` → FAIL.
- [ ] **Step 3:** Implementar. Esquema según la tabla "Datos" de la spec más las columnas `custom`; versión 1; `PRAGMA foreign_keys = ON` en `onConfigure`; `onUpgrade` declarado y vacío; `created_at` como milisegundos.
- [ ] **Step 4:** `flutter test test/database_test.dart` → PASS.
- [ ] **Step 5:** `git add lib test && git commit -m "feat: add local database for drafts and counts"`

---

### Task 4: Pantalla Contar

**Files:**
- Create: `lib/screens/count_controller.dart`, `lib/screens/count_screen.dart`
- Modify: `lib/main.dart` (reemplazar la plantilla)
- Delete: `test/widget_test.dart`
- Test: `test/count_screen_test.dart`

**Interfaces:**
- Consumes: Tasks 2 y 3.
- Produces:
  - `class CountController extends ChangeNotifier`: `CountController(AppDatabase db, {DateTime Function() now = DateTime.now})`; `AppDatabase get db`; `Currency get currency` (inicial CUP); `List<Denomination> get denominations` (solo activas); `int quantityOf(int value)`; `int get total`; `int get bills`; `bool get canSave` (total > 0 y sin guardado en curso); `Future<void> load()`; `Future<void> select(Currency c)`; `Future<void> setQuantity(int value, int quantity)`; `Future<void> clear()`; `Future<void> save(String note)`
  - `class ContadoraApp extends StatelessWidget` con `ContadoraApp({required AppDatabase db})`: Material 3, locale `es`
  - `class CountScreen extends StatefulWidget` con `CountScreen({required AppDatabase db})`
  - Claves: `ValueKey('qty-CUP-1000')` por campo, `ValueKey('total')` en el total

Decisiones:
- `load` descarta el resultado si la moneda cambió mientras leía.
- `setQuantity` actualiza memoria y notifica antes de escribir el borrador; si la escritura falla, la pantalla avisa con un `SnackBar`.
- Los campos van en `SingleChildScrollView` + `Column` (no lista perezosa), para que "siguiente" alcance filas fuera de pantalla.
- La barra de total es el último hijo del `body`, no `bottomNavigationBar`, para que quede sobre el teclado. El total usa `FittedBox`.
- `inputFormatters`: solo dígitos y límite de 7.
- Textos: `Limpiar`, `Guardar`, `Nota (opcional)`, `¿Limpiar la cuenta de CUP?`, `Cuenta guardada`, `No se pudo guardar. La cuenta se conserva.`; total `TOTAL 270 000 CUP`; contador `290 billetes`.

- [ ] **Step 1: Escribir las pruebas** (helper local `pumpApp` = `pumpWidget(ContadoraApp(db: db))` + `pumpAndSettle`; `qty(v)` = `find.byKey(ValueKey('qty-CUP-$v'))`)

```dart
testWidgets('cuenta, guarda y limpia el borrador', (t) async {
  await pumpApp(t);
  await t.enterText(qty(1000), '250');
  await t.enterText(qty(500), '40');
  await t.pumpAndSettle();
  expect(find.text('TOTAL 270 000 CUP'), findsOneWidget);
  expect(find.text('290 billetes'), findsOneWidget);
  await t.tap(find.text('Guardar'));
  await t.pumpAndSettle();
  await t.tap(find.widgetWithText(FilledButton, 'Guardar').last);
  await t.pumpAndSettle();
  expect((await db.counts()).single.total, 270000);
  expect(find.text('TOTAL 0 CUP'), findsOneWidget);
});

testWidgets('entrada: solo dígitos y máximo 7', (t) async {
  await pumpApp(t);
  await t.enterText(qty(1), '-1.5abc');
  await t.pumpAndSettle();
  expect(await db.draft(Currency.cup), {1: 15});
  await t.enterText(qty(1), '123456789');
  await t.pumpAndSettle();
  expect(await db.draft(Currency.cup), {1: 1234567});
});

testWidgets('cada moneda conserva su borrador, también al reabrir', (t) async {
  await db.setDraftQuantity(Currency.cup, 100, 5);
  await pumpApp(t);
  expect(find.text('TOTAL 500 CUP'), findsOneWidget);
  await t.tap(find.text('USD'));
  await t.pumpAndSettle();
  expect(find.text('TOTAL 0 USD'), findsOneWidget);
  await t.tap(find.text('CUP'));
  await t.pumpAndSettle();
  expect(t.widget<TextField>(qty(100)).controller!.text, '5');
});

testWidgets('pantalla pequeña con teclado y total enorme', (t) async {
  t.view.physicalSize = const Size(320, 568);
  t.view.devicePixelRatio = 1;
  t.view.viewInsets = const FakeViewPadding(bottom: 260);
  addTearDown(t.view.reset);
  await db.setDraftQuantity(Currency.cup, 20000, 9999999);
  await pumpApp(t);
  expect(t.getBottomLeft(find.byKey(const ValueKey('total'))).dy, lessThanOrEqualTo(308));
  expect(t.takeException(), isNull);
});

test('doble guardado crea una sola cuenta', () async {
  final c = CountController(db);
  await c.load();
  await c.setQuantity(100, 2);
  await Future.wait([c.save(''), c.save('')]);
  expect(await db.counts(), hasLength(1));
});

test('si guardar falla, la cuenta se conserva', () async {
  final c = CountController(db);
  await c.load();
  await c.setQuantity(100, 2);
  await db.close();
  await expectLater(c.save(''), throwsA(anything));
  expect(c.total, 200);
  expect(c.canSave, isTrue);
});
```

La última prueba cierra `db`; el `tearDown` debe tolerar un segundo `close`.

- [ ] **Step 2:** `flutter test test/count_screen_test.dart` → FAIL.
- [ ] **Step 3:** Implementar controlador, pantalla y `main` (`WidgetsFlutterBinding.ensureInitialized`, `AppDatabase.open()`, `runApp`). Filas con la marca `No verificada` cuando `custom`. Limpiar pide confirmación.
- [ ] **Step 4:** `flutter test && flutter analyze` → PASS, sin problemas.
- [ ] **Step 5:** `git add -A && git commit -m "feat: add counting screen with persistent draft"`

---

### Task 5: Pantalla Denominaciones

**Files:**
- Create: `lib/screens/denominations_screen.dart`
- Modify: `lib/screens/count_screen.dart` (botón `+ denominaciones`; al volver, `load()`)
- Test: `test/denominations_screen_test.dart`

**Interfaces:**
- Consumes: `AppDatabase`, `Currency`, `CountController.load()`.
- Produces: `DenominationsScreen({required AppDatabase db, required Currency currency})`

Un `SwitchListTile` por denominación (`ValueKey('den-100')`), con `No verificada` si `custom`. Botón flotante `Añadir` abre un diálogo numérico con `Aceptar` y `Cancelar`; los errores se muestran en el diálogo: `Escribe un valor entre 1 y 1 000 000`, `Esa denominación ya existe`. Ocultar con cantidad en el borrador pide confirmación (`Se quitará de la cuenta actual`).

- [ ] **Step 1: Escribir las pruebas** (la pantalla se monta dentro de un `MaterialApp`)

```dart
testWidgets('añadir valida y marca como no verificada', (t) async {
  await pump(t);
  await t.tap(find.text('Añadir'));
  await t.pumpAndSettle();
  for (final (input, message) in [
    ('', 'Escribe un valor entre 1 y 1 000 000'),
    ('0', 'Escribe un valor entre 1 y 1 000 000'),
    ('1000001', 'Escribe un valor entre 1 y 1 000 000'),
    ('100', 'Esa denominación ya existe'),
  ]) {
    await t.enterText(find.byType(TextField), input);
    await t.tap(find.text('Aceptar'));
    await t.pumpAndSettle();
    expect(find.text(message), findsOneWidget);
  }
  expect(await db.denominations(Currency.cup), hasLength(14));
  await t.enterText(find.byType(TextField), '50000');
  await t.tap(find.text('Aceptar'));
  await t.pumpAndSettle();
  expect(find.text('No verificada'), findsOneWidget);
});

testWidgets('ocultar con borrador: cancelar no cambia nada', (t) async {
  await db.setDraftQuantity(Currency.cup, 20000, 3);
  await pump(t);
  await t.tap(find.byKey(const ValueKey('den-20000')));
  await t.pumpAndSettle();
  await t.tap(find.text('Cancelar'));
  await t.pumpAndSettle();
  expect(await db.draft(Currency.cup), {20000: 3});
  expect((await db.denominations(Currency.cup)).first.active, isTrue);
});
```

- [ ] **Step 2:** `flutter test test/denominations_screen_test.dart` → FAIL.
- [ ] **Step 3:** Implementar y enlazar desde Contar.
- [ ] **Step 4:** `flutter test && flutter analyze` → PASS.
- [ ] **Step 5:** `git add -A && git commit -m "feat: manage denominations"`

---

### Task 6: Historial y Detalle

**Files:**
- Create: `lib/screens/history_screen.dart`, `lib/screens/count_detail_screen.dart`
- Modify: `lib/screens/count_screen.dart` (botón en la `AppBar`, tooltip `Historial`)
- Test: `test/history_screen_test.dart`

**Interfaces:**
- Consumes: `AppDatabase.counts`, `countLines`, `deleteCount`; `formatInt`, `formatDate`.
- Produces: `HistoryScreen({required AppDatabase db})`; `CountDetailScreen({required AppDatabase db, required SavedCount count})`, que devuelve `true` al eliminar.

Filtro `SegmentedButton`: `Todas`, `CUP`, `USD`. Estado vacío: `Todavía no hay cuentas guardadas`. Cada fila muestra fecha, nota y `<total> <moneda>`; no hay suma general. Detalle: líneas `1 000 × 250 = 250 000`, total, nota, fecha, marca `No verificada`, botón `Eliminar` con confirmación.

- [ ] **Step 1: Escribir las pruebas**

```dart
testWidgets('estado vacío', (t) async {
  await pump(t);
  expect(find.text('Todavía no hay cuentas guardadas'), findsOneWidget);
});

testWidgets('filtra, muestra detalle y elimina', (t) async {
  await db.saveCount(Currency.cup, {1000: 250}, note: 'caja', now: DateTime(2026, 12, 1));
  await db.saveCount(Currency.usd, {20: 2}, note: 'dólares', now: DateTime(2026, 12, 2));
  await pump(t);
  expect(t.getTopLeft(find.text('40 USD')).dy, lessThan(t.getTopLeft(find.text('250 000 CUP')).dy));
  await t.tap(find.descendant(of: find.byType(SegmentedButton<Currency?>), matching: find.text('CUP')));
  await t.pumpAndSettle();
  expect(find.text('40 USD'), findsNothing);
  await t.tap(find.text('250 000 CUP'));
  await t.pumpAndSettle();
  expect(find.text('1 000 × 250 = 250 000'), findsOneWidget);
  await t.tap(find.text('Eliminar'));
  await t.pumpAndSettle();
  await t.tap(find.widgetWithText(FilledButton, 'Eliminar').last);
  await t.pumpAndSettle();
  expect(find.text('Todavía no hay cuentas guardadas'), findsOneWidget);
  expect(await db.counts(), hasLength(1));
});
```

- [ ] **Step 2:** `flutter test test/history_screen_test.dart` → FAIL.
- [ ] **Step 3:** Implementar ambas pantallas y enlazar desde Contar.
- [ ] **Step 4: Verificación final**

Run: `flutter analyze && flutter test && flutter build apk --debug`
Expected: sin problemas, todo en verde y APK en `build/app/outputs/flutter-apk/app-debug.apk`.

Prueba manual en un teléfono o emulador Android (`flutter emulators`): contar, cerrar la app por completo y reabrir (el borrador sigue), guardar, ver historial, eliminar.

- [ ] **Step 5:** `git add -A && git commit -m "feat: add history and detail screens"`
