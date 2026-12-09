# M24b — Resto del maquillaje de cara

> Ficha del 2026-12-09 (nivel: fuerte). Fila M24 del listado, segunda mitad (la primera: M24a). Investigación:
> `ruta/investigacion_maquillaje.md`. Escrita tras leer `face_paint.gd` (marco, trazos, paint), `skin_paint.gd`
> (skin_image, _paint_blush, tint_of), `toon_soft.gdshader` (tint_of, paint_cover, fragment), `body_material.gd`
> (SOFT_DEFAULTS, SKIN, SKIN_START, WHOLE_SKIN, EXTRA_COLORS, KEEP_ON_SWITCH, set_skin), `glb_exporter.gd` (paint),
> `preset.gd` (OPTIONAL_COLORS), `preset_file.gd` (COLORS), `finish_panel.gd` (SECTIONS, NAMED, F75) y la ficha M24a.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** base, contorno e iluminador, y formas de rubor y de labios, sobre la piel anime (toon_soft y SkinPaint),
con variedad y sin perder la armonía: los colores salen del tono de la piel (salvo el iluminador elegido).
**Hecho cuando:**
1. En Acabado, sección «Maquillaje de cara» (tras «Maquillaje de ojos»): Base, Tono de base, Contorno y su forma (4),
   Iluminador, su forma (4), Iluminador elegido y su color, Forma del rubor (6) y Forma de labios (4).
2. Todo a 0 (de serie) deja la piel idéntica a la de antes.
3. Contorno, iluminador y formas de rubor solo en la cara, nunca en la abertura del ojo; contorno e iluminador, nunca en
   los labios. Una forma de rubor distinta de «Natural» cambia solo la cara: el rubor del cuerpo sigue igual.
4. Se ve en el editor, sale pintado en el `.glb` (D66: es color) y viaja en el `.tres`.
5. Se guarda y se abre con el preset y el `.gmolde` sin cambiar el formato; entra en Deshacer (F75).

## 2. Qué ya está y qué no entra

- **Ya está:** rubor, labios, pecas, sombra de ojos, delineado (PO.1, PO.2, M4), brillos de cara (SL.3) y pintura
  facial (M24a: el marco de la cara `paint_frame`). Deshacer del panel (F75: `_finish_state` lee toda la piel y los
  colores de `pick_buttons`: lo nuevo entra solo).
- **No entra:** brillo del iluminador (es luz: ya lo hace «Brillos de cara», SL.3, y no viaja en el `.glb`, D66);
  estilo clásico; presets de serie y manifiesto (los aprueba el usuario: ver §6).

## 3. Archivos

- Nuevo: `godot/addons/creador/face_makeup.gd` (nombres, trazos de las formas, cobertura por capa y forma de labios).
- Tocados: `toon_soft.gdshader`, `body_material.gd`, `skin_paint.gd`, `glb_exporter.gd`, `preset.gd` (núcleo);
  `godot/app/preset_file.gd`, `godot/app/finish_panel.gd` (interfaz).
- Prueba nueva: `pruebas/godot/probar_maquillaje_cara.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- Con OK del usuario (§6): los 3 presets de serie y sus sha256 en `manifiesto.json`.
- No se tocan: formato del preset y del `.gmolde`, malla, huesos,
  `probar_material.gd`, `probar_brillo_translucidez.gd`, ficha F74.

## 4. Diseño

1. **Marco:** el de M24a (`paint_frame`): unidades de la cara, ojo en (1, 0), labios en (0, 2,13) (medido: de ±0,39
   de ancho y de 1,78 a 2,48 de alto), cara hasta |x| ≈ 3 (A de piel.png con borde suave de unas 0,6 unidades).
2. **Capas por trazos** (`FaceMakeup.strokes(rubor, contorno, iluminador)`): trazos `[a, b, r0, r1, difuminado]` del
   lado izquierdo (x ≥ 0), siempre en espejo; capa 0 rubor (solo si su forma no es «Natural»), 1 contorno, 2
   iluminador. Al shader en `makeup_strokes` (`vec4[32]`: `[a, b]`, `[r0, r1, difuminado, capa]`), lo pone `set_skin`
   al cambiar una forma o la cantidad de contorno o iluminador. Cobertura de cada capa: el máximo de
   `1 − smoothstep(−dif, dif, distancia)`, × fuera de la abertura del ojo (la misma elipse que M24a).
3. **Formas:** rubor «Natural» (el mapa R de siempre), «Redondo», «Hacia la sien», «Bajo los ojos», «Nariz y mejillas»,
   «Rayitas»; contorno «Pómulos», «Pómulos y sienes», «Nariz y pómulos», «Completo» (+ mandíbula y frente);
   iluminador «Pómulos», «Pómulos y nariz», «Zona T», «Completo» (+ arco del labio y bajo la ceja); labios «Natural»
   (B), «Degradado» (centro intenso), «Centro» (pequeños) y «Marcados» (borde lleno y nítido).
4. **Color** (en lineal, antes del rubor, en la cara: `1 − smoothstep(0,3, 0,7, A)`): base =
   `tint_of(color, 0,07, 5°, 1 − 0,25·tono, 1)`, con tono > 0 hacia el blanco (×0,2·tono) y < 0 más oscura
   (×(1 + 0,4·tono)); contorno = `tint_of(color, 0,05, 10°, 1,15, 0,78)`; iluminador =
   `mix(tint_of(color, 0,11, 8°, 0,6, 1), blanco, 0,45)`, hacia `glow_color` según `glow_pick`. Contorno e iluminador
   × (1 − labios). El rubor con forma: `mix(R, capa 0, cara)`; los labios con forma: `FaceMakeup.lips_mask`. El brillo
   de labios sigue en B.
5. **Claves nuevas** en `SKIN` (entre `liner_thickness` y `paint_design`, el orden de las barras): `base_amount` 0–1,
   `base_tone` −1–1, `contour_amount` 0–1, `contour_shape` 0–3, `glow_amount` 0–1, `glow_shape` 0–3, `glow_pick` 0–1,
   `blush_shape` 0–5, `lips_shape` 0–3; todas a 0 de serie. Las formas, de uno en uno (`WHOLE_SKIN`). Color
   `glow_color` (1,0, 0,88, 0,74) en `EXTRA_COLORS`, en los colores opcionales y en `KEEP_ON_SWITCH` con
   `makeup_strokes`.
6. **`.glb`:** `SkinPaint._paint_blush` (por píxel de piel.png) pone base, contorno e iluminador antes del rubor y usa
   las formas; se llama también si solo hay maquillaje de cara. El exportador pasa `glow_color`.
7. **Interfaz:** sección «Maquillaje de cara» en `SECTIONS`; las formas muestran su nombre (`NAMED`).

## 5. Prueba (`probar_maquillaje_cara.gd`; CPU sin ventana, shader con ventana)

- Todo a 0: idéntico a sin las claves nuevas. Base: solo cara; tono +1 más clara que −1. Contorno: cada forma oscurece,
  distinta, solo en la cara, sin ojo ni labios. Iluminador: igual, aclarando; «elegido» se acerca al color. Rubor con
  forma: cada una distinta, fuera de la cara igual. Labios: cada forma distinta, solo en los labios; «Centro» deja
  limpias las comisuras. Piel clara y oscura.
- Guardar y abrir (Preset), exportar (`.glb` más oscuro con contorno; `.tres` con los trazos). Vista: cada control
  cambia la cara; todo a 0 vuelve a la imagen de antes; formas simétricas en las dos mitades.
- Control negativo: sin `* off_lips` en el contorno → «sin labios»; sin el espejo → «vista: las dos mitades».

## 6. Presets (para el usuario)

`probar_presets` exige que los 3 presets de serie, al guardarse, den el mismo texto: hay que añadirles las 9 claves
nuevas en «piel» (todas a 0) y `glow_color` [1.0, 0.88, 0.74] en «colores», y poner sus sha256 en el manifiesto. Hecho
con su OK (2026-12-09).

## 7. Trampas

- `probar_acabado` exige una barra por clave de `SKIN`, en el mismo orden que `SKIN`.
- `makeup_strokes` va en `SOFT_DEFAULTS` (vacío) para que `standalone` lo copie al `.tres`.
- Los trazos están todos en x ≥ 0: la caja de la CPU usa |x|.
- GPU en float y CPU en double: comparar con tolerancia.

## 8. Juicio visual

Con piel clara y oscura, cada forma en el editor y en el `.glb`: ¿variedad?, ¿armonía?, ¿base sin corte en el cuello?
Lo juzga el responsable.
