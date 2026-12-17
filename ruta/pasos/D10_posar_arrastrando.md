# D10 — Posar arrastrando manos y pies

> Ficha del 2026-12-17 (nivel: fuerte). Rama `trabajo-b`. Dos subpasos: D10a (núcleo y prueba) y D10b (Estudio).
> Aprobada 2026-12-17: 1a (círculos siempre), 2a (casilla «Mantener el giro», encendida), 3a (solo se estira el miembro).
> D10c (pedido del usuario, como el gizmo de Roblox), aprobado 2026-12-17: ejes del personaje, botones Mover | Girar.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** en el Estudio, arrastrar una mano o un pie y que el brazo o la pierna lo sigan (cinemática inversa de dos
huesos, IK).
**Hecho cuando:**
- D10a: con los límites apagados, la mano o el pie llega al punto pedido (≤ 1 mm) si está a su alcance; si no, el
  miembro se estira hacia él sin pasarse. El codo o la rodilla siguen doblándose hacia el mismo lado. Con la casilla de
  orientación, la mano o el pie no giran en el mundo. Vale con huesos largos o gruesos (D14).
- D10b: en el Estudio, un círculo en cada mano y cada pie; arrastrar desde uno mueve ese miembro en el plano de la
  pantalla. Arrastrar fuera de los círculos gira la cámara como siempre; un toque sigue eligiendo hueso.

## 2. Nivel de modelo

Fuerte: cálculo 3D nuevo (IK analítica) y entrada del ratón en la vista, con espejo y límites.

## 3. Contexto mínimo

- `godot/app/studio_view.gd`: `_posed_heads()` (posiciones encadenadas desde la pose: trampa de 10.3, no usar
  `get_bone_global_pose`), `_on_screen()`, `apply_limits()`, `follow_head()`, `pick_bone()`.
- `godot/app/studio_panel.gd`: `_on_view_input()` (toque elige hueso; arrastre de luz con `view.accept_event()`),
  `locked()` y `PoseTools.zone_of()` (partes bloqueadas), `frame` y `_draw_frame` (dibujo sobre la vista), `_sync()`.
- `godot/app/body_view.gd` `zone_at()`: el rayo con espejo (`at.x = size.x - at.x`).
- `godot/addons/creador/joint_limits.gd` `apply()`.

## 4. Archivos

**Se tocan:**
- D10a: se crea `godot/addons/creador/limb_ik.gd` y `pruebas/godot/probar_posar_arrastrando.gd`.
- D10b: `godot/app/studio_view.gd`, `godot/app/studio_panel.gd`; `probar_posar_arrastrando.gd` gana su parte del Estudio.
- Listado (D10), `PLAN.md`, `revision-visual.md`.

**No se tocan:** `pose_retarget.gd`, `world_pose.gd`, `joint_limits.gd`, `pose_file.gd` (la pose se guarda igual: solo
giros), el formato del `.gmolde`.

## 5. Diseño

### D10a — núcleo `LimbIK` (sin `app/`)

```gdscript
const ENDS := {"LeftHand": ["LeftUpperArm", "LeftLowerArm"], ...}   # 4 extremos: manos y pies
static func chain(skeleton, end: int) -> PackedInt32Array            # [superior, inferior, extremo] o vacío
static func posed_globals(skeleton) -> Array[Transform3D]            # encadenadas desde la pose (espacio del esqueleto)
static func reach(skeleton, end: int, target: Vector3, keep_end := true) -> float   # devuelve metros que faltan
```

1. Posiciones `a` (superior), `b` (inferior), `c` (extremo) desde `posed_globals`. Largos `l1 = |b − a|`,
   `l2 = |c − b|` (con D14 ya van escalados en el reposo horneado).
2. Distancia `d = |target − a|`, recortada a `[|l1 − l2| + 1 mm, (l1 + l2) × 0,999]`: al estirarse del todo no salta.
3. Lado del codo o la rodilla: `n` = la parte de `b − a` perpendicular a `c − a`. Si mide < 1 mm (brazo o pierna recta,
   como en la pose T), por defecto: codo hacia atrás (−Z del personaje) y rodilla hacia delante (+Z). Así el miembro
   no se dobla al revés.
4. Codo nuevo por el teorema del coseno: `b' = a + u·l1·cos α + p·l1·sin α` (`u` hacia el objetivo, `p` = `n`
   ortogonal a `u`).
5. Superior: el giro más corto de `b − a` a `b' − a`, aplicado a su base global y pasado a local
   (`set_bone_pose_rotation`). Luego el inferior, igual, de `c − b'` a `objetivo − b'`.
6. Con `keep_end`, el extremo recupera la base global de antes (la mano no gira). Sin él, gira con el antebrazo.
7. Solo giros: la cadera y los demás huesos no se mueven. La pose sigue siendo la de siempre y se guarda igual.

### D10b — Estudio

`studio_view.gd`:
```gdscript
func handles() -> Dictionary            # extremo → píxel en la vista (con espejo); solo los que se ven
func pick_handle(at: Vector2) -> int    # el extremo a ≤ HANDLE_PX (24, como PICK_PX), o −1
func drag_end(end: int, at: Vector2) -> void
```
`drag_end`: rayo de la cámara por `at` (con espejo, como `zone_at`) contra el plano paralelo a la pantalla que pasa por
el extremo al empezar el arrastre; el punto, al espacio del esqueleto; `LimbIK.reach`; `apply_limits()`;
`follow_head()`.

`studio_panel.gd`: en `_on_view_input`, al pulsar sobre un círculo empieza el arrastre (y `view.accept_event()` en
pulsar y mover, para que la cámara no gire); al soltar acaba. Si la parte del miembro está bloqueada (`locked()`), no
se arrastra y el mensaje lo dice. Los círculos se dibujan en `frame` (`_draw_frame`), con el color de acento del
tema; el del extremo arrastrado, relleno. Al acabar, `_sync()` (los deslizadores del hueso elegido). Casilla
«Mantener el giro de manos y pies» (encendida) junto a la lista de huesos.

## 6. Prueba

`probar_posar_arrastrando.gd` (sin ventana, `--path godot`, entra en el Estudio como `probar_estudio.gd`):
- D10a, límites apagados, cuerpo neutro y uno con brazos y piernas largos (D14): 4 extremos × 6 objetivos a su
  alcance → error ≤ `REACH_MM` 1 mm (PROVISIONAL). Objetivo lejos → el extremo en la recta hacia él, a `l1 + l2` del
  superior (± 1 mm). El codo/rodilla del lado de antes (producto con `n` > 0). Con `keep_end`, base global del
  extremo igual (≤ 0,01°). El resto de huesos sin tocar (rotación idéntica).
- D10b: `drag_end` con un píxel calculado con `_on_screen` del punto deseado → el extremo cae en ese píxel (≤ 1 px);
  con espejo, igual. `pick_handle` en el píxel de la mano → la mano; lejos → −1. Con «Brazo derecho» bloqueado, el
  arrastre no cambia nada.

Detecta el fallo: sin el paso 6 (`keep_end`), falla «la mano no gira»; con `p` cambiado de signo, falla «codo del
mismo lado»; sin el espejo en el rayo, falla la parte con espejo.
Siguen pasando `probar_estudio`, `probar_estudio_pestana` (con ventana), `probar_poses` (M12), `probar_limites`.

## 7. Trampas conocidas

- `get_bone_global_pose` no se actualiza a mitad de cálculo (10.3): encadenar las poses locales.
- La cámara puede estar en espejo (`camera.mirrored`): el píxel se da la vuelta antes del rayo y después de proyectar.
- Con límites encendidos, `apply_limits()` puede dejar la mano algo lejos del cursor: es lo esperado (la prueba de
  precisión va con los límites apagados).
- La mano que agarra algo (M38): sus dedos no cambian, porque solo se giran brazo y antebrazo.
- No se usa `TwoBoneIK3D` ni otro `SkeletonModifier3D` de Godot: no está comprobado en 4.7.2 y además movería la pose
  solo al dibujar, no la que se guarda.

## 8. Juicio visual

En el Estudio, con el cuerpo neutro y uno de brazos largos: arrastrar cada mano y cada pie, de frente y de lado, y
también con la cámara en espejo. ¿El codo y la rodilla se doblan de forma natural? ¿Hay saltos al estirar del todo?
¿Se ve bien la mano con «Mantener el giro» encendida y apagada?

## 9. Si te atascas

- Si el codo salta de lado cerca del brazo recto, usar siempre el lado por defecto mezclado con `n` según su largo.
- Si el plano de arrastre se queda casi de canto (cámara de lado al miembro), es el de la pantalla: no puede pasar.
- Si `accept_event()` no frena el giro de la cámara al pulsar, mirar cómo lo hace el arrastre de luces (M52).

## 10. D10c — Gizmo de flechas y anillos

**Objetivo:** mover la mano o el pie elegido por un solo eje (flechas) y girarlo (anillos), sin girar la cámara.
**Hecho cuando:** al tocar un círculo, el extremo queda elegido y sale encima `TransformGizmo` (el de las piezas
rígidas, 13.1a) con los ejes del personaje (roja a su lado, verde arriba, azul hacia donde mira). En «Mover»,
arrastrar una flecha lleva el extremo por ese eje (LimbIK); en «Girar», los anillos giran solo el extremo, con sus
límites. Un toque fuera del personaje quita la elección. Una parte bloqueada no se mueve.

**Archivos:** `limb_ik.gd` (`turn_end`), `studio_view.gd` (`end_frame`, `move_end`, `turn_end`), `studio_panel.gd`
(gizmo, botones «Mover | Girar», elección), `transform_gizmo.gd` (espejo) y `probar_posar_arrastrando.gd`.

**Diseño:**
1. `LimbIK.turn_end(skeleton, end, axis, radians)`: giro en el espacio del esqueleto aplicado a la base global del
   extremo, pasado a local.
2. `StudioView.end_frame(end)` → `Transform3D(ejes del esqueleto, extremo en el mundo)`: lo que dibuja el gizmo.
   `move_end(end, eje, metros, keep_end)`: objetivo = extremo + eje × metros → `LimbIK.reach`; `turn_end(end, eje,
   radianes)`. Los dos con `apply_limits()` y `follow_head()`.
3. Panel: el gizmo se crea en `setup` dentro de `view.viewport` (después de la cámara: recibe la entrada antes) y se
   muestra solo con un extremo elegido; `moved_by` → `move_end`, `turned_by` → `turn_end`, `released` → `_sync()`.
   Cerca del centro (círculo) manda el arrastre libre de D10b; las flechas y los anillos quedan fuera de él.
4. Espejo: `TransformGizmo` lee la entrada volteada si la cámara está en espejo (antes cogía el asa del otro lado; vale
   también para las piezas rígidas).

**Prueba:** en `probar_posar_arrastrando.gd`: `move_end` por cada eje → el extremo se mueve ese eje (≤ 1 mm) y nada en
los otros; `turn_end` → el extremo gira ese ángulo (≤ 0,01°) y no se mueve; el panel: tocar el círculo muestra el
gizmo y un toque fuera lo quita; con espejo, `TransformGizmo` coge el asa bajo el ratón. Siguen pasando `probar_gizmo`
y las del Estudio.
