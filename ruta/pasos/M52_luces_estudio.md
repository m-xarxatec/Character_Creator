# M52 — Luces del estudio

> Ficha del 2026-12-10 (nivel: medio). Fila M52 del listado.

## 1. Objetivo y «Hecho cuando»

En la pestaña Estudio, poner hasta 4 luces de color, moverlas arrastrando en la vista y darles una animación
(ninguna, órbita, parpadeo, pulso). Hecho cuando: la prueba nueva añade, quita, respeta el máximo, cambia el color,
arrastra (simulado) y comprueba que cada animación cambia lo que debe con el tiempo, siempre igual para el mismo tiempo.

## 2. Lo que ya hay y se reutiliza

- Luz de vista previa (SL.6, `preview_light.gd`) y sus presets: no se tocan; las luces nuevas se suman a ellas.
- Luces de pieza (M39, `piece_light.gd`): no se tocan. El parpadeo nuevo usa la misma onda (dos senos lentos).
- El panel del Estudio (`studio_panel.gd`) y sus ayudas `_subtitle`, `_option`, `_row`, `_button`, `_hint`.

## 3. Diseño

- **Núcleo** `godot/addons/creador/studio_lights.gd` (nuevo, sin interfaz): `StudioLights` guarda las luces como
  datos (`entries`: color, posición, modo) y sus `OmniLight3D` bajo un nodo `luces_estudio`.
  `add()`, `remove(i)`, `set_color(i, c)`, `set_mode(i, m)`, `move(i, p)`, `drag(i, derecha, arriba, píxeles, m_por_px)`,
  `step(segundos)` (pone posición y energía de cada luz; determinista), `attach(padre)`, `detach()`.
  `MAX_LIGHTS = 4` (Mobile admite 8 omni por malla; sin sombras, coste bajo). Órbita: gira la posición alrededor del eje
  vertical del personaje; parpadeo: la onda de M39; pulso: un seno lento entre 0,2 y 1 × la energía.
- **Estudio** `godot/app/studio_view.gd`: `var lights := StudioLights.new()`; `attach(view.viewport)` al poner el
  personaje y `detach()` al salir. Los datos se quedan: al volver, las luces vuelven. Solo en la sesión (no van al
  `.gmolde` ni se exportan).
- **Panel** `godot/app/studio_panel.gd`: sección «Luces» con una lista (luz elegida), «Añadir luz», «Quitar luz»,
  botón de color, lista «Animación» y la casilla «Mover la luz arrastrando» (si está marcada, arrastrar en la vista
  mueve la luz elegida en el plano de la cámara, en vez de girar la vista). `_process` llama a `step`.
  Son 5 controles con las ayudas de siempre: no es una interfaz grande. Igual en Android (sin `Platform.can`).

## 4. Archivos

- `godot/addons/creador/studio_lights.gd` (nuevo).
- `godot/app/studio_view.gd` (3 líneas: la variable, `attach`, `detach`).
- `godot/app/studio_panel.gd` (sección «Luces», `_process`, arrastre).
- `pruebas/godot/probar_luces_estudio.gd` (nueva).
- `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.

No se tocan: presets de luz, presets de personaje, manifiesto, `.gmolde`, malla, huesos, `body_view.gd`.

## 5. Pruebas

`(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_luces_estudio.gd)`.
Control negativo: que el pulso no cambie la energía → la prueba debe fallar.
