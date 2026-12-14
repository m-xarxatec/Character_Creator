# D2c — Piercings en los personajes traídos al Estudio

> Ficha del 2026-12-14 (nivel: simple). Fila D2c del listado; visto en PO.4a (ficha `PO4_piercings.md`).
> Escrita tras leer `godot/app/studio_cast.gd`, `preset_file.gd` (`apply`, `to_dict`), `body_view.gd` (`set_piercings`,
> `start_export`), `studio_view.gd` (`start_job`) y `pruebas/godot/probar_escena_estudio.gd`.

## 1. Objetivo y «Hecho cuando»

Un personaje traído al Estudio desde un `.gmolde` («Escena», M53) lleva sus piercings, como en el editor.
**Hecho cuando:** traer un proyecto con piercings deja en la vista un personaje con sus mallas `piercing_*`; el vivo
vuelve igual, también sus piercings (los suyos o ninguno); un proyecto sin piercings se trae como hoy.

## 2. Causa

`StudioCast._put` copia lo que hace `PresetFile.apply` (estilo, aspecto, ojos, líneas y valores) pero se salta
`view.set_piercings(...)`. El principal sí los lleva: `start_job` → `view.start_export` ya hornea `piercing_meshes`.
Como `_snapshot` guarda el preset del vivo con sus piercings (`PresetFile.to_dict` usa `view.piercings`), arreglar
`_put` arregla también la vuelta (`_restore` usa `_put`).

## 3. Archivos

- `godot/app/studio_cast.gd`: en `_put`, `view.set_piercings(preset.get("piercings", []))` después de `apply_style` y
  antes de `set_values` (que los recoloca sobre las formas), igual que en `PresetFile.apply`. Una línea y su comentario
  en la cabecera.
- `pruebas/godot/probar_escena_estudio.gd`: en `_check_studio`, el vivo lleva antes 1 piercing y el proyecto traído
  otro distinto (se escribe en `_project_with_hair`, campo `piercings` del preset, con un tipo y punto de
  `piercings.json`). Comprobaciones nuevas:
  - «el traído lleva sus piercings»: el nodo traído tiene al menos una `MeshInstance3D` llamada `piercing_*`.
  - «el vivo vuelve igual» ya lo cubre (`_live_state` compara el preset en texto, que lleva `piercings`); se añade
    `view.piercing_meshes.size()` igual que antes.
- No se tocan: `body_view.gd`, `preset_file.gd`, el núcleo ni los límites de ninguna prueba.

## 4. Prueba

`(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_escena_estudio.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')`
y `probar_piercings.gd`. Control negativo: quitar la línea nueva de `_put` → «el traído lleva sus piercings» da FALLO.

## 5. Visto al escribirla (no entra en este paso)

Sospecha: `_put` no llama a `sync_line_colors`. Al medirlo, no era eso (`sync_lines` ya la llama): lo que falla es que
las prendas y accesorios puestos después no reciben el contorno elegido. Pasa a F115
(`F115_contorno_piezas_puestas_despues.md`).
