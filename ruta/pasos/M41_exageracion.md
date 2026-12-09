# M41 — Deslizador «Exageración»

> Ficha del 2026-12-09 (nivel: medio). Fila M41 del listado. Escrita tras leer `body_editor.gd`, `random_roll.gd`,
> `zone_picker.gd`, `main.gd` (`randomize_body`) y `deslizadores.csv`. No existía nada parecido.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** una barra «Exageración» que aleja (o acerca) del neutro todos los deslizadores de cuerpo a la vez. Es un
gesto, no un valor guardado: al soltar vuelve a ×1 y los valores quedan cambiados.
**Hecho cuando:** ×1 no cambia nada; ×2 duplica la distancia al neutro (recortando a [0, 1]); ×0 deja todo en el neutro;
un arrastre = un paso de Deshacer; la simetría se mantiene; el `.glb` exportado refleja los valores.

## 2. Archivos

- Nuevo: `godot/addons/creador/exaggerate.gd` (núcleo, sin interfaz).
- Tocados (2): `godot/app/zone_picker.gd` (la barra y sus 3 señales), `godot/app/main.gd` (`_exaggerate_start`, `exaggerate_body`).
- Prueba nueva: `pruebas/godot/probar_exageracion.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: `body_editor.gd`, presets, manifiesto, formato, `deslizadores.csv`, malla, huesos, límites.

## 3. Diseño (una frase cada decisión)

1. **Cuenta:** nuevo = neutro + (base − neutro) × factor, recortado a [0, 1]; `base` son los valores al empezar a arrastrar, así no acumula.
2. **Excluidos:** Altura y Complexión (no son «más o menos» de una forma), la zona Base (Alisado) y los Por crear; las zonas con candado tampoco cambian.
3. **Deshacer:** `begin_change` al empezar, `load_values` por cada valor de la barra, `end_change` al soltar: un solo paso.
4. **Barra:** 0 a 2, vuelve a 1 al soltar; solo con ratón (sin foco) para que todo cambio sea un arrastre completo.
5. **Simetría:** cada lado se calcula solo con el mismo factor, así una pareja igual sigue igual.
6. **Guardado:** nada nuevo en el proyecto (no hace falta valor propio).

## 4. Prueba

`(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_exageracion.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')`
Límite nuevo: `GROW_MM` 1,0 (`# PROVISIONAL`; medido 197 mm).
