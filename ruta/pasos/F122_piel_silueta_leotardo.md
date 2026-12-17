# F122 — Píxeles de piel en la silueta del leotardo

> Ficha del 2026-12-17 (nivel: simple). Fila F122 del listado; visto en D8 (§2.3): quedan 17 px sueltos de la línea del
> cuerpo, color piel, en la silueta del leotardo. D8 ya notó que las prendas con máscara de piel (`oculta`) no lo tienen:
> la máscara descarta esa línea. El leotardo (`claude_leotardos`) no tiene máscara (ninguna prenda `claude_*` la tiene).
> El usuario pidió hacerla el 2026-12-17.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la línea del cuerpo no asome, color piel, por la silueta del leotardo.
**Hecho cuando:** el leotardo lleva su máscara de piel oculta, hecha con `blender/ocultar_piel.py` (la de todas las
prendas, sin cambiar el script), y «piel en la línea» del leotardo en `probar_contorno_ropa_pegada` baja de 17.

## 2. Archivos

- `godot/packs/claude_leotardos/`: `leotardo_negro_oculta.png` y su `.import` (los escribe `ocultar_piel.py`) y el campo
  `"oculta"` en `pack.json`, puesto a mano (el script no reescribe este `pack.json`: no tiene el formato de `write_json`).
- `assets_3d_codex/claude_leotardo/generar_leotardo.py`: solo una nota en la cabecera (regenerarlo quita el campo).
- `pruebas/godot/probar_contorno_ropa_pegada.gd`: la medida del leotardo pasa a comprobación.
- Listado (F122), `PLAN.md`, `revision-visual.md`.

## 3. Diseño (una frase cada decisión)

1. **Máscara de serie:** `ocultar_piel.py` con su banda de siempre (`HIDE_HEM` 4 cm sin ocultar junto a la piel
   descubierta), para que no se abra un hueco entre tela y piel al posar o con otros cuerpos.
2. **No se adelanta más la línea** (D8 §2.3: pintaría sobre brazos y manos).
3. **Efecto de más:** con «Borrar la piel tapada» (desactivada por defecto) el `.glb` también quita la piel bajo el
   leotardo, como con las prendas de MakeHuman.

## 4. Prueba

`probar_contorno_ropa_pegada.gd` (con ventana): «piel en la línea, leotardo (anime)» ≤ `SKIN_IN_LINE_LEOTARD`
(`# PROVISIONAL`). Que detecta el fallo: quitar «oculta» del `pack.json` → falla (vuelve a 17). Además: `probar_packs`,
`probar_piel_tapada`, `probar_transparente_sin_ocultar`, `probar_piezas`.

## 5. Riesgos

- Si con la máscara la piel se ve por algún hueco del leotardo, decirlo (la banda de 4 cm lo evita en las prendas de
  MakeHuman).

## 6. Juicio visual

En el editor, el leotardo puesto, de lado y de tres cuartos, en anime y clásico: ¿quedan puntos color piel en su
silueta? ¿Se ve piel por algún hueco al posar o con cuerpos extremos?

## 7. Hecho (2026-12-17)

`ocultar_piel.py`: tapada 1463, oculta 1137 (77,7 %), banda 326, png 53 kB. «Piel en la línea» del leotardo 17 → 9.
Probado aparte con `HIDE_HEM` 1 cm (copia del script, sin tocarlo): 2 px; no se usa (riesgo de hueco en el borde), queda
como decisión del usuario en `revision-visual.md`. Sin «oculta» en `pack.json`, la prueba da 1 FALLO.
