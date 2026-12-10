# M54b — Capas en `.ora` (OpenRaster)

> Ficha del 2026-12-10 (nivel: simple). Fila M54b del listado. Necesita M54a.

## 1. Objetivo y «Hecho cuando»

Botón «Guardar capas (.ora)» en el Estudio: las seis capas de M54a en un solo archivo OpenRaster para abrirlo en Krita o GIMP.
Hecho cuando: la prueba abre el `.ora` con `ZIPReader` y comprueba que `mimetype` es la primera entrada, sin comprimir y con
`image/openraster`; que `stack.xml` es XML válido y lista las seis capas con su archivo; y que cada PNG, `mergedimage.png`
y la miniatura se cargan con el tamaño correcto. Que Krita y GIMP lo abran lo comprueba el usuario (no se puede comprobar aquí).

## 2. Diseño

Decisión clave (una frase): **el `.ora` se arma con las mismas capas de `save_layers` (guardadas en una carpeta temporal y
borradas después), así no se toca M54a.**

- **Núcleo** `godot/addons/creador/studio_photo.gd`: `pack_ora(layers: Array, path) -> Error`; `layers` = `[nombre, Image, visible]`
  de abajo arriba (como `LAYERS`). Con `ZIPPacker` (`COMPRESSION_NONE` en `mimetype`, la primera entrada; el resto, con deflate):
  `mimetype`, `stack.xml`, `data/<n>_<nombre>.png`, `mergedimage.png` (la capa «color» con las líneas encima) y
  `Thumbnails/thumbnail.png` (lado mayor ≤ `ORA_THUMB`).
- `stack.xml`: `<image version="0.0.3" w h><stack>` con una `<layer name src visibility opacity="1.0" x="0" y="0"
  composite-op="svg:src-over"/>` por capa, la de arriba primero. Visibles: color y líneas; el resto, ocultas (si no, la silueta
  o la profundidad taparían el color).
- **Estudio** `godot/app/studio_view.gd`: `save_layers_ora(path, scale)`: `save_layers` a `user://capas_tmp`, carga los PNG, `pack_ora`, borra.
- **Panel** `godot/app/studio_panel.gd`: botón «Guardar capas (.ora)» junto al de M54a; archivo `user://imagenes/capas_<fecha>.ora`.
- Sin comprobar: detalles del OpenRaster más allá de la especificación (versión 0.0.3, atributos de capa); queda para Krita/GIMP.

## 3. Archivos

`godot/addons/creador/studio_photo.gd`, `godot/app/studio_view.gd`, `godot/app/studio_panel.gd`,
`pruebas/godot/probar_capas_ora.gd` (nueva), `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.
No se tocan: `.gmolde`, `.glb`, presets, manifiesto, malla base, huesos.

## 4. Pruebas

`DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_capas_ora.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')`
Con imágenes sintéticas (sin ventana) para el empaquetado; con ventana, `save_layers_ora` real.
Que detecta el fallo: comprimir `mimetype` o ponerlo detrás de `stack.xml` -> falla la prueba de la primera entrada.
