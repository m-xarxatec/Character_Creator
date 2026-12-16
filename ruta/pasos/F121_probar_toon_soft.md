# F121 — `probar_toon_soft` en verde

> Ficha del 2026-12-16 (nivel: simple). Rama `trabajo-b`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** quitar el fallo de `probar_toon_soft` que dejó D19b, arreglando el código (la prueba no se toca).
**Hecho cuando:** `probar_toon_soft` da TODO BIEN y las pruebas que recorren `SOFT_DEFAULTS` y las del dibujo siguen igual.

## 2. Archivos

- `godot/addons/creador/body_material.gd` (`SOFT_DEFAULTS`).
- Listado (F121), `PLAN.md`.

## 3. Diseño

1. `SOFT_DEFAULTS` gana `"pattern_bump": 0.0`, como el `uniform` (D19b lo añadió al shader y no aquí). Al crear el
   material ya vale 0; `_set_pattern_relief` y `set_style` lo ponen después si hay dibujo con relieve.
2. `pattern_relief` (sampler) no entra: la prueba no cuenta los sampler sin valor, como `skin_relief`.

## 4. Prueba

`probar_toon_soft.gd` y las que recorren `SOFT_DEFAULTS` o el dibujo: `probar_piel`, `probar_piel_mojada`,
`probar_relieve_bump` y las de D19 (`probar_dibujo_piel*`).
