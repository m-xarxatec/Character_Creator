# F72 — Objetos en la espalda, ya girados

> Ficha del 2026-12-08 (nivel: simple). Fila F72 del listado. Escrita tras leer `app/place_row.gd`,
> `addons/creador/rigid_piece.gd`, `M20b_escudos.md` y `M72_deshacer_color_sitio.md`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** al llevar una pieza a otro punto de agarre con «Colocar», sale ya girada y bien puesta.
**Hecho cuando:**
1. El escudo pasado a `socket_back` mira hacia atrás (normal -Z) y no entra en el cuerpo.
2. Volver a la mano lo deja como estaba; cambiar de punto es un paso de Deshacer (M72).
3. Los nodos `socket_*`, el `.glb`, el formato del proyecto, presets, malla y huesos, sin cambios.

## 2. Archivos

- Nuevo: `godot/addons/creador/agarres.json` (tabla: punto de agarre → giro y posición de partida).
- Tocados: `godot/addons/creador/rigid_piece.gd` (`grip_place`, `default_place`), `godot/app/place_row.gd` (`_put_in_bone`).
- Prueba: ampliar `pruebas/godot/probar_objetos_agarre.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: `socket_*`, `sockets.gd`, formato, presets, malla, huesos, límites existentes.

## 3. Diseño (una frase cada decisión)

1. **Datos, no código:** `agarres.json` solo trae `socket_back` (giro 180° en Y y 5 cm hacia atrás); manos y cadera salen
   alineadas con el cuerpo (medido: los 4 anclajes tienen los ejes del mundo).
2. **Solo al colocar:** `place_row` usa `RigidPiece.grip_place(hueso, escala)` en vez de «sin giro»; un sitio guardado en el
   proyecto no pasa por ahí y se respeta.
3. **Anclaje de serie:** `default_place` aplica el agarre solo si la ficha trae sitio vacío (sin giro ni posición).
4. **Deshacer:** sigue siendo `_recorded` (un paso).

## 4. Prueba

`probar_objetos_agarre.gd`: cara hacia atrás, holgura al cuerpo (13,5 mm medidos; límite `BACK_GAP_MM` = 0, PROVISIONAL),
Deshacer/Rehacer y vuelta a la mano. Control negativo: sin el giro de la tabla falla (cara +Z, -123,5 mm).
