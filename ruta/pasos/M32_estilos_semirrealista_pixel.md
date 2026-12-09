# M32 — Estilos semirrealista y pixel art

> Ficha del 2026-12-09 (nivel: medio). Fila M32 del listado. Escrita tras leer `style_library.gd`, `estilos/*.json`,
> `toon_soft.gdshader` (`light()`: `softness`), `body_material.gd` (`FINISH`, `SKIN`, `KEEP_ON_SWITCH`),
> `draw_modes.gd`, `studio_photo.gd`, `app/studio_view.gd`, `app/studio_panel.gd` (lista «Dibujo»), `app/body_view.gd`
> (espejo, fondo), `app/finish_panel.gd` (lista «Estilo», `set_style` con `_edit`), `preset.gd` (`"estilo"` por nombre),
> `probar_estilos.gd`, `probar_toon_soft.gd`, `probar_foto_estudio.gd` y `probar_deshacer_acabado.gd`. D66, D71.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** un estilo «Semirrealista» elegible en Acabado y un dibujo «Pixel art» para las imágenes del estudio.
**Hecho cuando:** `semirrealista` sale en la lista «Estilo» detrás de Anime y Clásico, tiene menos bandas que el
anime (medido en una esfera), se exporta como los otros y entra en Deshacer; «Pixel art» sale en la lista «Dibujo»
del estudio, pixela la vista y el PNG (bloques iguales, paleta corta) y el `.glb` y el `.tres` salen iguales byte a byte.

## 2. Diseño (una frase cada decisión)

1. **Semirrealista = un archivo** `estilos/semirrealista.json` (M8): sombreado `toon_soft` (así la sección Piel, el
   maquillaje, la pintura, los tatuajes, la piel mojada y los materiales de piel valen igual y el `.glb` lleva lo
   pintado, D66), `softness` 0,5 (el tope de `FINISH`: paso de luz a sombra ancho y continuo), `threshold` 0,
   sombra menos fuerte, rim y brillo más suaves, contorno 0,6 px (más fino en cara y manos), sombra proyectada.
   `orden` 3: no mueve a los otros. El preset y el proyecto guardan el estilo por **nombre** (D71): nada cambia.
2. **Pixel art = un modo de dibujo** del estudio (`DrawModes.MODES["pixel"]`): sale solo en la lista «Dibujo» de M13
   (sin interfaz nueva); deja los materiales del estilo como «Normal» (`DrawModes.KEEP_STYLE`) y el resplandor.
3. **Pixelar** (núcleo, `StudioPhoto`): bloques de `PIXEL_BLOCK` = 4 px de la vista (× escala en la foto a 2× y 4×
   y en la hoja de giro) con el color del centro del bloque, `PIXEL_LEVELS` = 6 niveles por canal (216 colores) y
   alfa 0 o 1 (borde nítido). `pixelate(imagen, bloque, niveles)` para el PNG; `pixel_material()` (shader `canvas_item`)
   para la vista, con la misma cuenta.
4. **Vista:** `studio_view.gd` pone encima de la vista un `TextureRect` con la textura de la vista y ese material
   (filtro nearest, sin ratón, volteado si el espejo está puesto) y oculta el dibujo propio de la vista
   (`self_modulate.a = 0`; el fondo y la otra capa son hijos y se ven). Al cambiar de modo o salir, se quita.
5. **Arreglo de M8 (encontrado al probar):** `StyleLibrary.read` mezclaba `material` sin sobrescribir
   (`merged(material)`), así que el acabado de partida (`softness`, rim) era siempre el del shader y no el del archivo;
   pasa a `merged(material, true)`. Anime y clásico no cambian (sus valores son los del shader).
6. **No toca lo exportado:** el estudio dibuja una copia horneada; el `.glb` y el `.tres` salen de la malla viva.

## 3. Archivos

- Nuevos: `godot/addons/creador/estilos/semirrealista.json`, `pruebas/godot/probar_semirrealista_pixel.gd`.
- Cambian: `godot/addons/creador/style_library.gd` (una línea: el arreglo del punto 5), `godot/addons/creador/draw_modes.gd` (`MODES` y `KEEP_STYLE`), `godot/addons/creador/studio_photo.gd`
  (`pixelate`, `pixel_material`), `godot/app/studio_view.gd` (capa de píxeles, PNG y hoja pixelados, resplandor),
  `pruebas/godot/probar_estilos.gd` (la lista de serie pasa a anime, clásico y semirrealista: un estilo nuevo de serie).
- No se tocan: shaders del personaje, presets, manifiesto, formato del preset y del `.gmolde`,
  malla, huesos, `finish_panel.gd`, `studio_panel.gd`, límites de pruebas existentes.

## 4. Prueba (`probar_semirrealista_pixel.gd`, con ventana)

- Semirrealista: se lee sin error, `toon_soft`, `softness` > la del anime, contorno < el del anime.
- Bandas (esfera con luz de lado, fila central): ancho de la transición luz-sombra (px entre el 10 y el 90 %) mayor
  que el del anime y salto máximo entre píxeles vecinos menor.
- Exporta: con semirrealista el `.glb` sale (OK) y el `.tres` lleva `softness` 0,5.
- Deshacer: `finish_panel.set_style("semirrealista")`, deshacer y rehacer.
- Pixel art: `pixelate` deja el tamaño, cada bloque de un color, ≤ 216 colores y alfa 0 o 255; en el estudio, el PNG
  en «Pixel art» cumple lo mismo y tiene menos colores que en «Normal»; la capa sale y se va con «Normal».
- `.glb` y `.tres` antes y con «Pixel art» puesto: iguales byte a byte.
- `.tres`: los id de `sub_resource` se comparan por su orden (Godot los sortea en cada guardado, también sin estudio).
- Control negativo: semirrealista con `softness` 0 → falla «menos bandas»; `pixelate` sin cuantizar → falla
  «paleta»; el modo pixel poniendo otro estilo a la malla viva → fallan «.glb igual» y «.tres igual».
- Además: `probar_estilos`, `probar_deshacer_acabado`, `probar_foto_estudio`.

## 5. Juicio visual

Semirrealista en Acabado (cuerpo, cara, maquillaje) y «Pixel art» en el estudio (vista y PNG).
