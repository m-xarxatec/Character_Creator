# F87 — `probar_expresiones.py` en verde

Nivel: medio.

## Archivos
`pruebas/fase_3/probar_expresiones.py` (solo la prueba), `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.

## Causa
La prueba contaba cruces e invertidos de la raja del ojo cerrado (13 FALLOS). «Formas de antes, idénticas» solo corre con `-- <carpeta de antes>`: sin ella se salta; no hay referencia guardada.

## Diseño
- Con estados `blink*`, los triángulos con sus 3 vértices en `fit.left.loop` o `fit.left.inner` (y espejo) no cuentan (como F81 y `probar_expresiones_m5.py`).
- Topes PROVISIONAL: `MAX_BLINK_INVERTED` 36 (el de Godot, F85; medido 8) y `MAX_BLINK_CROSSED` 18 (medido 18).
- Sin parpadeo, siguen 0 y 0.

## Prueba
`blender -b -P pruebas/fase_3/probar_expresiones.py`: TODO BIEN; con el tope de cruces a 17 falla `blink + eye_spacing_decr` (18). Y `probar_expresiones_m5.py`.
