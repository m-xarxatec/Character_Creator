# M54a — Capas en PNG

> Ficha del 2026-12-10 (nivel: simple). Fila M54a del listado (M54 partida en M54a-M54g).

## 1. Objetivo y «Hecho cuando»

En la pestaña Estudio, un botón «Guardar capas (PNG)» deja en una carpeta el mismo encuadre en seis PNG, uno por capa,
para que un dibujante las ponga una encima de otra: color, color plano, líneas (sobre transparente), silueta,
profundidad y normales. Solo el personaje principal, sobre transparente.
Hecho cuando: la prueba nueva guarda las capas con un objeto y un fondo liso puestos, y comprueba que salen las seis,
del mismo tamaño y con el personaje en el mismo sitio, sin fondo ni objeto; que las líneas son solo tinta sobre
transparente y la silueta un solo color; y que después el modo de dibujo, el objeto y el fondo siguen como estaban.

## 2. Lo que ya hay y se reutiliza

- Modos de dibujo de M13 (`DrawModes.MODES`): `normal`, `plano`, `contorno` (papel blanco con línea de tinta),
  `silueta`, `profundidad`, `normales`. `StudioView.set_draw_mode`, `render_image(scale)` y `_save` (con el tope de
  `Platform.max_image_side()`, F90).
- M53: `scene.detach()` / `scene.attach(...)` quitan y vuelven a poner objetos, fondo y efectos (los datos se quedan);
  `cast.holder`, los otros personajes.
- Panel: `_image_path`, `_say_saved`, `chosen_scale`, la fila de botones de la foto.

## 3. Diseño

Decisión clave (una frase): **cada capa es una foto normal con otro modo de dibujo; la de líneas es la del modo
«contorno» con el blanco vuelto transparente**, así no hace falta ningún shader nuevo.

- **Núcleo** `godot/addons/creador/studio_photo.gd`:
  - `LAYERS`: `[nombre, modo]` en orden: `color`/`normal`, `color_plano`/`plano`, `lineas`/`contorno`,
    `silueta`/`silueta`, `profundidad`/`profundidad`, `normales`/`normales`.
  - `lines_only(image, ink) -> Image`: cada píxel pasa a ser del color de la tinta, con alfa según lo oscuro que es
    (blanco → 0, tinta → 1; el antialias se conserva) por el alfa que tenía. Con `get_data` (bytes), no `get_pixel`.
- **Estudio** `godot/app/studio_view.gd`: `save_layers(folder, scale) -> Error`: quita la escena de M53 y esconde los
  otros personajes; por cada capa, `set_draw_mode`, `render_image(scale)` y `_save` en `folder/<n>_<nombre>.png`;
  luego vuelve el modo de antes, la escena y los otros personajes. Si se sale del Estudio a mitad, `ERR_UNAVAILABLE`
  (sin volver a poner la escena). `_attach_scene()` para no repetir la llamada de `_place`.
- **Panel** `godot/app/studio_panel.gd`: botón «Guardar capas (PNG)» junto a los otros dos; carpeta
  `user://imagenes/capas_<fecha>/`; mensaje con el tamaño y la ruta.
- Android: sin cambios (el Estudio está; cada capa se baja al tope de F90 al guardarla y no se guardan todas en memoria).

## 4. Archivos

- `godot/addons/creador/studio_photo.gd`, `godot/app/studio_view.gd`, `godot/app/studio_panel.gd`.
- `pruebas/godot/probar_capas_estudio.gd` (nueva, con ventana).
- `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.

No se tocan: `draw_modes.gd`, `studio_scene.gd`, `studio_cast.gd`, formato `.gmolde`, `.glb`, presets, manifiesto,
malla base, huesos.

## 5. Pruebas

`DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_capas_estudio.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')`

1. `lines_only` con una imagen de 4 píxeles: blanco → transparente; tinta → tinta opaca; gris medio → alfa intermedio;
   transparente → transparente.
2. Silueta de referencia (sin objeto ni fondo). Luego modo «plano», un cubo y fondo liso; `save_layers`.
3. Seis archivos con los nombres de `LAYERS`, del mismo tamaño; en cada uno el rectángulo con algo opaco a menos de
   `RECT_TOL` px del de la referencia (`# PROVISIONAL`).
4. Líneas: todo lo visible del color de la tinta y menos píxeles visibles que la silueta. Silueta: un solo color.
5. Después: modo «plano», el cubo y el fondo liso siguen.

Que detecta el fallo: sin `scene.detach()` en `save_layers` → falla 3 (el fondo liso llena la imagen).
