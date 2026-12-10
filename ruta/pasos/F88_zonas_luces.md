# F88 — `probar_zonas_packs` en verde (luces)

> Ficha del 2026-12-10 (nivel: simple). Fila F88 del listado.

## 1. Causa (medida)
`linterna` y `orbe` de `claude_luces` no tienen vértices con código (0,0,0) (todo es metal/cuero/luz), así que su zona 0 (la
que la prueba exige primera y del color de la pieza) no existe. No es pack desfasado ni falta de la pieza «luz» (M39).

## 2. Cambio mínimo
`assets_3d_codex/claude_luces/generar_luces.py`: en linterna y orbe, el metal pasa a ser el código (0,0,0) (zonas por pieza) y
el color de la pieza es gris metal [0.75, 0.76, 0.78]. Antorcha igual. Se regenera `godot/packs/claude_luces/`.

## 3. Archivos
`generar_luces.py`, `godot/packs/claude_luces/*` (regenerado), `probar_packs.gd` (`CLAUDE_MAX_BYTES` solo si cambia el tamaño),
listado, `PLAN.md`, `revision-visual.md`.
No se tocan: límites, presets, manifiesto, formato, malla base, huesos, `agarres.json`.

## 4. Pruebas
`probar_zonas_packs.py`, `probar_packs.gd`, `probar_luz_pieza.gd`; control negativo: devolver el metal a (1,0,0).
