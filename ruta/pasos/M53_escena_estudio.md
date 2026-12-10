# M53 — Escena del estudio (versión básica)

> Ficha del 2026-12-10 (nivel: fuerte). Fila M53 del listado. Versión básica: aún no hay objetos de fondo ni fondos
> con imagen; lo mínimo con lo que trae Godot. Se amplía en la versión 3.

## 1. Objetivo y «Hecho cuando»

En la pestaña Estudio: traer otros personajes desde un `.gmolde` guardado (colocarlos, girarlos, copiarles la pose y
quitarlos), poner objetos de apoyo hechos con primitivas de Godot, cambiar el fondo (transparente, liso o degradado) y
encender tres efectos de foto (niebla, desenfoque, viñeteado). Todo solo en la sesión: no cambia el `.gmolde` ni el `.glb`.
Hecho cuando: la prueba nueva añade y quita personajes y objetos, respeta los máximos, comprueba el fondo y que cada
efecto enciende lo suyo en el `Environment`, y que al salir del Estudio no queda nada en la vista y el personaje vivo
vuelve exactamente como estaba.

## 2. Lo que ya hay y se reutiliza

- Patrón de M52: núcleo sin interfaz (`studio_lights.gd`) + `attach`/`detach` en `studio_view.gd` + sección del panel.
- Horneado del Estudio (`StudioView.enter`: `start_export` → `GlbExporter` → `_paint`) y el acabado (`_copy`).
- Abrir un proyecto sin la interfaz: `ProjectIO.read`, `ProjectIO.wear_pieces`; volver al de antes: `ProjectIO.undo_state`
  y `wear_state` (M16), `PresetFile.to_dict`, `Preset.apply_look`, `EyeStyle.apply_style`, `view.set_values` (como el lote, F11).
- Caché del mapa del cuerpo por especie (M46): poner las piezas del otro personaje no la rehace.
- `Platform` (`godot/app/platform.gd`): el desenfoque es caro en Mobile.

## 3. Diseño

Decisión clave (una frase): **el otro personaje se hornea cambiando un momento el personaje vivo por el del archivo y
volviéndolo a poner igual, todo seguido y sin esperar fotogramas**, así no hace falta una segunda vista ni tocar el editor.

- **Núcleo** `godot/addons/creador/studio_scene.gd` (nuevo, sin interfaz): `StudioScene`.
  - Objetos: `SHAPES` (cubo, cilindro, esfera, suelo: `BoxMesh`, `CylinderMesh`, `SphereMesh`, `PlaneMesh`), `MAX_PROPS = 8`.
    `entries` = {shape, size (m), color, position, turn (grados)}; `add_prop(shape)`, `remove_prop(i)`,
    `set_prop(i, clave, valor)`. Material `StandardMaterial3D` del color, sin sombras.
  - Fondo: `set_background(modo, arriba, abajo)` con `BACKGROUNDS` = transparente (como ahora), liso
    (`BG_COLOR`) y degradado (`BG_SKY` con un shader de cielo de dos colores sobre `SCREEN_UV`). Con liso o degradado la
    vista deja de ser transparente (y la imagen guardada lleva el fondo).
  - Efectos: `set_effect(nombre, on)` con `EFFECTS` = niebla (`fog_enabled`, exponencial), desenfoque
    (`CameraAttributesPractical` en `WorldEnvironment.camera_attributes`: borroso cerca y lejos del punto enfocado,
    `set_focus(metros)`) y viñeteado (Godot 4.7.2 no lo trae: comprobado con `ClassDB`; un cuadrado a pantalla completa
    con un shader mínimo que oscurece los bordes).
  - `attach(viewport, environment, world_environment)` guarda lo que va a cambiar y pone los nodos bajo `escena_estudio`;
    `detach()` quita los nodos y devuelve fondo, niebla y atributos como estaban. Los datos se quedan (como las luces).
- **Otros personajes** `godot/app/studio_cast.gd` (nuevo; en `app/` porque necesita la vista): `StudioCast`.
  `add(path, view, pose)`: lee el proyecto, guarda el vivo (preset, valores, piezas), pone el del archivo, hornea
  (sin la caché de estilo del vivo), pinta con el acabado de la vista, devuelve el vivo y coloca el horneado al lado.
  `remove(i)`, `move(i, x, z)`, `turn(i, grados)`, `copy_pose(i, datos)` (la pose del principal), `clear()` (al salir).
  Máximo de personajes además del principal: `MAX_EXTRA` = 3 en PC y 1 en Android. Los personajes extra NO se guardan al
  salir del Estudio (son pesados): se vuelven a traer.
- **Estudio** `godot/app/studio_view.gd`: `var scene := StudioScene.new()` y `var cast := StudioCast.new()`;
  `scene.attach` al poner el personaje y `scene.detach()` + `cast.clear()` al salir. `_paint` y `_head_axes` pasan a
  funciones estáticas que también usa `StudioCast` (mismo resultado).
- **Panel** `godot/app/studio_panel.gd`: sección «Escena»: lista «Elemento» (personajes y objetos), «Añadir personaje…»
  (diálogo `.gmolde`), lista de forma + «Añadir objeto», «Quitar», deslizadores Izq./der., Delante/detrás, Giro y
  Tamaño (solo objetos), color (solo objetos), «Copiar la pose»; «Fondo» (lista + dos colores); casillas «Niebla»,
  «Desenfoque» (solo si `Platform.can("desenfoque")`) y «Viñeteado». Con las ayudas de siempre.
- **Plataforma** `godot/app/platform.gd`: función nueva `"desenfoque": [PC]` (y su fila en `probar_plataforma.gd`).

## 4. Archivos

- `godot/addons/creador/studio_scene.gd` (nuevo).
- `godot/app/studio_cast.gd` (nuevo).
- `godot/app/studio_view.gd` (variables, attach/detach, `_paint` y `_head_axes` estáticas).
- `godot/app/studio_panel.gd` (sección «Escena»).
- `godot/app/platform.gd` (una línea) y `pruebas/godot/probar_plataforma.gd` (su fila esperada).
- `pruebas/godot/probar_escena_estudio.gd` (nueva).
- `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.

No se tocan: formato `.gmolde`, `.glb`, presets, manifiesto, malla base, huesos, `body_view.gd`, `studio_lights.gd`.

## 5. Pruebas

`(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_escena_estudio.gd)`.
Núcleo: objetos (añadir, quitar, máximo, tamaño, color), fondo (modo y transparencia), cada efecto enciende lo suyo y
`detach` lo devuelve todo. Estudio: añadir un personaje desde `pruebas/godot/datos/proyecto_v1.gmolde`, que el vivo
vuelve igual (valores, preset y piezas), máximo, mover/girar, copiar la pose, quitar, y que al salir no queda nada.
Memoria: pico con 2 personajes, con ventana. Control negativo: no devolver el vivo tras hornear → la prueba debe fallar.
Aprobado por el usuario: `probar_estudio.gd` («entrar dos veces no hornea otro») no cuenta las carpetas `luces_estudio` y
`escena_estudio` (fallaba desde M52); control negativo: sin excluir `escena_estudio` → 1 FALLO.

## Para la versión 3

- Objetos de fondo reales (silla, escalera, mesa…) como packs de assets, con su ficha.
- Fondos con imagen (importada o de una biblioteca) y suelo con textura.
- Posar cada personaje por separado (elegir cuál se edita) y elegir el personaje con un toque.
- Mover personajes y objetos arrastrando en la vista (como las luces).
- Intensidad de cada efecto (deslizadores) y enfoque con un toque.
- Hornear el personaje extra en un hilo (como F46) para no congelar la ventana.
- Guardar la escena en el `.gmolde` (bloque «escena», que ya existe en el formato) cuando se decida.
