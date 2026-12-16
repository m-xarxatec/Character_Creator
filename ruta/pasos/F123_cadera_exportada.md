# F123 — La cadera se mueve en el clip exportado

> Ficha del 2026-12-17 (nivel: medio). Rama `trabajo-b`. Sin ventana.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que en el juego (la `.tscn` que sale con el `.glb`) los pies queden en el suelo como en el editor (D9).
**Hecho cuando:** el clip horneado lleva la posición de `Hips`, con él los pies quedan en su suelo (± 3 mm) y vale igual
con BoneMap (`motion_scale` distinto de 1).

Medido antes: el clip solo llevaba giros (decisión de F40, por `motion_scale`). En «Reposo», con piernas largas, los pies
quedaban a 74,7 mm de su suelo.

## 2. Archivos

- `godot/addons/creador/export_scene.gd` (`_bake` y el script SETUP), `godot/addons/creador/pose_retarget.gd`.
- Se crea `pruebas/godot/probar_cadera_exportada.gd`. Listado (F123), `PLAN.md`.

## 3. Diseño

1. `_bake` añade una pista de posición de `Hips` (la pose de PoseRetarget, en metros) junto a las de giro.
2. Godot multiplica las pistas de posición por `Skeleton3D.motion_scale` (comprobado en Godot 4.7.2). SETUP, en `_ready`,
   las divide por él; la animación se comparte entre copias de la escena: meta `gm_motion_scale` para hacerlo una vez.
3. Fallo encontrado en D9: `get_bone_global_pose` no se actualiza con el esqueleto fuera del árbol (comprobado), y la
   copia que hornea ExportScene está fuera. `PoseRetarget._global` encadena las poses locales; `_plant_feet` y
   `_lowest_foot` la usan para el personaje.
4. Con «Overwrite Axis» al importar cambian los reposos de los huesos; la cadera cuelga de `Root`, que no gira: no se ha
   probado en un proyecto vacío (sin ventana).

## 4. Prueba

`probar_cadera_exportada.gd` (sin ventana): pista de `Hips`; pies en su suelo con el clip puesto a mano (0,7 mm);
cadera igual con `motion_scale` 1, 2 y una segunda copia. Detecta el fallo: sin la pista, 74,7 mm; sin
`_undo_motion_scale`, la cadera sale al doble. Siguen pasando `probar_pies_animados` y las de animación, exportación y
pelo exportado (lista en `PLAN.md`).

## 5. Juicio visual

En un proyecto de Godot, abrir la `.tscn` exportada y jugar: en «Reposo», ¿los pies pisan el suelo? Con y sin BoneMap.
