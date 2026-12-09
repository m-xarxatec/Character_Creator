# F74 — Dos pruebas en rojo heredadas 

> Ficha del 2026-12-09 (nivel: simple). Fila F74 del listado.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que `probar_material` y `probar_brillo_translucidez` den TODO BIEN.
**Hecho cuando:** ambas pasan; límites, manifiesto y datos intactos.

## 2. Qué existe ya

- `has_zones` y `glass_zones` son uniform de `outline.gdshader` que pone `piece_shader.gd` (M19), no `BodyMaterial`.
- `skin_material` (M26) es un deslizador que va a `skin_mat_*`, no a un uniform propio.
- El manifiesto de `godot/datos/humana/` solo lista `piel.png`; faltan `maquillaje.png`, `regiones.png` y `grosor.png`.

## 3. Archivos

- Tocado: `pruebas/godot/probar_material.gd`.
- Tocado con permiso: `godot/datos/humana/manifiesto.json` (3 entradas, sin cambiar `version`).

## 4. Diseño

- `probar_material`: ignora esos dos uniform del contorno (`PIECE_ONLY`) y salta `skin_material` en SL.5. HECHO, TODO BIEN; control negativo detectado.
- `probar_brillo_translucidez`: aprobado por el usuario (opción a): el manifiesto suma los 3 PNG con su sha256. HECHO; la prueba pide ventana y da TODO BIEN con ella.

## 5. Prueba

`(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_material.gd)`
