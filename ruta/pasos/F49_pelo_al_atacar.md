# F49 — Mezcla de animaciones y pelo al atacar

> Ficha del 2026-12-07 (nivel: medio). Decisión del usuario (opción A): mezclar las animaciones al cambiar de clip en
> vez del empuje hacia atrás (probado y descartado, §5).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que al cambiar de clip (p. ej. «Reposo» → «Atacar» → «Reposo») la pose pase suave en ~0,25 s en vez de
saltar de golpe, para que el pelo largo no salga disparado contra la piel.
**Hecho cuando:** la prueba nueva mide un salto de pose al cambiar de clip mucho menor que los ~250 mm de hoy, la
penetración del pelo en «Atacar» antes y después queda anotada, un clip sin cambio sigue igual y siguen bien las
pruebas de pelo y de animación.

## 2. Diseño

- **Dónde:** en `PoseRetarget` (núcleo), no en el `AnimationPlayer`. Comprobado en 4.7.2: `AnimationPlayer.play(name,
  custom_blend)` mezcla, pero `seek` no corta la mezcla, y el informe del banco (`BodyView._pose_report`) muestrea el
  clip con `seek` justo al cambiarlo: saldría mezclado con el anterior. Mezclar a la salida del retarget deja igual el
  informe, el horneado de `ExportScene` y `AnimationSet`.
- `PoseRetarget.BLEND` (0,25 s, PROVISIONAL): el único valor. `start_blend()` guarda los giros locales del personaje y
  la posición de las caderas; `apply(delta)` aplica la pose nueva y, mientras dure, la mezcla con la guardada (`slerp`
  y `lerp`, peso `smoothstep`: empieza y acaba sin tirón). `stop_blend()` la corta. `apply()` sin `delta` no avanza la
  mezcla (informe, horneado).
- **Editor:** `BodyView.set_animation` llama a `start_blend()` solo de un clip a otro clip (no con poses fijas, «Rango
  de movimiento» ni «Sin animación»: ahí `stop_blend()`); `_process` pasa `delta` a `apply`.
- **Exportado (.tscn de F40):** no aplica: lleva un solo clip en bucle, sin cambios de clip. El `.glb` no cambia.
- Sin interfaz nueva.

## 3. Archivos

- `godot/addons/creador/pose_retarget.gd`: `BLEND`, `start_blend`, `stop_blend` y `apply(delta)`.
- `godot/app/body_view.gd`: las llamadas en `set_animation` y `_process`.
- `pruebas/godot/probar_pelo_al_atacar.gd` (nueva): long01 y trenza con «Reposo» → «Atacar» → «Reposo», sin y con
  mezcla (como `BodyView`): penetración de las articulaciones en la piel (la medida de `probar_fisica_por_peinado`),
  salto máximo de la pose del cuerpo entre fotogramas al cambiar de clip, y «Caminar» sin cambio de clip igual con y
  sin el código de la mezcla.
- **No se tocan:** `animation_set.gd`, `export_scene.gd`, `hair_*.gd`, datos de animación, presets, límites de otras pruebas.

## 4. Pruebas

`probar_pelo_al_atacar` (nueva), `probar_fisica_por_peinado`, `probar_pelo_exportado`, `probar_pelo_proyecto_vacio`,
`probar_acciones`, `probar_poses`.
Control negativo (deshecho a mano): `BLEND` sin efecto (`start_blend` que no guarda nada) → salta «sin saltos al cambiar».

## 5. Opción descartada: empuje hacia atrás

Medido con la prueba nueva: sin empuje long01 27,4 mm y trenza 49,5 mm; con `external_force` hacia −Z del personaje
(0,02 / 0,1 / 0,3) o de la cabeza (0,03 / 0,1): long01 27,5–33,9 mm, trenza 45,9–48,6 mm. No baja: en long01 entra la
3.ª articulación de una cadena, encima de la cabeza, donde la fuerza no llega; en la trenza, a los lados y detrás del
cuello, también tras el ataque (al volver a «Reposo» la pose saltaba ~250 mm en un fotograma).

## 6. Resultado

Medido con `probar_pelo_al_atacar` (Reposo → Atacar → Reposo):
- Salto de un hueso del cuerpo al cambiar de clip (3 fotogramas desde el cambio), empezar/acabar: sin mezcla
  423,5/392,6 mm, con mezcla 30,2/22,1 mm (límite 40 mm, PROVISIONAL). El pelo, en los 15 fotogramas siguientes:
  248,6/253,0 → 32,2/43,7 mm (long01) y 247,5/252,1 → 22,5/29,0 mm (trenza).
- Pelo en la piel al atacar: long01 27,4 → 27,1 mm; trenza 49,5 → 46,4 mm. **No baja claramente**: en long01 entra
  dentro del golpe (no al cambiar de clip). Falta decidir (opción B, rigidez cerca de la raíz, sin hacer).
- «Caminar» sin cambio de clip: puntas iguales (0,000 mm); entra 10,8 (long01) y 27,9 mm (trenza), como antes.
- Control negativo: `start_blend` sin poner `blend_left` → 2 FALLOS (423,5 mm). Pasan también
  `probar_fisica_por_peinado`, `probar_pelo_exportado`, `probar_pelo_proyecto_vacio`, `probar_acciones` y `probar_poses`.
