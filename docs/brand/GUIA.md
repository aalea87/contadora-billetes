# fajo · guía de marca

**Idea:** una F construida con tres billetes inclinados hacia adelante: efectivo en orden y en movimiento.
**Lema:** Cuenta rápido.

## Archivos (`svg/`)

| Archivo | Uso |
|---|---|
| `fajo-logotipo.svg` | Principal, sobre marfil o blanco |
| `fajo-logotipo-negativo.svg` | Sobre verde o fondos oscuros |
| `fajo-logotipo-una-tinta.svg` | Impresión a un color, sellos, recibos |
| `fajo-simbolo*.svg` | Cuando el nombre ya está presente |
| `fajo-icono.svg` | Ícono de app (cuadrado; el sistema recorta las esquinas) |

## Color

| Nombre | HEX | RGB | Papel |
|---|---|---|---|
| Verde fajo | `#0F3D30` | 15 61 48 | Color principal y texto |
| Marfil | `#F6F2E9` | 246 242 233 | Fondo |
| Oro | `#C8A04E` | 200 160 78 | Solo el billete superior; nunca para texto sobre fondo claro (poco contraste) |

## Tipografía

URW Gothic: Demi para el nombre, Book con espaciado amplio para el lema. En los SVG el texto ya está
convertido a trazos y no hace falta instalar la fuente.

## Reglas

- Área de respeto: el alto de un billete del símbolo por cada lado (ya incluida en los logotipos).
- Tamaño mínimo: símbolo 24 px; logotipo con lema 160 px de ancho. Más pequeño, usar solo el símbolo.
- No girar, deformar, añadir sombras o degradados, cambiar colores ni enderezar la inclinación.

## Regenerar

`python3 docs/brand/build.py` desde la raíz reescribe los SVG y los íconos de Android, iOS y web.

## Antes de publicar

No se ha verificado que el nombre ni el símbolo estén libres de registro.
