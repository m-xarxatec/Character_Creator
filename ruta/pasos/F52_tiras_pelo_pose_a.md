# F52 — Tiras del pelo medidas en pose A al exportar

> Ficha del 2026-12-07 (nivel: fuerte: formato de lo exportado y física del pelo). Propuesta aprobada por el responsable
> (F33b §2.3): medir **solo las tiras** con el cuerpo exportado puesto en la pose A del editor; los choques, en pose T.
> Aprobado tocar la `.tscn` del pelo. **El `.glb` no cambia** (ni Blender, ni datos, ni malla, ni huesos, ni presets).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que long01 en la `.tscn` exportada se quede atrás al girar la cabeza como en el editor.
**Hecho cuando:** en `probar_pelo_proyecto_vacio`, long01 exportado (sin BoneMap) se acerca claramente a lo del editor
(hoy 257,7 frente a 288,3 mm); la trenza no empeora (quieta en pose T, cabeza y tronco como hoy); el `.glb` es idéntico
byte a byte (`sha256sum`) al de antes en `probar_pelo_proyecto_vacio`, `probar_pelo_exportado`,
`probar_fisica_por_peinado` y `probar_exportar`; lo de F33b (MOUNT, rutas sin «\»), F40 y F41 sigue igual.

## 2. Causa (F33b, medida)

`HairScene.measure` pone el simulador en el personaje exportado, que está en **pose T** (los brazos arriba). Las tiras
(cápsulas finas pegadas a la espalda, nuca y hombros, `HairPhysics._strip`) se sacan de la piel de `Spine`, `Chest`,
`UpperChest` y `Neck`; con los brazos en T esa piel se mueve (omóplatos y hombros) y las tiras salen en otro sitio.
Sin tiras: editor 271,3, exportado 269,9 mm. Medir **todo** en pose A deja la trenza quieta a 33 mm en pose T: no.

## 3. Archivos

- `godot/addons/creador/hair_scene.gd`: `read` guarda `pose_a` (giro global de pose T a pose A de cada hueso del
  editor); `measure` lo pasa en el ajuste `pose_a`.
- `godot/addons/creador/hair_physics.gd`: `attach` guarda el meta `pose_a`; `refit`, si lo hay, mide las tiras con el
  esqueleto en esa pose (y lo devuelve exacto a su pose); `_retreat`, `_inflate`, choques y radios, con la pose real.
- `pruebas/godot/probar_pelo_proyecto_vacio.gd`: caso nuevo long01 (sin BoneMap) frente al editor.
- Documentos: esta ficha, listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: `glb_exporter.gd`, `character_baker.gd`, `t_pose.gd`, `export_scene.gd`, `body_view.gd`, `blender/`,
  `datos/`, presets, límites existentes.

## 4. Diseño

1. `HairScene.read`: en el esqueleto del editor, como `CharacterBaker.prepare_bake` (en la misma llamada, y lo deja
   como estaba): pose = reposo (pose A) → globales A; `TPose.apply` → globales T. Por hueso (nombre):
   `giro = A.basis.orthonormalized() * T.basis.orthonormalized().inverse()` (giro del mundo; los ejes de los huesos
   del `.glb` cambian con `profile_axes`, el giro del mundo no). Solo cambian brazos, manos y dedos.
2. `HairPhysics.refit`: con `pose_a`, antes de las tiras guarda posición y giro de cada hueso, recorre los huesos de
   padre a hijo poniendo `global = Transform3D(giro * global_T.basis, padre_nuevo * (padre_T⁻¹ * origen_T))`, hornea
   puntos y globales para `_strip` y repone posición y giro guardados (exactos: el `.glb` no cambia). Las tiras van en
   el marco de huesos del tronco, que no giran: valen en pose T. `_retreat` las retira con la pose T real.
3. En el editor no cambia nada (sin `pose_a`).

## 5. Pruebas

- `probar_pelo_proyecto_vacio`: exporta también long01 (pack `makehuman`); en el proyecto vacío, sin BoneMap: carga sin
  avisos, quieto ≤ 2 mm (PE.4) y cabeza y tronco como el editor ≤ `LONG_DIFF_MAX_MM` (`# PROVISIONAL`, con la medida
  real). Medida de la trenza quieta, cabeza y tronco antes y después (sus límites, igual).
- Afectadas: `probar_pelo_exportado`, `probar_fisica_por_peinado`, `probar_exportar`, `probar_pelo_al_atacar`.
- `sha256sum` de los `.glb` antes y después: `pruebas/godot/salida/pelo_exportado/`, `salida/fisica_por_peinado/`,
  `pruebas/fase_3/salida/{t,a,b}/` y los de `probar_pelo_proyecto_vacio` (`F33_DEBUG=1` deja la carpeta).
- Control negativo: en `HairScene.measure`, no pasar `pose_a` (tiras en pose T) → falla «long01: cabeza como el editor».

## 6. Trampas

- Reponer la pose con los valores guardados, no deshaciendo el giro: si no, el `.glb` cambia por redondeo.
- `TPose.apply` en el editor: `read` va en `start_export`, en el hilo principal, como `prepare_bake`.
- `MeshBaker` encadena las poses locales él mismo: no depende de `get_bone_global_pose` (atrasado).

## 7. Resultado (2026-12-07)

| | Antes | Después |
| --- | --- | --- |
| long01 cabeza / tronco (editor 288,3 / 250,3) | 257,7 / 250,9 mm | 288,0 / 250,1 mm |
| long01 quieto | 0,00 mm | 0,00 mm (tiras: 24 → 23) |
| Trenza quieta en pose T | 0,00 mm | 0,00 mm (con y sin BoneMap) |
| Trenza cabeza / tronco (editor 116,6 / 133,1) | 116,5 / 132,1 mm | 116,5 / 134,2 mm |
| `.glb` (sha256) | — | idénticos: proyecto vacío (trenza, long01, sin pelo), `pelo_exportado`, `fisica_por_peinado`, `fase_3/salida/{t,a,b,prenda}` |

Pasan `probar_pelo_proyecto_vacio`, `probar_pelo_exportado`, `probar_fisica_por_peinado`, `probar_exportar` y
`probar_pelo_al_atacar` (medidas iguales). Límite nuevo `LONG_DIFF_MAX_MM` 5 mm (`# PROVISIONAL`). Control negativo:
sin `pose_a` en `measure` → «long01: cabeza como el editor 257,7 frente a 288,3 mm» (1 FALLO).
