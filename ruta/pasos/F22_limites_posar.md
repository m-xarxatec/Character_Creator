# F22 — Límites al posar

> Ficha del 2026-12-06 (nivel: fuerte). Va con el estudio de poses (M11; 10.3, cuya pestaña aún no existe) y con la
> nota «Límites de giro por articulación» de `10_proyecto_y_estudio.md` (rangos del 5.9, opción para desactivarlos).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que una articulación no se doble hacia donde no puede (muñecas, codos, rodillas, hombros, cadera, cuello,
columna, tobillos y dedos), con una opción para desactivarlo.

**Hecho cuando:** `probar_limites.gd` y `probar_estudio.gd` dan TODO BIEN, sus controles negativos saltan y
`probar_poses`, `probar_pose_mundo` y `probar_acciones` no tienen fallos nuevos.

## 2. Nivel de modelo

**Fuerte** (matemática de giros).

## 3. Archivos

- Nuevo `godot/datos/animaciones/limites.json`: la tabla (un solo sitio; de la especie humana). `godot/datos/FORMATO.md`: su formato.
- Nuevo `godot/addons/creador/joint_limits.gd` (núcleo, sin interfaz): `load_file`, `t_reference`, `apply`, `clamp_turn`, `degrees`.
- `godot/addons/creador/pose_retarget.gd` (`limits`, `limits_ref`) y `static_pose.gd` (argumento `limits`): el recorte, en el núcleo.
- `godot/app/body_view.gd`: `limits_on`, `joint_limits`, `set_limits()`, `pose_limits()`; `godot/app/body_actions.gd`: casilla «Límites».
- `godot/app/studio_view.gd`: `apply_limits()` (al entrar; quien gire un hueso la llama después), con el interruptor de la vista.
- Nueva `pruebas/godot/probar_limites.gd`; `pruebas/godot/probar_estudio.gd`: `_check_limits`.
- No se toca: malla, pesos, número de huesos, pose de reposo, exportación (el `.glb` no lleva animaciones), `rom.json`,
  `humanoide.json`, los archivos de animación.

## 4. Diseño

- **Giro propio** de un hueso = lo que gira respecto a su padre desde la pose T, en los ejes del personaje (X a su
  izquierda, Y arriba, Z al frente), como `StaticPose` y `rom.gd`: `own = ref[padre] · pose_local · ref[hueso]⁻¹`
  (`ref` = giros globales en T). Así no depende de los ejes locales de cada esqueleto: vale para el vivo (MakeHuman,
  referencia = su pose T) y el horneado (perfil de Godot, referencia = su reposo, que es la T).
- **Método: giro y balanceo.** El giro propio se parte en giro sobre el eje del hueso (`giro`: x brazo y mano, y pierna y
  tronco, z pie) y balanceo; el balanceo, como vector de giro (eje × ángulo), da flexión y desviación. Se recorta cada
  uno a su [mín, máx] y se monta otra vez (balanceo · giro). Elegido frente a ángulos de Euler: la rodilla y el codo pasan
  de 90° y Euler se bloquea ahí. Dentro del rango no cambia nada (bit a bit); recortar dos veces da lo mismo (< 0,004°).
  Un balanceo recortado no pasa de 179° (a 180° el giro y el balanceo se confunden).
- **Lado derecho:** la tabla es del izquierdo; el derecho se mira en espejo (x, −y, −z), como `rom.gd`.
- **Ejes comprobados en el esqueleto real** (`probar_limites`, girando el hueso y viendo su hijo, los dos lados): en T la
  palma mira abajo (el pulgar 100,7 mm delante del meñique); muñeca z− = flexión (dedos hacia la palma), y− = desviación
  radial; codo y− = flexión (antebrazo al frente); hombro z+ = subir; cadera x− = flexión; rodilla x+ = flexión; tobillo
  x+ = punta abajo; nudillo z− = cerrar; cintura y cuello x+ = adelante. En los ejes locales del vivo (MakeHuman) la
  flexión es: muñeca (0,73; −0,10; −0,68), codo (1; 0; −0,04), rodilla (1; 0,09; 0): por eso la tabla no usa ejes locales.
- **Rangos orientativos** (rango articular humano típico, redondeado; no comprobados contra una fuente concreta): muñeca
  flexión 80, extensión 70, radial 20, cubital 30, giro ±15; codo 0–145 (y ±10 de holgura de lado: girar con los anillos
  del mundo mezcla ejes, y con ±5 la pose de `probar_estudio` se recortaba 0,4°); rodilla 0–140 sin hiperextensión; el
  resto en `limites.json`. Sin límite: `Hips`, `Root`, pulgares (su eje no coincide con los del personaje), ojos y mandíbula.
- **Dónde se aplica** (decidido por el responsable, 2026-12-06): clips (`PoseRetarget.limits`, cada fotograma tras
  copiar la pose), poses fijas (`StaticPose.apply(..., limits)`, antes de apoyar los pies), estudio (`apply_limits`) e
  informe del 5.4 (mide lo que se ve). Un solo interruptor: `BodyView.limits_on` (casilla «Límites» junto a la lista
  Animación, encendida al empezar). **No** en «Rango de movimiento»: es un banco de deformación y barre más allá.
  Los archivos de animación y de pose no cambian: se recorta al usarlos.
- **Referencia encadenada:** la pose T de los límites se encadena desde los giros de pose (`t_reference(…, false)`),
  no con `get_bone_global_pose`: en `StaticPose` ese valor iba por detrás tras otra pose (giro de tronco salía recortado
  en los meñiques). La referencia propia de `StaticPose` y `PoseRetarget` no se toca.

## 5. Medidas (muñeca, grados, lado izquierdo; antes → después de recortar)

- caminar: radial 26 → 20. correr: radial 23 → 20 (mano derecha). atacar, mano derecha: cubital 68 → 30 y giro ±25 → ±15.
- sentarse: giro de la mano 49–59 → 15 y radial 40 → 20 (la fuente gira la palma en la mano, no en el antebrazo).
- reposo y las poses fijas del 5.2: dentro (no cambian).
- Codo de lado (z): correr 58–64 → 10; atacar 21–37 → 10 y flexión hacia atrás 22 → 0, giro −111 → −90; sentarse 26 → 10.
- Coste del recorte: 0,07 ms por fotograma (media de 200, 56 huesos).
- Con el interruptor apagado, los clips quedan como sin límites bit a bit.

## 6. Pruebas y controles negativos

`probar_limites` (vivo, sin ventana): ejes, recorte de muñeca a 150° → 80° medido con la geometría, rodilla a −20° → 0 y
a 170° → 140, 300 giros al azar (dentro y dos veces igual), pose T bit a bit, poses fijas sin cambio, clips antes/después.
Clips por `PoseRetarget.limits` en 40 instantes (todas las articulaciones en rango), apagado = igual bit a bit, coste
< 1 ms (`PROVISIONAL`); `StaticPose` con límites; en el editor, la casilla y Atacar (30° con, 67,6° sin).
`probar_estudio`: en el horneado, 150° sin límites y 80° con límites (y se guarda así). Controles: muñeca `"z": [-70, 80]`
→ falla «queda a 80°» (70°); `apply` sin recortar → fallan los clips y la muñeca (150°); `PoseRetarget` sin recortar →
fallan los clips y el editor; `set_limits` sin tocar el retarget → falla «apagar la casilla quita el recorte».

## 7. Trampas

- `RefCounted` ya tiene `reference()`: la función se llama `t_reference`.
- `Quaternion.angle_to` pierde ~0,04° en float cerca de 0: comparar con `degrees`.
- `rom.json` barre más allá de algunos límites (cadera abrir 60, tobillo −40, cuello ±70): no se recorta (es un banco de deformación).
