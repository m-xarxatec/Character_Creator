# M54f — Rejilla de perspectiva

> Ficha del 2026-12-10 (nivel: medio). Fila M54f del listado. Necesita M13 (lente), M53 (escena) y M54a/b/e (capas,
> `.ora`, patrón de la referencia).

## 1. Objetivo y «Hecho cuando»

En la sección «Escena» del Estudio: una rejilla de perspectiva (suelo a cuadros en y = 0 y línea del horizonte según la
cámara y su lente). Se ve en la vista; no sale en la foto salvo que se marque «Sale en la foto»; en las capas va siempre
que esté puesta, como su propia capa `rejilla` (PNG transparente, sin el personaje). Solo en la sesión (como M53/M54e):
no cambia el `.gmolde` ni el `.glb`. Hecho cuando la prueba comprueba que el horizonte cae donde
`Camera3D.unproject_position` pone un punto lejano a la altura del ojo (perspectiva), que en ortográfica no hay horizonte
(no hay punto de fuga: las líneas del suelo salen paralelas), el tamaño del cuadro, que la capa es transparente fuera
de las líneas, que no sale en la foto por defecto y sí al marcarlo, y que se va y vuelve al salir y entrar.

## 2. Diseño

Decisiones clave (una frase cada una):
- **En la vista, un cuadrado a pantalla completa con shader** (como la referencia de M54e): por cada píxel, el rayo de
  la cámara corta el suelo y dibuja las líneas; escribe la profundidad del suelo, así el personaje y los objetos tapan la
  rejilla. Vale igual en perspectiva y en ortográfica.
- **El horizonte, solo en perspectiva**: es donde el rayo va horizontal; en ortográfica no hay punto de fuga y no se dibuja.
- **La rejilla llega a `GRID_REACH` metros** del centro en x y z (así la vista y la capa coinciden y no se llena de
  líneas junto al horizonte).
- **La capa se calcula en el núcleo, sin dibujar la escena**: se proyectan las líneas del suelo con la proyección de la
  cámara al tamaño de la foto (recortadas por el plano cercano) y el horizonte con dos direcciones horizontales.
- **En el `.ora`, `rejilla` va arriba del todo y oculta**: es una guía; visible taparía el dibujo (como las capas de
  ayuda de M54b). En la carpeta de capas es `7_rejilla.png` (después de las de `StudioPhoto.LAYERS`).

- **Núcleo** `godot/addons/creador/studio_scene.gd`: `grid := {"on": false, "cell": GRID_CELL, "in_photo": false}`,
  `grid_node`; `set_grid(on)`, `set_grid_cell(m)` (entre `MIN_CELL` y `MAX_CELL`), `set_grid_in_photo(on)`;
  `static horizon_y(camera, size) -> float` (px desde arriba; `NAN` en ortográfica o si no se ve);
  `static grid_layer(camera, size, cell) -> Image`. `attach` crea el nodo «rejilla» si está puesta; `detach` lo quita.
- **Estudio** `godot/app/studio_view.gd`: `_hide_reference`/`_show_reference` pasan a ocultar también la rejilla si no se
  eligió; `save_layers` añade `7_rejilla.png` si está puesta; `save_layers_ora` la pone arriba, oculta.
- **Panel** `godot/app/studio_panel.gd`: en «Escena», casilla «Rejilla de perspectiva», deslizador «Cuadro (m)» y casilla
  «Sale en la foto». `set_grid(on)`, `set_grid_cell(m)`, `set_grid_in_photo(on)`.

## 3. Archivos

`godot/addons/creador/studio_scene.gd`, `godot/app/studio_view.gd`, `godot/app/studio_panel.gd`,
`pruebas/godot/probar_rejilla_estudio.gd` (nueva), `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.
No se tocan: `.gmolde`, `.glb`, presets, manifiesto, malla base, huesos, límites existentes.

## 4. Pruebas

`DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_rejilla_estudio.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')`
Además `probar_capas_estudio.gd`, `probar_capas_ora.gd`, `probar_referencia_estudio.gd` y `probar_escena_estudio.gd`.
Que detecta el fallo: no ocultar la rejilla en la foto → falla «la foto no lleva la rejilla por defecto».
