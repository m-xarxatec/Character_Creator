# M72 — Deshacer color y sitio de piezas

> Ficha del 2026-12-08 (nivel: medio). Fila M72 del listado. Escrita tras leer `app/pieces_panel.gd`, `app/place_row.gd`,
> `app/project_io.gd` (`undo_state`, `wear_state`), `app/body_editor.gd` y `ruta/pasos/M16_deshacer_piezas.md`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** Ctrl+Z y Ctrl+Y también deshacen y rehacen el color y las zonas de una pieza que sigue puesta, y «Colocar».
**Hecho cuando:**
1. Cambiar el color de una pieza, el color o el material de una zona es un cambio de Deshacer; arrastrar el selector, uno solo.
2. Mover, girar o escalar un accesorio con el gizmo (un arrastre), elegir su hueso o «Restablecer» es un cambio cada uno.
3. Deshacer y rehacer dejan color, zonas y sitio **exactamente** como estaban (el sitio exacto de M16, no los 8 números).
4. «Ajustar ▸» (M17) ya entraba en Deshacer (largos y ajuste); sigue siendo un paso.
5. Formato del proyecto, presets, malla base y huesos sin cambios.

## 2. Qué existe ya (reutilizar)

- M16: `BodyEditor.watch` + `ProjectIO.undo_state`/`wear_state`; `undo_state` ya guarda color, zonas y `sitio`; solo
  `wear_state` no los devolvía a una pieza que sigue puesta.
- Los deslizadores del panel ya usan `drag_started`/`drag_ended` + `_recorded` (un arrastre = un cambio).

## 3. Archivos

- Tocados: `app/project_io.gd` (`_restore_look`), `app/pieces_panel.gd` (selectores y material dentro de un cambio),
  `app/place_row.gd` (gizmo, hueso y Restablecer con Deshacer), `app/body_editor.gd` (`is_changing`).
- Prueba nueva: `pruebas/godot/probar_deshacer_color_sitio.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: núcleo, `transform_gizmo.gd`, formato, presets, malla, huesos, límites.

## 4. Diseño (una frase cada decisión)

1. **Devolver lo que cambió:** `wear_state` llama a `_restore_look` para cada pieza que sigue: compara y solo cambia
   color (si hay «principal»), zonas (`worn_zones`) y hueso o sitio exacto del accesorio.
2. **Un selector = un cambio:** `pressed` abre el cambio y `popup_closed` lo cierra; dentro, `_recorded` solo aplica.
3. **Un arrastre del gizmo = un cambio:** el primer `moved_by`/`turned_by`/`scaled_by` abre el cambio (antes de mover)
   y `released` lo cierra; `close()` lo cierra si se cerró a medias.
4. **Hueso y Restablecer:** cada uno es un cambio suelto; el desplegable de hueso se pone al día si Deshacer lo cambia.

## 5. Prueba (`probar_deshacer_color_sitio.gd`, sin ventana, con `main.gd`)

- Color de pieza (3 cambios en un arrastre), color y material de zona, Colocar (3 pasos de gizmo) y Ajustar (alas).
- Cada uno: un solo `undo` deja `undo_state` igual que antes y `redo` como después.
- Control negativo: sin `_restore_look` fallan color, zona, material y colocar; sin `begin_change` en `_grab`, color y zona.

## 6. Riesgos

- Un selector abierto cuando se pulsa Ctrl+Z no cierra su cambio hasta cerrarse (se cierra al soltar el selector).
- Un color de partes propias (importadas, sin «principal») no se restaura por color; sí sus zonas y sitio.
