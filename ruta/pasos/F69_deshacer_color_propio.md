# F69 — Deshacer el color de piezas sin color principal

> Ficha del 2026-12-08 (nivel: simple). Fila F69 del listado. Escrita tras leer `ruta/pasos/M72_deshacer_color_sitio.md`,
> `app/project_io.gd` (`worn_pieces`, `_restore_look`) y `app/body_view.gd` (`set_piece_color`, `own_colors`).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** en una pieza importada con colores propios, Ctrl+Z tras elegir un color devuelve el color de cada parte.
**Hecho cuando:**
1. Cambiar el color y deshacer deja `undo_state` igual que antes; rehacer, como después.
2. Formato del proyecto, presets, malla base y huesos sin cambios.

## 2. Qué existe ya

- `worn_pieces` guarda `colores: {}` si hay `own_colors`; `set_piece_color` quita ese marcador.
- `_restore_look` (M72) no tocaba el color de esas piezas.

## 3. Archivos

- Tocado: `app/project_io.gd` (`_restore_look`). Prueba: `pruebas/godot/probar_deshacer_color_sitio.gd`.
- Documentos: listado, `PLAN.md`, `revision-visual.md`. No se tocan: formato, presets, malla, huesos, límites.

## 4. Diseño

**Volver a poner la pieza:** si el estado pedido no tiene «principal» y el accesorio ya perdió `own_colors`, se quita y
se pone otra vez (recupera los colores de sus partes); después M72 devuelve zonas y sitio.

## 5. Prueba

Pieza propia (dos cajas) guardada en `user://packs` (se borra); cambiar color, deshacer, rehacer. Control negativo:
con el arreglo desactivado falla «deshacer».

## 6. Riesgos

- Las zonas editadas se devuelven tras re-poner la pieza; si ya no existen, se quedan las del pack.
