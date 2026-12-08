# M25 — Piel con sudor o mojada

> Ficha del 2026-12-08 (nivel: fuerte). Fila M25 del listado. Escrita tras leer `toon_soft.gdshader` (light, bloque
> común, fragment, freckle_region), `body_material.gd` (SKIN, SKIN_START, SOFT_DEFAULTS, WHOLE_SKIN, _used_skin_maps),
> `finish_panel.gd` (SECTIONS, NAMED), `glb_exporter.gd` (paint), `preset.gd` (piel) y la ficha M24a.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** piel que parece sudada o mojada, con brillos limpios y suaves de estilo anime (no realismo).
**Hecho cuando:**
1. En Acabado hay «Mojado» (0 a 1; 0 = como hoy) y «Tipo» (Sudor o Mojada).
2. Sudor: brillos solo en cara (frente, nariz, mejillas), cuello, hombros, pecho y, menos, espalda y brazos; nada en
   manos ni piernas. Mojada: brillos en toda la piel y la piel un poco más oscura.
3. Con «Mojado» a 0, la imagen es idéntica a la de antes.
4. Se guarda y se abre con el preset y el `.gmolde`; viaja en el `.tres`; el `.glb` no cambia (D66).

## 2. Qué ya está y qué no entra

- **Ya está:** brillo suave de piel (`gloss_strength`, lóbulo estrecho), brillos de cara (`face_shine`, lóbulo ancho),
  brillo de labios (`lips_gloss`) y el mapa de regiones (`regiones.png`, pecas por zona, PO.2).
- **No entra:** gotas dibujadas, texturas de terceros, el estilo clásico, el `.glb`, Deshacer de Acabado (F75).

## 3. Archivos

- Tocados: `toon_soft.gdshader`, `body_material.gd` (núcleo); `godot/app/finish_panel.gd` (interfaz).
- Presets de serie (`anime`, `femenino`, `masculino`) y `manifiesto.json`: solo añadir las 2 claves a 0 en «piel» y
  los sha256 (aprobado, como en M24a).
- Prueba nueva: `pruebas/godot/probar_piel_mojada.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: `eye_layers.gdshader` ni el bloque común de `toon_soft` (lo vigila `probar_base_ojo`), `skin_paint.gd`,
  `glb_exporter.gd`, `preset.gd`, formato y versión del preset, malla, huesos, renderizador.

## 4. Diseño

1. **Claves nuevas** en `SKIN` (tras `paint_side`, antes de `shade_pick`): `wet_amount` 0–1 (0) y `wet_mode` 0–1
   (0 = sudor, 1 = mojada; en `WHOLE_SKIN`, barra de uno en uno). En `SKIN_START` y `SOFT_DEFAULTS`, a 0.
2. **Máscara** (`wet_cover` en el shader): `wet_amount` × zona × piel (sin prenda) × fuera de la boca (`COLOR.g`).
   Zona: mojada, 1 en todo; sudor, por región de `regiones.png` (id 0 a 9): 0, cara 1, nariz y mejillas 1, cuello 1,
   hombros 1, pecho 1, espalda 0,5, brazos 0,6, manos 0, piernas 0. Sin mapa (otra especie), id 0: sudor no brilla.
3. **Brillo** sin tocar `light()` (bloque común): en `fragment`, `lips_shine += máscara × WET_SHINE` (1,2; el lóbulo
   del brillo de piel). Solo donde da la luz. (Probado también el lóbulo ancho de `face_spot`: aclaraba casi toda la
   cara de frente, 93 % de la imagen; se quitó.)
4. **Mojada, más oscura:** `color *= 1 − WET_DARK × máscara` (0,12), antes de `floor_dark`.
5. **Con 0:** todo va dentro de `if (wet_amount > 0.0)`: la imagen no cambia.
6. **`.tres`:** `_used_skin_maps` copia `skin_regions` también si `wet_amount > 0` y es sudor.
7. **Interfaz:** sección «Piel mojada» en `SECTIONS` (Mojado, Tipo); Tipo muestra «Sudor» o «Mojada» (`NAMED`).

## 5. Prueba (`probar_piel_mojada.gd`; con ventana)

- Claves y rangos; `wet_mode` en `WHOLE_SKIN`; el panel tiene sus barras y el nombre del tipo.
- Vista, piel clara y oscura: sudor cambia la cara y no la mano; mojada cambia la mano y la oscurece; volver a 0 deja
  la imagen igual que antes.
- Guardar y abrir (Preset): vuelven los dos valores. Exportar: la textura del `.glb` es idéntica con y sin mojado;
  el `.tres` lleva `wet_amount`, `wet_mode` y las regiones.
- Control negativo: sin la zona del sudor (todo a 1) → falla «no toca la mano»; sin el oscurecido → falla «más oscura».

## 6. Trampas

- `probar_acabado` exige una barra por clave de `SKIN`, en su mismo orden.
- `lips_shine` es un varying del bloque común: se suma en `fragment`, no se renombra.

## 7. Juicio visual

Con piel clara y oscura, sudor y mojada a varios valores, de frente y de lado: ¿brillos limpios, tipo anime, en las
zonas correctas? Lo juzga el responsable.
