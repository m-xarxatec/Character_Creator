# M70b — Color del contorno por personaje

> Ficha del 2026-12-12 (nivel: medio). Sin cambio de formato (el preset ya guarda `"contorno"` desde M70).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que los colores de contorno elegidos (M70) sean de cada personaje, no del programa entero.
**Hecho cuando:** dos personajes con colores distintos no se pisan, y traer uno al Estudio no cambia los del principal.

## 2. Qué pasa hoy (leído el 2026-12-12)

- `BodyMaterial.line_colors` es un `static var` (como `soft_enabled`): uno para todas las mallas.
- Fallo real, por lectura: `StudioCast.add` pone el preset del invitado (`Preset.apply_look` -> `line_colors` = los
  suyos; `sync_lines` -> los pinta en la malla viva), hornea y vuelve al principal con `_put`. Si el principal no tiene
  colores elegidos, `line_colors` queda `{}` y `BodyView.sync_lines` **no** llama a `sync_line_colors` (solo lo hace si
  no está vacío) ni `set_style_name` lo limpia (mismo estilo): el principal se queda con los colores del invitado.
- Pensando en el futuro (el núcleo como plugin y NPC en el juego, L4/L5): un estado global de aspecto no vale.

## 3. Contexto mínimo

`body_material.gd` 270–307 (`set_line_zone`, `line_colors`, `line_color`, `get_line_colors`); `preset.gd` ~188;
`body_view.gd` 1061–1110 (`set_style_name`, `sync_lines`, `sync_line_colors`); `finish_panel.gd` 267–269, 311–334,
428–443; `studio_cast.gd` (`_put`, `_bake`); `preset_file.gd` 39 y 54.

## 4. Archivos

- `godot/addons/creador/body_material.gd`: fuera `static var line_colors`. Los colores elegidos van en una meta del
  material del cuerpo (`colores_contorno`), que viaja con el material (las copias del Estudio la llevan).
- `godot/addons/creador/preset.gd`: `set_line_colors(mesh, contorno)` en vez de escribir el global.
- `godot/app/body_view.gd`: `set_style_name` limpia con `set_line_colors(species.mesh, {})`; `sync_lines` llama siempre
  a `sync_line_colors` (barato: unas pocas mallas); `sync_line_colors` pasa los colores del cuerpo a piezas y pelo.
- `godot/app/finish_panel.gd`: lee y escribe con `get/set_line_colors(view.species.mesh)`.
- Prueba nueva `pruebas/godot/probar_contorno_personaje.gd`.
- `pruebas/godot/probar_contorno_color.gd` (M70): escribía el global; pasa a `set_line_colors(mesh, …)` (mismas comprobaciones).
- **No se tocan:** el formato del preset y del `.gmolde`, el `.glb`, `studio_cast.gd` (se arregla solo al no haber global),
  `preset_file.gd` (ya usa `get_line_colors(mesh)`).

Son 4 archivos de código, pero cada cambio es sustituir el global por la malla (refactor mecánico, GUIA §2): un solo paso.

## 5. Diseño

```gdscript
const LINE_COLORS_META := "colores_contorno"
static func set_line_colors(mesh: MeshInstance3D, colors: Dictionary) -> void   # copia; sin material propio, nada
static func line_colors_of(mesh: MeshInstance3D) -> Dictionary                    # los elegidos ({} si no hay)
static func set_line_zone(mesh: MeshInstance3D, base: String, colors := {}) -> void   # colors: los del cuerpo
static func line_color(mesh, zone) / get_line_colors(mesh)                        # igual que hoy, leyendo la meta
```

1. `set_line_zone` usa `colors.get(name, zones[name]["color"])`; `BodyView.sync_line_colors` le pasa
   `line_colors_of(species.mesh)` para el cuerpo, las piezas y el pelo (así el pelo y las piezas siguen al personaje).
2. `_copy_band` (pelo) también pasa los del cuerpo.
3. Al cambiar de estilo se borran (como hoy); deshacer en Acabado (F75) guarda y repone el diccionario de la malla.

## 6. Prueba

`probar_contorno_personaje.gd` (sin ventana, con `main.gd`):
- Dos mallas con colores distintos: cada una conserva los suyos tras `set_line_zone` de la otra.
- Estudio: el principal sin colores elegidos; se trae un `.gmolde` cuyo personaje tiene `"contorno"` (escrito en
  user:// por la prueba): el contorno del principal sigue con el color del estilo y el invitado lleva el suyo.
- Elegir un color en Acabado, Ctrl+Z y guardar/abrir siguen como en M70 (relanzar sus pruebas).
- Control negativo: que `sync_lines` vuelva a saltarse `sync_line_colors` con el diccionario vacío -> falla «el
  principal conserva su contorno».
- También: las pruebas de M70 y de Acabado, `probar_presets`, `probar_proyecto`, la autoprueba.

## 7. Trampas

- Que las copias de material del Estudio (`studio_view._clone`) lleven la meta: comprobarlo en la prueba.
- `get_line_colors(mesh)` (lo que se guarda) debe seguir dando solo lo que difiere del estilo: el texto del preset no cambia.

## 8. Juicio visual

Sí (lo apunta el coordinador en `revision-visual.md`): Estudio con dos personajes de contorno distinto.

## Estado

Hecho el 2026-12-12 con el OK del usuario. Medido: el fallo de §2 era real (control negativo: el principal se queda con
la cara roja del invitado, 1 FALLO). Las copias de material del Estudio (`studio_view._copy`) no llevan las metas del
contorno (`zonas_contorno`, `estilo` ni `colores_contorno`): solo los valores ya pintados, y no se vuelven a
sincronizar, así que no hace falta; si algún día se recolorea a un invitado, copiar las tres metas.
