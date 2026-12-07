# F48 — Prueba de pose fija

> Ficha del 2026-12-07 (nivel: medio).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que `probar_acciones` deje de fallar en «una pose fija no cambia con el tiempo».
**Hecho cuando:** `probar_acciones` da TODO BIEN y la prueba sigue detectando una pose que se mueve de verdad.

## 2. Causa (una frase)

El fallo era de la prueba: `StaticPose` no cambia nada con el tiempo; lo único que se movía eran `LeftEye` y `RightEye`,
porque la mirada (`_update_gaze`) los orienta en cada fotograma y la prueba medía la pose antes del primer fotograma
(y tras `set_values`, que deja los ojos en reposo hasta el siguiente). El error de «file.is_null()» del registro es el
de la prueba «una ruta mala da error» (esperado, no es el fallo). La pista de `get_bone_global_pose` no era la causa.

## 3. Archivos

- `pruebas/godot/probar_acciones.gd`: un `view._process(0.0)` antes de medir la pose fija y otro tras devolver el deslizador.
- **No se tocan:** `static_pose.gd`, `body_view.gd`, ningún límite ni expectativa.

## 4. Pruebas

`probar_acciones` TODO BIEN; también `probar_poses`, `probar_limites`, `probar_estudio_hilo`.
Control negativo (deshecho a mano): en `BodyView._process` girar un hueso cada fotograma con una pose fija en marcha
-> salta «una pose fija no cambia con el tiempo».
