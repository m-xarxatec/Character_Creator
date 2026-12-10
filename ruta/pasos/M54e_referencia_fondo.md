# M54e — Imagen de referencia de fondo

> Ficha del 2026-12-10 (nivel: medio). Fila M54e del listado. Necesita M53 (escena del estudio) y M54a/b (capas).

## 1. Objetivo y «Hecho cuando»

En la sección «Escena» del Estudio: cargar un PNG o JPG que se ve detrás del personaje, con opacidad, y que no sale en
la foto ni en las capas salvo que se marque «Sale en la foto». Convive con el fondo de M53. Solo en la sesión (como M53):
no cambia el `.gmolde` ni el `.glb`. Hecho cuando la prueba carga PNG y JPG, aplica la opacidad, la referencia queda
detrás del personaje, no sale en la foto ni en las capas por defecto y sí al marcarlo, se quita, da un mensaje claro con
un archivo inexistente, uno que no es imagen y uno demasiado grande, y se va y vuelve al salir y entrar del Estudio.

## 2. Diseño

Decisiones clave (una frase cada una):
- **Un cuadrado a pantalla completa en la escena 3D** (como el viñeteado de M53), pero puesto en el fondo de la
  profundidad (z de recorte `BEHIND`, Godot usa Z invertida: comprobado con una sonda), así el personaje, los objetos y
  los otros personajes lo tapan y el fondo liso o degradado queda detrás de él.
- **La imagen se encaja entera** (sin recortar, centrada) según la forma de la vista.
- **Límites de entrada, los del Taller**: `ImageSource.MAX_FILE_BYTES` (256 MB) y `ImageMask.MAX_SOURCE_SIDE` (4096 px,
  que es también el tope de Android de F90); el tamaño se lee de la cabecera antes de decodificar (PNG con
  `ImageSource._header_error`, JPG buscando su marcador SOF).
- **Fuera de la foto**: mientras se dibuja la foto o la hoja de giro, el cuadrado se oculta si no se eligió.
- **En las capas**, solo si se eligió: una capa más abajo del todo, `0_referencia.png` (y «referencia» visible en el
  `.ora`), con la imagen encajada igual que en la vista y sin la opacidad (se ajusta en el programa de dibujo).
  La hoja de expresiones nunca la lleva (va sin escena).

- **Núcleo** `godot/addons/creador/studio_scene.gd`: `reference := {"image": null, "opacity": 0.5, "in_photo": false}`,
  `reference_node`; `load_reference(path) -> String` (mensaje de error, "" si fue bien), `set_reference_opacity(v)`,
  `set_reference_in_photo(on)`, `clear_reference()`, `reference_layer(size) -> Image` (la imagen encajada, transparente
  alrededor). `attach` crea el nodo «referencia» si hay imagen; `detach` lo quita (los datos se quedan).
- **Estudio** `godot/app/studio_view.gd`: `_render` y `render_image` (1×) ocultan el nodo si no se eligió y lo vuelven a
  mostrar; `save_layers` añade `0_referencia.png` si se eligió; `save_layers_ora` la pone abajo, visible.
- **Panel** `godot/app/studio_panel.gd`: en «Escena», botón «Imagen de referencia…» (diálogo PNG/JPG), deslizador
  «Opacidad», casilla «Sale en la foto» y «Quitar»; el error va a la línea de estado. `load_reference(path) -> String`.

## 3. Archivos

`godot/addons/creador/studio_scene.gd`, `godot/app/studio_view.gd`, `godot/app/studio_panel.gd`,
`pruebas/godot/probar_referencia_estudio.gd` (nueva), `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.
No se tocan: `.gmolde`, `.glb`, presets, manifiesto, malla base, huesos, límites del Taller.

## 4. Pruebas

`DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_referencia_estudio.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')`
Además `probar_escena_estudio.gd`, `probar_foto_estudio.gd` y `probar_capas_estudio.gd`.
Que detecta el fallo: no ocultar la referencia en la foto → falla «la foto no la lleva por defecto».
