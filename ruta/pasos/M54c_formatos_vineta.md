# M54c — Formatos de viñeta

> Ficha del 2026-12-10 (nivel: simple). Fila M54c del listado. Necesita M54a y M54b.

## 1. Objetivo y «Hecho cuando»

Desplegable «Formato» en el Estudio: libre, 1:1, 4:3, 3:4, 16:9, 2:3 y panorámica 3:1, con un marco en la vista.
La foto, las capas PNG y el `.ora` salen con esa proporción. Hecho cuando la prueba comprueba, para cada formato, que foto y
capas miden la proporción pedida (±1 px), que «libre» no cambia nada, que el marco existe y se ajusta al cambiar el tamaño
de la vista, y que con tope Android (4096) sigue respetándose.

## 2. Diseño

Decisión clave (una frase): **el marco es el rectángulo centrado más grande de esa proporción dentro de la vista, y la imagen
se dibuja como siempre y se recorta a ese rectángulo** (lo que se ve dentro del marco es lo que sale).

- **Núcleo** `studio_photo.gd`: `FORMATS` (nombre, proporción; 0 = libre), `frame_rect(size, ratio) -> Rect2i`,
  `crop_to_ratio(image, ratio) -> Image`. F90 (`fit_side`) se aplica después y mantiene la forma.
- **Estudio** `studio_view.gd`: `ratio` (0 = libre); `render_image` recorta al final, así valen foto, capas y `.ora`.
  La hoja de giro no cambia.
- **Panel** `studio_panel.gd`: desplegable «Formato» junto a «Tamaño»; marco dibujado sobre la vista (Control que ignora el ratón).

## 3. Archivos

`godot/addons/creador/studio_photo.gd`, `godot/app/studio_view.gd`, `godot/app/studio_panel.gd`,
`pruebas/godot/probar_formatos_vineta.gd` (nueva), `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.
No se tocan: `.gmolde`, `.glb`, presets, manifiesto, malla base, huesos.

## 4. Pruebas

`DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_formatos_vineta.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')`
Que detecta el fallo: quitar el recorte en `render_image` -> fallan las proporciones.
