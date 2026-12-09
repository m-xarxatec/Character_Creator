# F75 — Deshacer en Acabado

> Ficha del 2026-12-09 (nivel: simple). Fila F75 del listado. Escrita tras leer `ruta/pasos/F69_deshacer_color_propio.md`,
> `app/body_editor.gd` (`watch`, `begin_change`, `end_change`) y `app/finish_panel.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** Ctrl+Z y Ctrl+Y deshacen y rehacen los cambios del panel Acabado (estilo, colores, barras de acabado y de piel).
**Hecho cuando:**
1. Cada cambio del panel, deshecho y rehecho, deja el estado exacto de antes y de después.
2. Arrastrar una barra o tener abierto un selector de color es un solo paso.
3. Formato, presets, malla y huesos sin cambios.

## 2. Qué existe ya

- `editor.watch(parte, read, put)` (M16): estado «vivo» que entra en cada foto de Deshacer.
- Los tatuajes (PO.3b) ya lo usan. La piel mojada y el material de piel son claves de `BodyMaterial.SKIN`: entran con la piel.

## 3. Archivos

- Tocado: `app/finish_panel.gd`. Prueba nueva: `pruebas/godot/probar_deshacer_acabado.gd`.
- Documentos: listado, `PLAN.md`, `revision-visual.md`. No se tocan: núcleo, formato, presets, límites.

## 4. Diseño

- `watch("acabado")` lee `{estilo, colores, acabado, piel}` y lo vuelve a poner (`_put_finish`: estilo si cambió, luego colores, acabado y piel).
- `_edit(cambio)`: un cambio suelto es un paso; dentro de un gesto abierto solo se aplica.
- Barras: pulsar abre el gesto, `drag_ended` lo cierra. Selectores: `pressed` abre, `popup_closed` cierra.

## 5. Prueba

Cada control del panel, deshacer y rehacer; arrastre y selector = un paso; deshacer todo = estado inicial.
Control negativo: sin el `watch` fallan 10; sin el inicio del arrastre falla «arrastre: un solo paso».

## 6. Riesgos

- Un selector cuyo `popup_closed` no llegue deja el gesto abierto hasta el siguiente cambio de otro control.
