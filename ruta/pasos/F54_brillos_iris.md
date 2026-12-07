# F54 — Prueba de brillos del iris

> Ficha del 2026-12-07 (nivel: medio). Pedido: arreglar el FALLO antiguo de `probar_iris` («los brillos caen del mismo lado»), visto en F35.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que `probar_iris` mida los brillos de forma que valga con `shine_follow` (OV.1).
**Hecho cuando:** `probar_iris` da TODO BIEN, con control negativo, y no cambia ningún límite ni el shader.

## 2. Archivos

- Tocado: `pruebas/godot/probar_iris.gd`. Documentos: listado, `PLAN.md`.
- No se tocan: `eye_layers.gdshader`, `eye_mesh.gd`, límites existentes, exportador, malla, huesos.

## 3. Causa

La prueba se escribió con brillos fijos (AC.5); con `shine_follow = 1` (OV.1) y la luz de la prueba de frente (0, 0, 1) el reflejo cae justo en el centro del iris en los dos ojos, así que «el lado» que mide la prueba es ruido (izquierdo −1, derecho +1). No hay error en `light_shine`: con una luz de lado, el reflejo cae del mismo lado en los dos ojos (se comprobó con el shader original).

## 4. Arreglo

`_check_shine` se ejecuta dos veces: brillos fijos (`shine_follow = 0`, la AC.5 original) y brillo que sigue a una luz de lado (`shine_follow = 1`, `light_world` = (−0,4; 0,3; 0,86)). Mismos límites (radio ≤ 12 %, dentro del iris, mismo lado).

## 5. Pruebas

`probar_iris` (con ventana): TODO BIEN. Control negativo: espejar la luz solo en el ojo derecho → «caen del mismo lado» falla.
