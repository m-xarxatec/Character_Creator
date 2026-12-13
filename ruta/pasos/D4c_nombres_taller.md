# D4c — Nombres distintos para las piezas del Taller en el `.glb`

> Ficha del 2026-12-13 (nivel: simple). Fila D4c del listado, vista en D4. Pedida por el usuario el 2026-12-13.
> Escrita tras leer `rigid_piece.gd` (`build`, `_imported`), `piece_import.gd` (`_write_card`: id = id del pack),
> `pack_library.gd` (`WORKSHOP_PREFIX`, `card["pack"]`) y `probar_equipar_taller.gd`.

## 1. Objetivo y «Hecho cuando»

Todas las piezas del Taller tienen el id interno «pieza» (`AssetStore.PIECE_ID`). Con dos puestas, sus mallas salen en
el `.glb` con el mismo nombre (`pieza_m0`). **Hecho cuando:** con dos piezas del Taller puestas, cada malla del `.glb`
tiene un nombre distinto, que empieza por el id de su pack (`taller_<id>_m0`).

## 2. Archivos

- Tocado: `godot/addons/creador/rigid_piece.gd` (`node_name(card)`: el id del pack si es del Taller; si no, el de la
  pieza, como hoy).
- Tocado: `godot/app/body_view.gd` (`_set_accessory` pasa a `build` la ficha con su `pack`: `PackLibrary.piece` no lo
  lleva).
- Prueba: `pruebas/godot/probar_equipar_taller.gd` (exporta con las dos puestas y comprueba nombres distintos).
- No se tocan: el formato de `pack.json`, los ids guardados en el `.gmolde`, ni las demás piezas (halo, cuernos,
  importadas): sus nombres en el `.glb` no cambian.

## 3. Diseño

`RigidPiece.node_name(card)`: si `card["pack"]` empieza por `PackLibrary.WORKSHOP_PREFIX`, devuelve el id del pack;
si no, `card["id"]`. `build` lo usa para el nodo y para las mallas (`<nombre>_m<k>`).

## 4. Prueba

Con las dos piezas del Taller de la prueba puestas: el `.glb` trae `<pack>_m0` de cada una y ningún nombre de malla
repetido. Control negativo: volver a `card["id"]` → FALLO. Se relanzan `probar_equipar_taller`, `probar_importar_pieza`
y la autoprueba.
