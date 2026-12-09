# M36 — Zonas de daño al exportar

> Ficha del 2026-12-09 (nivel: medio). Fila M36 del listado. Escrita tras leer `glb_exporter.gd`, `sockets.gd`,
> `export_scene.gd`, `godot/app/body_view.gd` (`start_export`) y `godot/app/body_actions.gd` (diálogo de exportar), y
> tras probar en Godot 4.7.2 la ida y vuelta por glTF de cada tipo de cuerpo físico.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que el juego sepa dónde le dan al personaje (cabeza, torso, brazo…), con una forma de choque por zona
que sigue la animación.
**Hecho cuando:**
1. El diálogo de exportar tiene la casilla «Zonas de daño», apagada por defecto.
2. Apagada, el `.glb` sale **idéntico** (bytes) al de antes.
3. Encendida, hay una forma por zona (16), hija del hueso de su zona, con nombre claro (`zona_cabeza`, `zona_brazo_l`…),
   ajustada a la malla del personaje (crece con la Altura).
4. Al leer el `.glb` otra vez en Godot salen como cuerpos con su `CollisionShape3D`, colgados del hueso correcto.

## 2. Decisión del formato (propuesta, ya medida)

**Extensión glTF `OMI_physics_body` + `OMI_physics_shape`, cuerpo cinemático (`AnimatableBody3D`)**: es la que Godot
4.x escribe y lee solo (`GLTFDocumentExtensionPhysics`), es un estándar abierto que otros motores pueden leer con su
importador OMI, y no necesita nombres especiales.

Medido en Godot 4.7.2 (ida y vuelta con `GLTFDocument`):
- `AnimatableBody3D` → `"motion": {"type": "kinematic"}` + `"collider": {"shape": n}` → vuelve `AnimatableBody3D` con su
  `CollisionShape3D` (esfera, cápsula y caja). `StaticBody3D` y `RigidBody3D`, igual.
- `Area3D` → `"trigger": null` en la forma: **se pierde la forma** al volver (fallo del exportador de Godot). No se usa.
- Sufijos `-col`/`-colonly`: solo los entiende el importador de escenas de Godot, sobre mallas, y crea cuerpos
  estáticos. Descartado.
- Con la casilla apagada no se añade ningún nodo: el exportador no escribe la extensión.

## 3. Archivos

- Nuevo: `godot/addons/creador/damage_zones.gd` (núcleo, sin interfaz).
- Tocados: `glb_exporter.gd` (parámetro `damage` en `build`, `prepare` y `start`; `finish` las añade),
  `godot/app/body_view.gd` (`start_export(…, damage)`), `godot/app/body_actions.gd` (casilla del diálogo).
- Prueba nueva: `pruebas/godot/probar_zonas_dano.gd` (escribe `pruebas/fase_3/salida/zonas_dano/`).
- Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: malla, huesos, presets, manifiesto, formato del proyecto, `sockets.gd`. El lote (F11) sigue sin zonas.

## 4. Diseño

1. `DamageZones.ZONES`: id, hueso, hueso de la punta (eje de la cápsula), forma y huesos cuyos vértices la miden.
   16 zonas: `cabeza` (esfera, Head), `cuello` (cápsula, Neck), `torso` (cápsula, Chest: Spine, Chest, UpperChest,
   hombros), `cadera` (cápsula, Hips) y por lado (`_l` = Left, `_r` = Right): `brazo`, `antebrazo`, `muslo`, `pierna`
   (cápsulas), `mano` (caja, con los dedos) y `pie` (caja, con los dedos del pie).
2. `DamageZones.add(character, arrays)` en `finish` (si `job["damage"]`): cada vértice del cuerpo es de la zona de su
   hueso con más peso. En el marco del hueso en reposo (pose T horneada, ya con los deslizadores):
   - caja: la caja de sus vértices;
   - esfera: centro de la caja y radio = la mitad del lado mayor;
   - cápsula: eje = del hueso a su punta; radio = media de los dos semiejes de la caja en el plano perpendicular; alto =
     el largo de la caja en el eje (mínimo 2 × radio).
3. Nodos: `BoneAttachment3D` `zona_<id>_attachment` (hijo del esqueleto, `bone_name`) → `AnimatableBody3D` `zona_<id>`
   → `CollisionShape3D` `zona_<id>_forma` con la forma y su posición. Como los anclajes (`sockets.gd`).
4. Interfaz: opción de `FileDialog` «Zonas de daño», apagada (índice 0), como «Borrar la piel tapada» (M14).

## 5. Prueba (`probar_zonas_dano.gd`, sin ventana)

- Apagada: el `.glb` igual byte a byte que con el código de antes (comprobado una vez a mano contra un `.glb` exportado
  antes del cambio) y, en la prueba, igual al de «encendida y luego quitando las zonas» (las zonas solo añaden nodos).
- Encendida: 16 zonas, cada una colgada del hueso de su tabla, con su tipo de forma; cada forma contiene el centro de
  sus vértices y al menos `INSIDE_MIN` = 0,75 de ellos (PROVISIONAL; medido: cajas 100 %, cabeza 93 %, cápsulas
  76,5–88 %, la peor la cadera). Con Altura al máximo crecen las 16 y la cabeza sube (1,553 → 1,786 m).
- Releída con `GLTFDocument`: 16 `AnimatableBody3D` con `CollisionShape3D` y forma, bajo un `BoneAttachment3D` del hueso
  correcto; el JSON lleva `OMI_physics_body`.
- Control negativo (hecho): el hueso con menos peso en `_points_by_bone` → «dentro de su forma» y «una forma por zona»;
  caja de tamaño fijo en `_fit` → «dentro de su forma» en manos y pies.
- Además: `probar_exportar.gd` y `probar_exportar_hilo.gd` (exportación de siempre).

## 6. Riesgos

- Las formas son de la pose T: al animar, cada una sigue a su hueso (no se deforma). Hombros y codos quedan
  aproximados; es lo normal en un juego.
- La ropa y el pelo no cuentan: las formas son del cuerpo.
- `for_blender` (huesos sin los ejes del perfil): el eje de la cápsula se calcula hacia la punta, no se supone el eje Y.
