# M31 — Más animaciones: más clips y cargar los tuyos

> Ficha del 2026-12-09 (nivel: medio). Fila M31 del listado. Escrita tras leer `animation_set.gd`, `pose_retarget.gd`,
> `body_actions.gd`, `humanoide.json`, `FORMATO.md` (animaciones) y `blender/recortar_animaciones.py`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** más clips y poder añadir los tuyos, sin tocar el formato de proyecto ni los clips de serie.
**Hecho cuando:**
1. `datos/animaciones/UAL1_Extra.glb` trae 12 clips más (Quaternius UAL, CC0, ya en el repo en `pruebas/godot/`).
2. Botón «Más clips…» junto a la lista Animación: elige un `.glb` o `.gltf` y sus clips entran en la lista.
3. Un archivo no humanoide, sin animaciones, ilegible o con reposo que no es pose T da un aviso claro y no cambia nada.

## 2. Qué ya está y decisiones

- Antes: 5 clips fijos de `humanoide.json`; un solo esqueleto fuente (nombres Quaternius) y un `AnimationPlayer`.
- **Los 12 clips no salen de serie en la lista:** `probar_animaciones` (5 clips) y `probar_acciones` (10 filas) cuentan la
  lista; cambiarla pide tocar esas cuentas (PARA). Se cargan con el botón; el diálogo se abre en la carpeta del usuario,
  el pack está en `datos/animaciones/UAL1_Extra.glb`. Idea para el listado: meterlos de serie si se actualizan las cuentas.
- **Solo glTF.** `.fbx` en tiempo de ejecución: no comprobado en Godot 4.7 sin dependencias; no se hace.
- **No se guardan:** viven en la sesión (no se toca el formato de proyecto ni `user://`).

## 3. Archivos

- `godot/addons/creador/animation_set.gd` (`add_clips`, ~90 líneas), `godot/app/body_actions.gd` (botón + diálogo).
- Datos nuevos: `godot/datos/animaciones/UAL1_Extra.glb` (+ `.import` «keep»), hecho con `blender/recortar_animaciones.py`.
- Prueba nueva: `pruebas/godot/probar_mas_clips.gd`. Documentos: listado, PLAN, revisión visual, créditos.
- No se tocan: presets, manifiesto, malla, huesos, `humanoide.json`, límites.

## 4. Diseño

- Nombres de hueso: valen los del personaje (`Hips`, `LeftUpperArm`…) o los de la fuente (`pelvis`…). Se exigen 15 huesos
  principales; si faltan: «No es un esqueleto humanoide: faltan huesos como …».
- Reposo: cada hueso principal debe tener su giro global de reposo a menos de 25° del de la fuente (`REST_DEG`,
  PROVISIONAL; con pose A de 45° falla): «El reposo no es una pose T».
- Los clips se copian al reproductor existente con las pistas renombradas a la fuente y las posiciones multiplicadas por
  la razón de alturas de cadera (como `hips_ratio`). Se ignoran pistas de huesos sin pareja. Todos en bucle.
- Interfaz: un botón; la lista se rellena de nuevo y la fila elegida se conserva.

## 5. Prueba

`probar_mas_clips.gd`: Extra añade 12; clip nuevo suena y mueve el esqueleto; no repite ids; un glTF propio creado por
código (nombres humanoides) se añade y gira `spine_01`; `.json`, ruta falsa, cuerpo sin animaciones, esqueleto de 2
huesos y reposo en pose A se rechazan sin cambiar la lista; el botón añade 12 filas, el rango sigue al final y un archivo
malo avisa. Control negativo: `REST_DEG` 25 → 250 hace fallar «reposo que no es pose T».

## 6. Riesgos

Un archivo con otra escala de huesos o otro reposo parecido a T se ve distinto a un juego con IK; sin mapa de huesos
manual (Mixamo `mixamorig:` no se reconoce: se pide renombrar). Ideas: mapa de nombres, guardar los clips en el proyecto.

## M31b — Extra de serie y reposo como aviso (2026-12-09, decisiones del usuario)

- Los 12 clips de `UAL1_Extra.glb` se añaden al cargar el editor (`body_view._load_animations`); el núcleo no cambia. Lista: 22 filas. Ids `usuario_*`, sin choque; el proyecto no guarda el clip elegido.
- Cuentas aprobadas (2026-12-09, medida real 22): `probar_acciones` 10 → 22. `probar_animaciones` sigue en 5 (carga el .json directo).
- `REST_DEG` (25°, PROVISIONAL): ya no rechaza; `add_clips` carga y deja `warning` («puede verse torcido»), que «Más clips…» muestra. Se siguen rechazando archivo ilegible, sin animaciones y no humanoide.
- Prueba: `probar_mas_clips` (reposo con aviso; el botón no repite Extra). Control negativo: `REST_DEG` 250.
