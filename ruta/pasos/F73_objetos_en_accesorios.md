# F73 — Objetos de pack en la pestaña Accesorios

> Ficha del 2026-12-08 (nivel: simple). Fila F73 del listado. Escrita tras leer `app/pieces_panel.gd`,
> `addons/creador/rigid_piece.gd`, `M20a_objetos_en_agarre.md` y `F72_giro_agarre.md`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** el bastón, el hacha, la maza y los 3 escudos salen en Accesorios y se ponen y quitan como los demás.
**Hecho cuando:**
1. El panel real de Accesorios lista `claude_objetos/baston` y un escudo de `claude_escudos`.
2. Se ponen (en su agarre de serie, con zonas), se quitan y se deshacen.
3. `pack.json`, formato del proyecto, presets, malla y huesos, sin cambios.

## 2. Archivos

- Tocado: `godot/app/pieces_panel.gd` (`setup`). Prueba nueva: `pruebas/godot/probar_objetos_accesorios.gd`.
- Documentos: listado, `PLAN.md`, `revision-visual.md`.

## 3. Causa y diseño

1. **Causa:** `setup` solo listaba piezas con `sigue_al_cuerpo` o `generador`; las rígidas con `archivo` quedaban fuera.
2. **Arreglo:** el filtro usa también `RigidPiece.is_rigid(card)` (ya la usa `body_view`).

## 4. Prueba

`probar_objetos_accesorios.gd`, por el panel real. Control negativo: sin `is_rigid` en el filtro, no salen.
