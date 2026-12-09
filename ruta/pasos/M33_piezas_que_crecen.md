# M33 — Piezas que crecen

> Ficha del 2026-12-09 (nivel: medio). Fila M33 del listado. Escrita tras leer `piece_adjust.gd`, `categorias.json`,
> `body_view.gd` (`set_piece_adjust`), `pieces_panel.gd`, `project_io.gd` y la ficha de M17. Sin señales de alarma de
> `ruta/GUIA_MODELOS.md` §3.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** un ajuste «Largo» genérico por categoría: estira la pieza a lo largo de su eje, desde su raíz.
**Hecho cuando:**
1. Una pieza con categoría `cuernos`, `puas`, `placas` o `cristales` tiene en «Ajustar ▸» (los de M17) Largo y Tamaño.
2. Largo estira la pieza a lo largo de su eje y la raíz (donde se pega al cuerpo) no se mueve; todo a 1 la deja igual.
3. Entra en Deshacer, se guarda en `"parametros"` → `"ajuste"` y el `.glb` sale con el largo.
4. Una categoría nueva con Largo = una línea en `categorias.json`; ningún id de asset en el código.

## 2. Ya existía

No había piezas de estas categorías con pesos (el generador de cuernos de 13.5 y los cuernos de casco son rígidos o parte
de otra pieza; no sirven al ajuste de M17). Se crea UNA muestra de cada tipo.

## 3. Diseño

1. `piece_adjust.gd`: ajuste nuevo `largo` (neutro 1). Eje = de la raíz a la media de los vértices (`axis_of`). Cada
   vértice: `p' = raíz + (d + eje·(d·eje)·(largo − 1))·tamaño + sitio`, con `d = p − raíz`. Las normales se corrigen
   (`n + (1/largo − 1)(n·eje)eje`); formas con el mismo desplazamiento; pesos, UV y colores, igual.
2. `categorias.json`: cuatro categorías con `largo [0.5, 2.0]` (**PROVISIONAL**) y `tamano [0.5, 1.6]` (el de M17).
3. `pieces_panel.gd`: nombre «Largo» en `ADJUST_NAMES`. El resto (Ajustar, Deshacer, guardar, `.glb`) es de M17 sin tocar.
4. Muestra: `assets_3d_codex/claude_piezas_crecen/generar_piezas_crecen.py` → `godot/packs/claude_piezas_crecen/`
   (cuernos, púas, placas, cristales; rígidas, 400 KB). `herramientas/categorias_piezas.py` pone su `categoria`.
5. Límite de la forma: sirve a piezas que salen de un punto y se abren en abanico o en pareja simétrica; una hilera a lo
   largo de otra dirección (placas en fila por la columna) se estiraría por el eje equivocado.
6. **No se tocan:** presets, `manifiesto.json`, formato del proyecto, `pack.json` (campo `categoria` ya existía).

## 4. Prueba

`pruebas/godot/probar_piezas_crecen.gd` (nueva) y `probar_ajuste_piezas.gd` (solo su neutro, ahora sin «largo»):
deslizadores, raíz fija (error ≤ 0,0000001 m), punta ×1,6, todo a 1 = misma malla, Deshacer/Rehacer, guardar → abrir, `.glb`.
Control negativo: sin el estiramiento en `apply` → 8 fallos.

## 5. Hecho y medido

- Largo 1,6 de cada muestra: punta a 0,204 → 0,326 m (cuernos), 0,148 → 0,236 (púas), 0,149 → 0,239 (placas),
  0,168 → 0,268 (cristales) de la raíz. `.glb`: alto de los cuernos 0,186 → 0,302 m.
- `CLAUDE_MAX_BYTES["claude_piezas_crecen"]` = 400160 (medida real). Fila en `plan_assets.md` y créditos.
- Límite `largo` [0,5; 2,0]: provisional, pendiente de aprobar.
