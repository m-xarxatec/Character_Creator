# F71 — Dos pruebas en rojo heredadas

> Ficha del 2026-12-08 (nivel: simple). Fila F71 del listado. El usuario aprobó cambiar lo que esperan las pruebas, no sus límites.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que `probar_textura_pieza` y `probar_licencias` den TODO BIEN.
**Hecho cuando:** ambas pasan; límites numéricos intactos; el control negativo (poner textura sin quitarla) salta.

## 2. Qué existe ya

`set_style` pone los parámetros propios del contorno (`width_px`, `face_scale`, `hand_scale`, `hand_max_mm`, `has_zones`, `glass_zones`): son del estilo, ajenos a la textura.
`godot/CREDITOS.txt` es copia de `CREDITOS.md` (que manda); le faltaban 3 filas.

## 3. Archivos

- Tocados: `pruebas/godot/probar_textura_pieza.gd`, `godot/CREDITOS.txt` (copia de `CREDITOS.md`).
- No se toca: código del núcleo, límites.

## 4. Diseño

Tras quitar la textura, la prueba ignora todo `contorno/*` salvo `contorno/base_tex` (regla por prefijo, no lista de nombres).
`cp CREDITOS.md godot/CREDITOS.txt`.

## 5. Prueba

Las dos pruebas con `--path godot` / `--path pruebas/godot` según su cabecera.
