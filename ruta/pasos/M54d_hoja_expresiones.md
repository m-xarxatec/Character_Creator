# M54d — Hoja de expresiones

> Ficha del 2026-12-10 (nivel: medio). Fila M54d del listado. Necesita M13 (hoja de giro) y M54c.

## 1. Objetivo y «Hecho cuando»

Botón «Guardar hoja de expresiones (PNG)» en el Estudio, junto a la hoja de giro: la cara de frente con cada expresión
VRM en una rejilla de un solo PNG. Hecho cuando la prueba comprueba 11 celdas, el tamaño de la hoja, que cada celda
difiere de la neutra, y que al acabar vuelven las formas, la pose y el parpadeo automático de antes.

## 2. Diseño

Decisiones clave (una frase cada una):
- **Se cambian las formas del horneado del Estudio** (ya llevan las expresiones VRM con su nombre, paso 9.7.3, y las que
  abren la boca ya llevan el giro de `Jaw`), así que vale igual en PC y Android: el botón sale en las dos y el tope de lado
  es el de siempre (`_save` → `fit_side`, F90).
- **Sin nombres en las celdas**: `Image` no escribe texto; el orden es fijo y está en `StudioPhoto.EXPRESSION_CELLS`.
- **Encuadre**: cámara ortográfica de frente (+Z), centrada entre los ojos (`LeftEye`/`RightEye`) y con alto
  `FACE_SPAN` × la distancia entre ojos (así vale para todas las edades). Sin escena ni otros personajes (como las capas).

- **Núcleo** `studio_photo.gd`: `EXPRESSION_CELLS` (neutra, happy, angry, sad, surprised, blink, aa, ih, ou, ee, oh),
  `EXPRESSION_COLUMNS := 4`, `grid(views, columns) -> Image` (recorte común como `sheet`, filas y columnas con
  `SHEET_GAP`); `sheet(views)` pasa a ser `grid(views, views.size())` (misma imagen).
- **Estudio** `studio_view.gd`: `save_expressions(path, scale)`: apaga `view.life_on`, guarda los pesos de las formas,
  pone cada expresión (`blink` = `blinkLeft` + `blinkRight`) en todas las mallas que la tienen, dibuja cada celda
  (`_render`, `_pixel`) y lo devuelve todo como estaba. `_face_camera()`.
- **Panel** `studio_panel.gd`: `save_expressions()` y el botón.

## 3. Archivos

`godot/addons/creador/studio_photo.gd`, `godot/app/studio_view.gd`, `godot/app/studio_panel.gd`,
`pruebas/godot/probar_hoja_expresiones.gd` (nueva), `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.
No se tocan: `.gmolde`, `.glb`, presets, manifiesto, malla base, huesos, formas de expresión.

## 4. Pruebas

`DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_hoja_expresiones.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')`
Además `probar_foto_estudio.gd` y `probar_formatos_vineta.gd` (la hoja de giro usa ahora `grid`).
Que detecta el fallo: no poner la expresión en las mallas → fallan «celda X distinta de la neutra».
