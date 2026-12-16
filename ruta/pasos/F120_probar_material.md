# F120 — `probar_material` en verde

> Ficha del 2026-12-16 (nivel: simple). Rama `trabajo-b`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** quitar los 2 fallos de `probar_material` que dejó M61b1, arreglando el código (la prueba no se toca).
**Hecho cuando:** `probar_material` da TODO BIEN y las pruebas que recorren `OUTLINE_DEFAULTS` siguen igual.

## 2. Archivos

- `godot/addons/creador/body_material.gd` (`OUTLINE_DEFAULTS`), `godot/addons/creador/outline.gdshader` (orden de los
  `discard`).
- Listado (F120), `PLAN.md`.

## 3. Diseño

1. `OUTLINE_DEFAULTS` gana `"has_zone_map": false`, como el `uniform` (M61b1 lo añadió al shader y no aquí). Al crear el
   material ya vale false; `PieceShader` lo pone después en las piezas con mapa.
2. En `fragment()` de `outline.gdshader`, el `discard` de `hide_mask` va primero y el de `width_px <= 0` después: los dos
   descartan, el orden no cambia el dibujo.

## 4. Prueba

`probar_material.gd` (la de siempre) y las que recorren `OUTLINE_DEFAULTS`: `probar_contorno_zona`,
`probar_tela_oscura`, `probar_textura_pieza`, `probar_linea`, `probar_toon_soft`, y las de M61b (`probar_mas_zonas*`).
