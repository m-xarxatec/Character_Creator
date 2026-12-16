# M75 — Materiales propios en la piel

> Ficha del 2026-12-16 (nivel: medio). Fila M75 del listado. Escrita tras leer M26, M74 (§2), `body_material.gd`
> (`set_skin`, `skin_material_*`, `_skin_library`), `preset.gd` (`OPTIONAL_FIELDS`), `material_library.gd`
> (`to_project`, `add_from_project`), `glb_exporter.gd` (`skin_pbr`), `project_io.gd` (`build`, `wear_pieces`),
> `finish_panel.gd` (barra «Material», `_finish_state`), `body_actions.gd` (`_apply`), `studio_cast.gd` (`add`) y
> `main.gd` (`_on_material_saved`, `_on_material_deleted`).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la piel pueda llevar un material propio del usuario (`user://materiales/`), no solo los de serie.
**Hecho cuando:**
1. En Acabado › «Material», después de los de serie salen los propios, con su nombre.
2. El preset guarda el id del material propio (`material_piel`); sin él, el texto del preset es el mismo de antes.
3. El `.gmolde` lleva el material entero (en «materiales», como los de las piezas, MZ.4): en otro equipo se añade y
   la piel lo usa. Si falta, aviso «el material de piel «id» no está: se usa la piel normal» y piel normal.
4. El `.glb` y el `.tres` salen con sus valores, como con uno de serie.
5. Elegirlo es un paso de Deshacer (F75). Guardar el material en el editor se ve en la piel; borrarlo deja la piel
   normal, sin error.

## 2. Qué no entra

- Escamas, colores y texturas en la piel (M27 en la piel): para más adelante.
- Lo que la piel ya no usa de un material (transparencia, suavidad, pelaje, color): igual que con los de serie (M26).
- El estilo clásico (no tiene material de piel).
- Un preset suelto (`.json`, no `.gmolde`) cuyo material falta: se abre con piel normal, sin aviso (los presets no
  avisan de nada; el aviso está en el `.gmolde`).

## 3. Archivos

- Núcleo: `body_material.gd` (biblioteca compartida, material propio de la piel), `preset.gd` (campo opcional),
  `glb_exporter.gd` (valores de la piel).
- App: `body_view.gd` (comparte su biblioteca con el núcleo), `preset_file.gd` (pasa el id), `project_io.gd`
  (guarda y pone el material), `body_actions.gd` y `studio_cast.gd` (pasan el id a `wear_pieces`),
  `finish_panel.gd` (barra y Deshacer), `main.gd` (al guardar o borrar un material).
- Prueba nueva: `pruebas/godot/probar_materiales_piel_propios.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.

## 4. No se tocan

`Preset.VERSION`, `ProjectFile.VERSION`, `materiales.json`, `material_library.gd`, `toon_soft.gdshader`,
`zone_export.gd`, presets de serie, `manifiesto.json`, malla, huesos.

## 5. Diseño

1. **Preset:** campo opcional `material_piel` (texto: id de un material propio; "" por defecto y entonces no se
   escribe). Sin subir versiones. `skin_material` (número) sigue igual para los de serie; con `material_piel`, manda
   él y `skin_material` va a 0. Un programa anterior lo ignora y abre con piel normal.
2. **Núcleo:** `BodyMaterial.use_skin_library(library)`: la vista le da su `MaterialLibrary` (la del editor de
   materiales), así ve los propios al momento. El id va en el meta `material_piel` del material del cuerpo;
   `set_own_skin_material(mesh, id)` pone sus valores en los uniforms `skin_mat_*` (si no existe: piel normal y
   false); `set_skin("skin_material", n)` lo quita. `skin_choice_names()`, `set_skin_choice` y `skin_choice` son la
   barra entera (0 piel normal, 1–12 los de serie, luego los propios); `skin_values(mesh)` lo que exporta el `.glb`.
   `refresh_own_skin(mesh)` lo vuelve a poner (o piel normal si ya no está).
3. **`.gmolde`:** `build` añade el material de la piel a los propios en uso. `wear_pieces(…, skin_id)`, después de
   añadir los del proyecto, pone el de la piel o avisa.
4. **Acabado:** la barra «Material» llega a 12 + propios; su máximo se rehace al guardar o borrar un material
   (`refresh_materials`). `_finish_state` guarda también `material_piel`.
5. **Editor de materiales:** `saved` → `refresh_own_skin` (los valores nuevos, en la piel); `deleted` → igual (piel
   normal).

## 6. Prueba (`probar_materiales_piel_propios.gd`, sin ventana)

Crea un material propio en `user://materiales/` (y lo borra al final). Preset con `material_piel` ida y vuelta; sin
él, el texto no lleva la clave; uniforms = los del propio; proyecto guardado con el material en «materiales»; borrar
el material local y abrir lo recupera; proyecto sin él → aviso y piel normal; `.glb` con su rugosidad; barra de
Acabado con su nombre; borrar en la biblioteca → piel normal. Control negativo: sin añadir el material de la piel en
`build`, falla «el proyecto lleva el material».

## 7. Trampas

- `apply_look` pone el material antes de que `wear_pieces` añada los del proyecto: por eso `wear_pieces` lo vuelve
  a poner.
- `set_style` a anime pone `SKIN_START` (material 0): quita también el propio, como con uno de serie.
- La prueba no puede dejar materiales en `user://materiales` (cambiarían la barra de otras pruebas: M74).

## 8. Juicio visual

Lo juzga el responsable (`revision-visual.md`, sección M75).

## Estado

Hecho el 2026-12-16 (falta revisión visual).
