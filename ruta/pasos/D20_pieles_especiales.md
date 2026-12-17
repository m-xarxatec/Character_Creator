# D20 — Pieles especiales

> Ficha del 2026-12-16 (nivel: fuerte). Fila D20 del listado. Diseño mínimo del coordinador (el usuario puede
> cambiarlo). Escrita tras leer M19, M26, M74, M75, D19, `body_material.gd` (`set_style`, `set_unlit`, `standalone`,
> `is_soft`, `_parameter`, `set_skin_choice`), `piece_shader.gd` (MZ.2: pasada `glass`), `toon_soft.gdshader`,
> `toon.gdshader`, `outline.gdshader`, `glb_exporter.gd` (`compute`, `_material`), `game_merge.gd`, `preset.gd`,
> `finish_panel.gd` y las pruebas de materiales.
> Pedido del usuario (2026-12-16): las pieles translúcidas tienen que serlo de verdad (se ve a través, como el visor de
> M19) y con el nivel de transparencia regulable.

Partes: **D20a** transparencia de la piel (hecha); **D20b** «Fantasma» de serie (hecha, §8); **D20c** runas o venas
que brillan (pendiente, §8).

## 1. Objetivo y «Hecho cuando» (D20a)

**Objetivo:** que el cuerpo se pueda ver a través, con una barra «Transparencia».
**Hecho cuando:**
1. Acabado › Piel › color: barra «Transparencia» tras «Material» (0 = opaca, por defecto; hasta 0,95), en todos los
   estilos. Elegir un material de piel transparente (Cristal: 0,85) pone la barra en su valor; pasar de uno
   transparente a uno opaco la vuelve a 0; entre opacos no cambia.
2. Con > 0 se ve a través del cuerpo: la ropa, el pelo y el fondo de detrás. Ojos, iris, cejas y pestañas siguen
   opacos (son mallas aparte); la prenda base pintada y el interior de la boca, también.
3. Preset: campo opcional `transparencia_piel` (solo si > 0, sin subir VERSION, como `material_piel` de M75); lectura
   tolerante (no número → 0; fuera de rango → recortado). Va también en el `.gmolde` (el preset va dentro).
4. `.glb`: con > 0, el material «cuerpo» con `alphaMode` BLEND; con 0, el archivo idéntico (sha256). `.tres`: los
   shaders transparentes incrustados y sus pasadas.
5. Deshacer (F75) y «Restablecer acabado» (vuelve a 0).

## 2. Qué no entra

- D20b y D20c (§8).
- La «Translucidez» de SL.3 (luz que atraviesa orejas y dedos, solo en el `.tres`, D66): es otra cosa y no cambia. Por
  eso la barra nueva se llama «Transparencia».
- Piezas (ropa, pelo): ya tienen su transparencia por zona (MZ.2, M19).
- Exportar «Optimizado para juego» (M40): la piel sale opaca (su atlas solo sabe recortar, no mezclar).
- Modos de dibujo (tinta, siluetas) y el estudio de fotos: pueden quitar la prepasada; si se ve mal, otra tarea.
- Sombras del cuerpo transparente (§5.6).

## 3. Archivos

- Nuevo: `godot/addons/creador/skin_clear.gd` (núcleo: copias transparentes y pasadas).
- Núcleo: `body_material.gd` (`set_skin_clear`, `skin_clear`, reconoce las copias, `set_style`, `set_unlit`,
  `standalone`, `set_skin_choice`), `preset.gd` (campo opcional), `glb_exporter.gd` (BLEND y alfa del vértice).
- App: `finish_panel.gd` (barra, Deshacer, Restablecer), `preset_file.gd` (pasa el valor).
- Pruebas nuevas: `pruebas/godot/probar_piel_transparente.gd` (sin ventana) y `probar_piel_transparente_vista.gd`
  (con ventana). Documentos: listado, `PLAN.md`, `revision-visual.md`.

## 4. No se tocan

`toon_soft.gdshader`, `toon.gdshader`, `outline.gdshader` (las copias se hacen con reemplazos de texto, como
PieceShader), `materiales.json` (solo en D20b: «Fantasma» al final), `material_library.gd`, `Preset.VERSION`, `ProjectFile.VERSION`, malla, huesos,
renderizador, pruebas viejas y sus límites.

## 5. Diseño (una frase cada decisión)

1. **Copia transparente:** con > 0, el material del cuerpo cambia (el mismo objeto, como `set_style`) a una copia del
   shader del estilo con `blend_mix, depth_draw_opaque` y `ALPHA = 1 − t` en la piel, 1 en la prenda y en la boca; los
   parámetros siguen (Godot los guarda al cambiar de shader; la prueba lo mira). `is_soft`, `style_id`, `_parameter` y
   el grosor del contorno ven la copia como su shader de siempre.
2. **Prepasada:** un material que solo escribe profundidad (alfa 0), `PUSH` = 2 mm hacia el fondo, con
   `render_priority` −1 (antes que todo lo transparente): solo se ve la superficie de delante del cuerpo (un brazo
   delante del pecho no se suma dos veces); lo de detrás (ropa, pelo, fondo, el globo del ojo) se ve a través.
3. **Contorno:** se desvanece con la piel (alfa 1 − t, copia transparente con prioridad 1); las caras de atrás quedan
   tapadas por la prepasada, así no oscurecen el pecho: solo queda la silueta.
4. **Cadena:** material → contorno → prepasada (con unlit, material → prepasada). El orden de dibujo lo da la
   prioridad, no la cadena (comprobado: con −1, una sola mezcla; con +1, dos).
5. **`.glb`:** glTF multiplica el color base por COLOR_0, también el alfa, y hoy el alfa de COLOR_0 lleva la prenda
   (0 en la piel): por eso, con > 0, el alfa va en COLOR_0 (1 en la prenda visible y en la boca, 1 − t en la piel) y el
   `baseColorFactor` sigue con alfa 1 (si fuera en los dos, la piel quedaría (1 − t)²). La copia del `.tres` vuelve a
   sacar la prenda de ese alfa (`clear_vertex_alpha`); en el editor el alfa vale 1 y no cambia nada.
6. **Sombras:** lo transparente no proyecta sombra en Godot: con > 0 el cuerpo no da sombra (ni sobre sí mismo, ni
   sobre la ropa, ni en el suelo); la recibe igual. Ropa y pelo, como siempre.
7. **Estilo:** cambiar de estilo conserva la transparencia; los tres estilos usan las dos copias (anime y clásico).

## 6. Prueba

- `probar_piel_transparente.gd` (sin ventana, `main.gd`): copias con sus reemplazos; con 0, el material de siempre;
  0,5: copia, color de piel igual, contorno (prioridad 1, su alfa), cadena con prepasada (−1), ojos sin cambiar,
  recorte a 0,95, NaN y pieza rechazados, unlit, estilo clásico y vuelta, vuelta a 0; preset (texto igual con 0, ida y
  vuelta, tolerante); Cristal / Piedra / Metal; `.tres`; `.glb` (BLEND, alfa del vértice 0,5 y 1 releídos, «juego»
  opaco, y con 0 tras volver de > 0 el mismo sha256 que antes); Deshacer, Rehacer y Restablecer.
- `probar_piel_transparente_vista.gd` (con ventana): panel azul detrás, pecho rojizo; con 0,6 el azul del pecho sube
  más de `BLUE_SEEN` (0,25; medido 0,53), la prepasada aclara el pecho más de `PREPASS_GAIN` (0,1; medido 0,33 y 0,29)
  frente a sin ella, y volver a 0 deja la imagen igual (0 píxeles), en anime y clásico.
- Control negativo: `put` sin `link` → 2 FALLOS; `_material` sin `TRANSPARENCY_ALPHA` → «BLEND»; `ALPHA = 1.0` → «se
  ve el azul»; `link` sin prepasada → «la prepasada tapa el contorno de atrás».

## 7. Trampas

- `get_meta(clave, null)` da error si falta la meta (null no cuenta como valor por defecto): usar `has_meta`.
- La copia transparente del contorno lee la prenda con `min(COLOR.r, COLOR.a)` sin `step`: su reemplazo es otro.
- Con piel transparente, los globos de los ojos, dientes y lengua (si son mallas opacas) se ven a través de párpados
  y mejillas: es lo esperado (son de verdad lo de detrás).
- Una prenda transparente detrás del cuerpo (prioridad 0) queda tapada por la prepasada: no se ve a través de la piel.

## 8. D20b y D20c (pendientes)

- **D20b — «Fantasma» de serie (hecho).** Cristal y Metal ya existían y sirven como piel. «Fantasma», al final de
  `materiales.json` (para no mover los números guardados): color azul muy claro, transparencia 0,6, borde 0,8,
  emisión 0,2 y suavidad 0,5 (valores PROVISIONALES, los juzga el usuario). Elegirlo pone la barra en 0,6 (D20a).
  `SKIN_MATERIALS` y el rango de «skin_material» pasan a 13. El usuario aprobó (2026-12-16) cambiar
  `probar_materiales.gd` (13 de serie, 14 con la copia) y `probar_materiales_piel_nuevos.gd` (Porcelana y Piedra justo
  antes de Fantasma). Prueba: ampliada `probar_piel_transparente.gd` (último de serie, borde y emisión, pone 0,6, piel
  normal tras él → 0); control negativo: sin «transparencia» en Fantasma → 2 FALLOS.
- **D20c — Runas o venas que brillan: hecho con su ficha, `D20c_runas_venas.md`.** Esbozo original: Hace falta: tipos nuevos de `SkinPattern` (venas: un
  campo ramificado como las rayas; runas: glifos repartidos por la piel, cuenta nueva en 3D), un campo «brillo» en el
  dibujo, una capa de brillo aparte de `tattoo_layer` (si no, los tatuajes también brillarían) con su uniform en
  `toon_soft` (toca el shader del cuerpo y todas sus pruebas de imagen), la barra en el panel D19c y la emisión en el
  `.glb` (`emissive_texture`) y en el `.tres`. Necesita su propia ficha (D20c) antes de empezar.

## 9. Juicio visual

Sí: lo juzga el usuario (`revision-visual.md`, sección D20a).

## Estado

D20a y D20b hechos el 2026-12-16 (falta revisión visual). D20c hecho el 2026-12-17 (ficha propia, falta revisión visual).
