# M74 — Más materiales: Porcelana y Piedra

> Ficha del 2026-12-09 (nivel: simple). Fila M74 del listado. Escrita tras leer `materiales.json`, `body_material.gd`
> (`SKIN_MATERIALS`, `skin_material_*`), `material_library.gd` y la ficha M26.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** dos materiales de serie nuevos, usables en la piel y en las piezas.
**Hecho cuando:**
1. `materiales.json` termina con «Porcelana» y «Piedra» (al final: los números guardados de `skin_material` no cambian).
2. La barra «Material» de Acabado llega a 12 y muestra sus nombres.
3. En el `.glb` salen con la rugosidad de `ZoneExport.material`.

## 2. Qué no entra (PARADA)

**Materiales propios del usuario en la piel: no se hace.** `skin_material` es un número que se guarda en el preset y el
`.gmolde`; los propios viven en `user://materiales/` y su posición cambia al crear o borrar uno (el proyecto abriría con
otro material, o con ninguno). Haría falta guardar el id (y en el `.gmolde` el material entero, como `to_project`):
cambia el formato del proyecto. Decisión del usuario.

## 3. Archivos

- Tocados: `godot/addons/creador/materiales.json`, `body_material.gd` (`SKIN_MATERIALS` 12 y rango 12),
  `pruebas/godot/probar_materiales.gd` (lista de 12).
- Prueba nueva: `pruebas/godot/probar_materiales_piel_nuevos.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: presets, `manifiesto.json`, formato del proyecto, malla, huesos, `finish_panel.gd` (los nombres salen del json).

## 4. Diseño

- Porcelana: color 0,96 0,95 0,93; brillo tamaño 0,12 y fuerza 0,7; borde 0,1.
- Piedra: color 0,5 0,49 0,47; brillo tamaño 0,5 y fuerza 0,05; borde 0,15.
- Deshacer: la barra ya está en el estado de `watch("acabado")` (F75); no hace falta nada.

## 5. Prueba (`probar_materiales_piel_nuevos.gd`, sin ventana)

Lista y rango, nombres, valores distintos de cero, barra de Acabado hasta 12, `.glb` de cada uno con su rugosidad
(sin prenda). Control negativo: renombrar `piedra` en el json → falla la lista (hecho y deshecho).

## 6. Juicio visual

Lo juzga el responsable (`revision-visual.md`, sección M74).
