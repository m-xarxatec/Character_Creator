# F12 — Física por peinado

> Ficha del 2026-12-06 (nivel: fuerte). Sigue a PE.4c y PE.5. Ampliación pedida: que el pelo largo atraviese menos el cuerpo.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** cada peinado puede traer en `pack.json` su rigidez, rigidez de la punta, arrastre y gravedad; sin nada, los de hoy. Y el pelo largo entra menos en la cabeza, el cuello, los hombros y la espalda.
**Hecho cuando:** `probar_fisica_por_peinado.gd` da TODO BIEN (lee la trenza, sin valores igual que hoy, con otro arrastre otro movimiento, long01 y trenza entran poco en la piel al inclinar la cabeza y girar el tronco), `probar_fisica_pelo`, `probar_traspaso_pelo`, `probar_pelo_exportado`, `probar_muelle`, `probar_piezas`, `probar_packs` y `probar_ventana` siguen bien sin tocar sus límites, y los dos controles negativos saltan.

## 2. Nivel de modelo

**Fuerte** (física y colisiones de `SpringBoneSimulator3D`).

## 3. Archivos

- `godot/addons/creador/hair_physics.gd` (núcleo): `settings_of(card)`, `_inflate` y la «piel» de cada choque en `_fit`.
- `godot/app/body_view.gd`: `attach(…, HairPhysics.settings_of(card))` al poner un peinado.
- `godot/addons/creador/hair_scene.gd` (aprobado 2026-12-06): `read` guarda los «ajustes» del peinado y `measure` los pasa: la `.tscn` exportada los lleva.
- `pruebas/godot/probar_fisica_pelo.gd`: límite aparte con Cabeza ×2,5, 13 mm (aprobado 2026-12-06; medido 12,6 con choques en los brazos).
- `godot/packs/claude_pelo/pack.json` y `assets_3d_codex/claude_pelo/generar_cabello.py`: la trenza, `"fisica": [{"arrastre": 0.6}]`.
- Prueba nueva `pruebas/godot/probar_fisica_por_peinado.gd`.
- No se tocan: `hair_chains.gd`, malla, huesos, límites de otras pruebas.

## 4. Diseño

- **Valores:** `"fisica"` ya existía (lista, ARQUITECTURA §6). La primera entrada **sin** `raiz` vale para todas las cadenas (las crea el núcleo): `rigidez`, `rigidez_punta`, `arrastre` (= `freno`) y `gravedad`, recortados a un rango sano. Lo que falta sale de `DEFAULTS`.
- **No atravesar (choques nativos de Godot, `SpringBoneCollisionSphere3D/Capsule3D` ligados a huesos):** hoy los choques quedan dentro de la piel (percentil 0,25) para no tocar el pelo quieto. Nuevo `_inflate` en `refit`: cada choque crece hasta su «piel» (cápsulas: percentil 0,6; cabeza: la esfera que cabe en su caja, centrada en ella) **mientras ningún punto del pelo quieto quede a menos de la holgura**. Sale de los huesos y vértices del cuerpo (vale para otras especies) y sigue a Proporción/Altura porque se mide en cada `refit`.
- Cápsulas en lo alto de los brazos (`LeftUpperArm`, `RightUpperArm`): long01 al correr, 38 → 8 mm. Con Cabeza ×2,5 entra 12,6 mm en ellas: límite de ese caso a 13 mm (aprobado).
- Probado y descartado: ajustar rigidez/gravedad para frenar el atravesado (no mejora de forma clara).

## 5. Pruebas y controles negativos

Ver cabecera de la prueba. Controles: sin `_inflate` (long01 32,5 mm, trenza 33,9 → fallan); `settings_of` que devuelve `{}` (4 fallos); `measure` sin los «ajustes» (la `.tscn` sale con arrastre 0,4 → falla).

## 6. Trampas y pendientes

- Godot solo prueba el choque en las articulaciones y con un paso por fotograma: un brazo rápido puede cruzar el pelo.

## 7. Fuentes

- https://docs.godotengine.org/en/latest/classes/class_springbonecollisionplane3d.html — choques de Godot (esfera, cápsula, plano infinito, `inside`); orden de la lista de choques.
- https://github.com/vrm-c/vrm-specification/blob/master/specification/VRMC_springBone_extended_collider-1.0/README.md — VRM: choques «dentro» y plano para limitar por dónde va el pelo (idea, sin código).
- https://forum.godotengine.org/t/springbonecollision-and-its-limitations/139431 — los choques de spring bones son solo contra el mismo esqueleto.
