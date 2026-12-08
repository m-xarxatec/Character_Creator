# F70 — Prenda transparente que no oculta la piel

> Ficha del 2026-12-08 (nivel: simple). Fila F70 del listado. Escrita tras leer `ruta/pasos/M19_visor_transparente.md`,
> `skin_cull.gd` (`see_through`, M14) y `app/body_view.gd` (`_update_hide`, `set_zone_material`).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** en el editor, una pieza transparente con máscara `oculta` no deja un hueco en la piel (como M14 al exportar).
**Hecho cuando:**
1. Opaca: oculta la piel; con «Cristal»: no; al volver a «Tela»: la oculta otra vez.
2. Formato, presets, malla base y huesos sin cambios.

## 2. Qué existe ya

`SkinCull.see_through` (regla de M14/M19: pasada transparente de pieza o material con alfa) y `BodyView._update_hide`
(une las máscaras de las piezas puestas, 12.1b).

## 3. Archivos

- Tocado: `app/body_view.gd`. Prueba nueva: `pruebas/godot/probar_transparente_sin_ocultar.gd`.
- Documentos: listado, `PLAN.md`, `revision-visual.md`. No se tocan: formato, presets, malla, huesos, límites.

## 4. Diseño

`_update_hide` salta las piezas con `see_through`; `set_zone_material`, `refresh_material` y `replace_material` lo
llaman al cambiar el material (también Deshacer, que usa `set_zone_material`).

## 5. Prueba

`base/tights` con «Cristal» en la zona 0: vértices ocultos 0; con «Tela», > 0. Control negativo: sin el filtro falla.
