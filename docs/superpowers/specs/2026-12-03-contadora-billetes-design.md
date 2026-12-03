# Contadora de billetes: diseño del cascarón

Fecha: 2026-12-03

## Intención

Pequeños negocios sin máquina contadora necesitan contar grandes cantidades de billetes.
El usuario indica cuántos billetes tiene de cada denominación, ve el total al instante y
guarda la cuenta para consultarla después.

## Objetivos

- Contar rápido: denominación, cantidad, subtotal y total en una sola pantalla.
- Varias monedas, empezando con CUP y USD. Cada cuenta es de una sola moneda.
- Historial persistente de cuentas.
- Funcionar sin internet.

## No objetivos (en esta versión)

Conversión entre monedas, usuarios, sincronización, exportar o compartir, copias de
seguridad propias, reportes, cámara/OCR, crear monedas nuevas desde la app, editar una
cuenta ya guardada.

## Anti-objetivos

- Perder una cuenta a medias porque el sistema cerró la app.
- Que el historial cambie al modificar las denominaciones.
- Contar requiere muchos toques por billete.

## Restricciones

- Flutter 3.47.9 / Dart 3.13.7. Android, iOS y web (Chrome). Interfaz en español.
- Compilar iOS requiere macOS; en el equipo actual (Linux) solo se verifica Android.
- Importes y cantidades son enteros.
- Identificador provisional: `com.miimpulso.contadora_billetes` (cambiar antes de publicar).

## Enfoques considerados

| Enfoque | A favor | En contra |
|---|---|---|
| 1. `sqflite` + `setState`/`ChangeNotifier` | Pocas dependencias, sin generación de código | SQL y migraciones a mano |
| 2. `drift` + `Riverpod` | Consultas tipadas, escala mejor | Generación de código y más estructura |
| 3. Clave-valor (`hive`) | Arranque rápido | Consultar el historial es incómodo |

**Elegido: 1** (decisión del usuario). La app es pequeña y no necesita más.

## Pantallas

### Contar (principal)

```
[ CUP | USD ]                    [Historial]
 Billete     Cantidad        Subtotal
  1000      [   250 ]         250 000
   500      [    40 ]          20 000
   ...                      [+ denominaciones]
-------------------------------------------
 290 billetes          TOTAL 270 000 CUP
 [Limpiar]                      [Guardar]
```

- Filas de mayor a menor. Teclado numérico; "siguiente" pasa a la fila de abajo.
- Cantidad vacía vale 0; máximo 7 dígitos; solo enteros no negativos.
- Total siempre visible, también con el teclado abierto.
- Cada moneda conserva su propia cuenta a medias (borrador), guardada en la base de datos.
- Limpiar pide confirmación y afecta solo a la moneda visible.
- Guardar pide una nota opcional, crea la cuenta con fecha y hora y limpia el borrador.
  Deshabilitado si el total es 0.

### Denominaciones

Por moneda: activar u ocultar cada denominación y añadir una nueva (entero de 1 a
1 000 000, sin duplicados; el tope evita que un total desborde). No se borran. Ocultar una con cantidad en el borrador la quita del borrador,
previa confirmación.

### Historial

Lista de la más reciente a la más antigua: fecha, nota, moneda y total. Filtro: Todas,
CUP, USD. Nunca se suman monedas distintas. Estado vacío con mensaje.

### Detalle

Desglose de la cuenta (denominación, cantidad, subtotal), total, nota, fecha.
Eliminar, con confirmación.

## Datos

| Tabla | Campos |
|---|---|
| `denominations` | id, currency, value, active; único (currency, value) |
| `counts` | id, created_at, currency, note, total |
| `count_lines` | count_id → counts (borrado en cascada), value, quantity |
| `draft_lines` | currency, value, quantity; único (currency, value) |

`count_lines` copia el valor del billete, no referencia `denominations`. Solo se guardan
líneas con cantidad mayor que 0. Guardar una cuenta es una transacción. La base nace en
versión 1, con las migraciones preparadas vía `onUpgrade`.

### Denominaciones iniciales

- CUP: 1, 3, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000
- USD: 1, 2, 5, 10, 20, 50, 100

El uaurio pueda incluir y añadirlas nuevas denominaciones, por que se estima que a futuro puedo crearse, pero como son creadas por el usuario de cierta manerca que se marque como que no esta verificada esa denominación nueva pero si lo permita.

## Estructura

```
lib/
  main.dart
  data/      base de datos y modelos
  screens/   contar · denominaciones · historial · detalle
```

## Errores y pruebas

- Si falla guardar, se avisa y el borrador se conserva.
- Pruebas: cálculo de totales, capa de datos (guardar, borrar en cascada, borrador,
  historial intacto al cambiar denominaciones) y un test de la pantalla Contar.

## A criterio de quien implemente

Tema visual (Material 3), formato de miles y fechas, nombres de clases, paquetes
auxiliares mínimos.
