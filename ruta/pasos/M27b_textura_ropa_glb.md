# M27b — La textura de la ropa en el `.glb`

> Ficha del 2026-12-09 (nivel: medio). Fila M27b del listado (aprobada por el usuario el 2026-12-09); sigue a M27
> (`ruta/pasos/M27_texturas_ropa.md`). Escrita tras leer `material_pattern.gd`, `piece_shader.gd`, `zone_export.gd`,
> `glb_exporter.gd`, `rigid_piece.gd`, `character_baker.gd`, `garment_texture.gd`, D66 y las UV de los packs.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** el dibujo de M27 (trama, rayado, escamas) viaja en el `.glb` horneado en la textura de color de la pieza.
**Hecho cuando:**
1. Una pieza con UV y alguna zona con textura sale con una imagen (`baseColorTexture`) en todas sus superficies (zonas).
2. En esa imagen, cada píxel es el tono que da el shader del editor en ese punto (mismo dibujo, tamaño y fuerza),
   comprobado por número: CPU = GPU y píxel = tono de su centro.
3. Sin UV, sin textura o sin ningún píxel con dibujo: el archivo sale como antes, sin fallar.
4. Medido cuánto sube el `.glb`.

## 2. Qué no entra (PARADA)

- **UV nuevas** para los generadores o al exportar: no. Idea apuntada en el listado (M27c).
- La piel (M75), presets, `manifiesto.json`, formato del proyecto, malla base, huesos y generadores: no se tocan.
- Mapas de normales o de rugosidad: el editor solo oscurece el color, así que solo va color.

## 3. Archivos

- Nuevo: `godot/addons/creador/pattern_bake.gd` (leer la textura del material y hornear la imagen).
- Tocados: `material_pattern.gd` (la misma cuenta en la CPU; `mt_hash` con enteros), `glb_exporter.gd` (leer en
  `start`, arrays en `after_bake`, hornear en `compute`, poner la imagen en `finish`).
- Prueba nueva: `pruebas/godot/probar_textura_ropa_glb.gd`. Se repasan `probar_texturas_ropa`, `probar_exportar_zonas`,
  `probar_textura_pieza` y `probar_exportar`.
- Documentos: listado (M27b y la idea M27c), `PLAN.md`, `revision-visual.md`.

## 4. Diseño

- **Qué hay en las UV (medido):** casi todas las prendas de los packs `claude_*` tienen UV, no solo los 9 generadores
  que las escriben (los demás usan su código): una proyección de cilindro (u = ángulo, v = altura en metros, se repite
  cada metro). Sin UV: escudos y objetos. Las de MakeHuman y las derivadas del cuerpo traen UV de verdad.
- **Dónde va (D66):** el tono multiplica el color, así que va en la textura de color: el color de la zona sigue en
  `baseColorFactor` y la imagen lleva el tono en sRGB (glTF lo pasa a lineal y multiplica, como el shader). Con textura
  propia (`base_tex`), su color × el tono, con su alfa.
- **Mismos números:** `MaterialPattern.value/triplanar/tone` son la cuenta del shader en GDScript. El ruido del rayado
  (`mt_hash`) pasa de `sin` a enteros: con `sin` la GPU y la CPU dan números distintos. El rayado se ve igual de tipo.
- **Posición:** la de la malla del `.glb` (pose de exportación), que es la que ve el shader con el personaje en esa
  pose. En un accesorio rígido, su malla de siempre (la del editor), para que el dibujo no gire con el hueso.
- **Horneado** (`PatternBake`, en el hilo de `compute`): cada píxel de cada triángulo, con su posición y normal
  interpoladas y el tono de su zona; píxel módulo el tamaño (las UV se repiten); `SIZE` = 1024 (~1 mm por píxel en el
  cilindro); se alargan 4 píxeles sobre lo vacío. Una sola imagen por pieza para todas sus zonas.
- **UV que se pisan:** dos superficies en el mismo píxel → gana la que está más de `MARGIN` más lejos del eje vertical
  de la pieza (la cara de fuera sobre el forro); si no, la primera (dos zapatos: uno entero). Los triángulos de la
  costura del cilindro (UV `STRETCH` veces más estiradas que la mediana) no se pintan: el visor los estira igualmente.
- **Límite sabido:** donde las UV se pisan, esa superficie muestra el dibujo de la otra (mismo tipo, otra fase o la zona
  de fuera). Medido en vértices: falda 98 %, body con arnés 87 %, casco felino 71 %, botas futuristas 59 %.

## 5. Prueba (`probar_textura_ropa_glb.gd`)

- Sin ventana: cuadrados con UV conocidas (las 3 texturas, normal inclinada): cada píxel = tono de su centro; dos
  superficies en el mismo píxel → la de fuera, en cualquier orden; zona sin textura → sin imagen; costura sin pintar;
  sin UV → nada; textura propia × tono con su alfa; `read` con y sin textura.
- Con el programa: body con arnés (UV sin solapes) con trama y rayado y escudo redondo (sin UV) con rayado; se exporta,
  se vuelve a leer: el escudo sin imagen, todas las zonas del body con la imagen, el píxel de la UV de cada vértice =
  tono en su posición. Mide tiempo y bytes.
- Con ventana (`--ventana`): el cuadrado unlit de M27 en blanco: cada píxel de la pantalla = tono de la CPU.
- Control negativo: sin `linear_to_srgb` en `_to_image` → fallan los cuadrados; `DEPTH` 0,5 → falla GPU = CPU.

## 6. Juicio visual

Lo juzga el responsable (`revision-visual.md`, sección M27b).
