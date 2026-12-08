# M13 — Foto del estudio: lente, ortográfica, alta resolución, hoja de giro y modos de dibujo

> Ficha del 2026-12-08 (nivel: fuerte). Fila M13 del listado. Sigue a M11 (`M11_estudio_poses.md`) y M12. Escrita tras
> leer `app/studio_view.gd`, `app/studio_panel.gd`, `app/orbit_camera.gd`, `app/body_view.gd` (vista, cámara, luz,
> resplandor), `outline.gdshader` (grosor en píxeles), `toon_soft.gdshader` (`unlit`, `hide_mask`),
> `body_material.gd` (`set_unlit`) y `probar_estudio_pestana.gd`.

## 1. Objetivo y «Hecho cuando»

Dentro de la pestaña **Estudio** (sin cambiar las demás): lente (24–135 mm equivalentes) y vista ortográfica; «Guardar
imagen» a 1×, 2× o 4×; «Guardar hoja de giro» (frente, ¾, lado y espalda en un PNG transparente); y modos de dibujo
(normal, silueta, contorno, color plano, facetado, maniquí de cajas, normales y profundidad) en la vista y en el PNG.
Todo con controles que valen con el dedo y con el renderizador Mobile. Hecho cuando la prueba nueva pasa (también con
`--rendering-method mobile`) y siguen en verde `probar_estudio` (×3, < 1000 ms), `probar_estudio_hilo`,
`probar_estudio_pestana`, `probar_poses_estudio`, `probar_estilos`, `probar_ventana` y la autoprueba.

## 2. Diseño (una frase cada decisión)

1. **Lente:** milímetros de una cámara de 35 mm: campo vertical = 2·atan(12 / mm) (35° de ahora ≈ 38 mm); al cambiarla
   se reencuadra (`frame_character` + `snap`). Con teleobjetivo la cámara se aleja más de 8 m: `OrbitCamera.max_distance`
   (variable nueva, por defecto `MAX_DISTANCE`; el estudio la sube a 40 m y la devuelve al salir).
2. **Ortográfica:** `Camera3D.PROJECTION_ORTHOGONAL` con `size` = 2·distancia·tan(campo/2) en `OrbitCamera._place`: se
   ve igual de grande que en perspectiva y la rueda sigue acercando; alejar la cámara sin tocar `size` no cambia el
   tamaño. Al salir del estudio, la cámara vuelve a perspectiva y a su campo de antes.
3. **Alta resolución:** 1× lee la textura de la vista (como M11); 2× y 4× dibujan en un `SubViewport` aparte, del
   tamaño de la vista × escala, con el mismo mundo, cámara y ajustes, fondo transparente. Tope `MAX_SIDE` = 4096 px
   por lado (límite común de texturas en móviles) y `MAX_PIXELS` = 4096 × 2048 en total (medido: 4096² pedía 728 MB de
   vídeo con Forward+; 4096 × 2048, 339 MB): si se pasa, se baja la escala y el panel lo dice. El contorno (en
   píxeles) se multiplica por la escala mientras dura la foto, para que se vea igual.
4. **Hoja de giro:** siempre ortográfica, a la altura del personaje y con la misma escala en todas las vistas; se gira
   el personaje (no la cámara) para que la luz le dé igual en las cuatro. Cada vista en un cuadrado de lado
   min(alto de la vista × escala, √(MAX_PIXELS / 4)); se recortan todas al mismo rectángulo con algo (unión de lo opaco) y se
   ponen en fila con `SHEET_GAP` px transparentes entre ellas.
5. **Modos de dibujo** (`draw_modes.gd`, núcleo): cada malla del horneado guarda su material y visibilidad y se
   devuelven al volver a «Normal». Silueta = un color sin luz; contorno = blanco sin luz + el contorno de la malla en
   negro; color plano = el material de la malla con `unlit` (sin luces ni contorno); facetado = arcilla gris con
   normales planas (`dFdx`/`dFdy`, sin brillo); maniquí de cajas = mallas ocultas y una caja por hueso del cuerpo
   (AABB, en el espacio del hueso, de los vértices que más pesan en él; dedos → mano, mandíbula y ojos → cabeza),
   unida al hueso con `BoneAttachment3D`, en arcilla; normales = normal en la vista a color (0,5 + 0,5·n); profundidad
   = gris, cerca claro y lejos oscuro, respecto al centro del personaje (no depende del zoom). Todos respetan
   `hide_mask` (piel bajo la ropa). Los colores de salida se pasan a lineal para que el PNG guarde el valor exacto.
   Con un modo que no sea «Normal», el resplandor de la vista se apaga y vuelve al salir o a «Normal».
6. **Mobile:** los ocho modos son shaders `spatial` corrientes (sin texturas de pantalla ni de profundidad): valen en
   Mobile; la prueba se pasa también con `--rendering-method mobile`.
7. **Núcleo sin interfaz:** `studio_photo.gd` (lente, tamaño con tope, dibujar en un `SubViewport`, componer la hoja) y
   `draw_modes.gd`; `studio_view.gd` (app) los usa. No se guarda en el proyecto ni en el preset (formatos sin cambios):
   lente, modo y escala duran mientras el programa está abierto.
8. **Panel:** sección «Foto» al final: modo (lista), «Vista ortográfica» (casilla), lente (deslizador en mm), tamaño
   (1×, 2×, 4×), «Guardar imagen (PNG)» (el de M11, ahora con la escala) y «Guardar hoja de giro (PNG)».

## 3. Archivos

- Nuevos: `godot/addons/creador/studio_photo.gd`, `godot/addons/creador/draw_modes.gd`,
  `pruebas/godot/probar_foto_estudio.gd`.
- Cambian: `godot/app/studio_view.gd` (lente, modo, `render_image`, `save_png(ruta, escala)`, `save_sheet`),
  `godot/app/studio_panel.gd` (sección «Foto»), `godot/app/orbit_camera.gd` (`max_distance` y `size` en ortográfica).
- No se tocan: malla, huesos, `datos/`, presets, formatos del preset, de la pose y del `.gmolde`, `.glb`, las otras
  pestañas, `body_view.gd`, shaders del personaje, límites de pruebas existentes.

## 4. Prueba (`probar_foto_estudio.gd`, con ventana: dibujar necesita GPU)

- Lente: 24 mm → campo 53,1°, 135 mm → 10,2°; al poner 135 mm la cámara pasa de 8 m; salir devuelve campo, perspectiva
  y `max_distance`.
- Ortográfica: alejar la cámara 2 m sin tocar `size` deja igual el alto del personaje en la imagen (±1 px); en
  perspectiva cambia (control).
- Alta resolución: el PNG a 2× mide el doble que a 1× (exacto) y tiene esquinas transparentes; a 4×, con tope 4096,
  se mide la memoria (vídeo y proceso).
- Hoja de giro: ancho = 4 celdas + 3 huecos; cada celda tiene personaje; huecos y esquinas transparentes; de frente
  (brazos en T) más ancho que de lado.
- Modos: silueta = un solo color en lo opaco; contorno = blanco + línea oscura; color plano = el pecho del color de la
  piel o de la prenda (±3/255); facetado = tramos de color iguales más largos que en normales; cajas = mallas
  ocultas, ≥ 15 cajas, el pecho opaco y otra silueta que la del cuerpo; normales = el pecho de frente azul
  (b > 0,85; r y g ≈ 0,5); profundidad = gris (r = g = b) y, desde arriba, la cabeza más clara que los pies; «Normal»
  devuelve los materiales.
- Control negativo: escala sin multiplicar → falla «el doble»; profundidad con el signo al revés → falla «cabeza más
  clara»; normales sin pasar a lineal → falla «pecho azul»; facetado sin normales planas → falla «tramos»; hoja sin
  girar el personaje → falla «frente más ancho que lado».
- Además: `probar_estudio` (×3), `probar_estudio_hilo`, `probar_estudio_pestana`, `probar_poses_estudio`,
  `probar_estilos`, `probar_ventana`, autoprueba.

## 5. Juicio visual (del usuario)

Pestaña Estudio, sección «Foto»: probar cada modo de dibujo en la vista, la lente de 24 a 135 mm y la ortográfica;
guardar una imagen a 1×, 2× y 4× y una hoja de giro, y abrir los PNG. ¿Cada modo se entiende? ¿La hoja sale alineada?
