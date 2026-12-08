# M24a — Pintura facial

> Ficha del 2026-12-08 (nivel: fuerte). Fila M24 del listado, partida en M24a (esta) y M24b. Investigación:
> `ruta/investigacion_maquillaje.md`. Escrita tras leer `skin_paint.gd`, `body_material.gd` (SKIN, SOFT_DEFAULTS,
> set_skin, set_skin_maps, standalone), `toon_soft.gdshader` (fragment), `glb_exporter.gd` (paint), `preset.gd`
> (colores opcionales), `preset_file.gd`, `finish_panel.gd` (SECTIONS) y la ficha M4.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** un surtido de diseños de pintura facial, generados por código, sobre el maquillaje que ya hay (anime).
**Hecho cuando:**
1. Hay 12 diseños (más «Ninguno»), cada uno con color, intensidad, grosor, difuminado, variante y lado.
2. Se ven en el editor (toon_soft), salen pintados en el `.glb` (D66) y viajan en el `.tres`.
3. No pintan fuera de la cara, ni en los labios, ni en la abertura del ojo.
4. Se guardan y se abren con el preset y el `.gmolde` sin cambiar el formato; «Ninguno» deja la piel como antes.

## 2. Qué ya está y qué no entra

- **Ya está:** rubor, labios, pecas por zona, sombra de ojos y delineado (PO.1, PO.2, M4); su guardado (claves de
  `BodyMaterial.SKIN` en «piel» y colores opcionales en «colores»: añadir claves no cambia la versión, como PO.2 y F26).
- **No entra (M24b):** base, contorno e iluminador; formas de labios y de rubor. Tatuajes (D1, PO.3) aparte.
- **No entra:** Deshacer del panel Acabado (no existe: tiene «Restablecer acabado»); el estilo clásico (el maquillaje es
  solo de toon_soft, como el resto de la piel).

## 3. Archivos

- Nuevo: `godot/addons/creador/face_paint.gd` (diseños, marco de la cara y pintado en CPU).
- Tocados: `toon_soft.gdshader`, `body_material.gd`, `skin_paint.gd`, `glb_exporter.gd`, `preset.gd` (núcleo);
  `godot/app/preset_file.gd`, `godot/app/finish_panel.gd` (interfaz).
- Prueba nueva: `pruebas/godot/probar_pintura_cara.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: presets de serie, formato del preset y del `.gmolde` (versión), `datos/`, Blender, malla, huesos,
  renderizador.

## 4. Diseño

1. **Marco de la cara** (`FacePaint.frame`): de `maquillaje.png`, los dos ojos (R partida por su eje principal) y
   hacia dónde baja la cara (centro de G, bajo el ojo). `Vector4(centro.x, centro.y, abajo.x, abajo.y)` en UV; el
   largo de «abajo» = media distancia entre ojos (la unidad). Izquierda del personaje = (abajo.y, −abajo.x) (UV sin
   espejo). `set_skin_maps` lo pone en `paint_frame` (en caché por textura; `KEEP_ON_SWITCH`).
2. **Diseños** (`FacePaint.strokes(diseño, variante)`): trazos `[a, b, r0, r1]` del lado izquierdo, en unidades de la
   cara (ojo en (1, 0), boca en (0, 2,1)); grosor que pasa de r0 a r1 (punta afilada, como el pincel). Variante 0: el
   diseño tal cual; 1–9: semilla fija que gira, escala y mueve un poco (lo que está en x = 0 se queda en el eje).
   Llegan al shader en `paint_strokes` (`vec4[32]`, dos por trazo) cuando cambia diseño o variante (`set_skin`).
3. **Cobertura** (shader y CPU, misma fórmula): distancia al trazo (y a su espejo, según el lado) − radio × grosor;
   borde `smoothstep(±mix(0,03, 0,3, difuminado))`; × fuera de la elipse del ojo (0,55 × 0,25, transición hasta
   1,2); × (1 − labios, B de piel.png); × cara (A de piel.png < 0,5); × intensidad. Se mezcla en lineal con
   `paint_color`, después de la sombra de ojos y antes de la boca.
4. **Claves nuevas** en `SKIN` (entre `liner_thickness` y `shade_pick`): `paint_design` 0–12, `paint_variant` 0–9,
   `paint_side` 0–2 (los dos, solo izquierdo, solo derecho), `paint_amount` 0–1 (0,85), `paint_width` 0,5–2,5 (1:
   cae en un paso de la barra), `paint_soft` 0–1 (0,15). Diseño, variante y lado: barras de uno en uno; el núcleo usa
   el entero más cercano (`FacePaint.whole` = `floor(x + 0,5)` del shader) y guarda el valor tal cual (SL.5). Color `paint_color` en `EXTRA_COLORS` y en los colores opcionales.
5. **`.glb`:** `SkinPaint.skin_image` llama a `FacePaint.paint` (por trazo, solo su caja de píxeles). El exportador
   pasa `paint_color` y `paint_frame`.
6. **Interfaz:** sección «Pintura facial» en `SECTIONS` (barras y color); diseño y lado muestran su nombre al lado.

## 5. Prueba (`probar_pintura_cara.gd`; CPU sin ventana, shader con ventana)

- Marco: ojos a ±1 de los picos de R; «abajo» hacia los labios; izquierda del personaje = +X de la malla.
- Cada diseño: pinta píxeles; ninguno fuera de la cara, en los labios ni en la abertura del ojo; los 12, distintos;
  variante 3 ≠ variante 0; la misma variante, idéntica. Lado izquierdo: nada a la derecha. Piel clara y oscura: el
  pico pintado es el color elegido (± tolerancia). «Ninguno» o intensidad 0: idéntico a sin pintura.
- Guardar y abrir (Preset), quitar el diseño (vuelve igual), exportar: el `.glb` lleva la pintura y el `.tres` los
  trazos. Shader: cada diseño cambia la cara; «Ninguno» vuelve a la imagen de antes; solo izquierdo pinta la mitad
  izquierda del personaje (derecha de la pantalla).
- Control negativo: quitar la máscara de labios o el espejo → FALLO.

## 6. Trampas

- `probar_acabado` exige una barra por clave de `SKIN`, en el mismo orden que `SKIN`.
- `paint_strokes` es un arreglo: va en `SOFT_DEFAULTS` (vacío) para que `standalone` lo copie al `.tres`.
- GPU en float y CPU en double: comparar con tolerancia, no byte a byte.

## 7. Juicio visual

Con piel clara y oscura, cada diseño en el editor y en el `.glb`: ¿hay variedad?, ¿armonioso?, ¿limpio en ojos y
labios? Lo juzga el responsable.
