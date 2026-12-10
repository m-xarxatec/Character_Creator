# F94 — `probar_presets` en rojo

Nivel: simple.

## Causa
M42 añadió `liner_lower`, `liner_wing` y `liner_wing_lift` a `piel` (valores de serie en `body_material.gd`), y los 3 presets no los llevan: al cargar y guardar el texto cambia.

## Arreglo (opción 2, aprobada por el usuario 2026-12-10)
Añadir a `piel` de `anime`, `femenino` y `masculino` (`godot/datos/humana/presets/*.json`): `liner_lower` 1.0, `liner_wing` 0.0, `liner_wing_lift` 0.0, en orden alfabético, con tabuladores y salto de línea final (como los escribe el guardado). Recalcular los 3 sha256 del manifiesto (`godot/datos/humana/manifiesto.json`); `version` no cambia. `probar_presets.gd` no se toca.

## Archivos
`godot/datos/humana/presets/{anime,femenino,masculino}.json`, `godot/datos/humana/manifiesto.json`.

## Hecho
Claves añadidas y sha256 recalculados. `probar_presets.gd` y la autoprueba, TODO BIEN. Control negativo: sin `liner_wing_lift` en `anime.json` salta el ERROR de sha256; deshecho, vuelve a verde.
