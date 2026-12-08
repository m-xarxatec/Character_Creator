# M12 — Poses: biblioteca, espejo, mezcla, partes bloqueadas y gestos de mano

> Ficha del 2026-12-08 (nivel: fuerte). Fila M12 del listado. Sigue a M11 (`M11_estudio_poses.md`, D73). Escrita tras
> leer `pose_file.gd`, `world_pose.gd`, `joint_limits.gd`, `datos/animaciones/limites.json`, `app/studio_panel.gd`,
> `app/studio_view.gd`, `app/bone_labels.gd`, `probar_estudio_pestana.gd` y `probar_estudio.gd`.

## 1. Objetivo y «Hecho cuando»

Dentro de la pestaña **Estudio** (sin tocar las demás): una biblioteca de poses (de serie + del usuario) que se aplica
con un toque, espejo (izquierda → derecha, derecha → izquierda y completo), mezcla de dos poses con un deslizador,
partes bloqueadas y gestos de mano (puño, abierta, señalar, paz) para cada mano. Todo con botones, casillas y
deslizadores: vale con el dedo (Android). Hecho cuando la prueba nueva pasa y siguen en verde `probar_estudio_pestana`,
`probar_limites`, `probar_ventana` y la autoprueba.

## 2. Diseño (una frase cada decisión)

1. **Núcleo `pose_tools.gd`** (nuevo, en `addons/creador/`, sin interfaz): todo se calcula sobre **giros propios**
   (lo que gira cada hueso respecto a su padre, desde la pose T, en los ejes del personaje, como `JointLimits`):
   `own_turns(esqueleto, deltas)` pasa los giros en el mundo de `WorldPose` a giros propios (todos los huesos) y
   `world_deltas(esqueleto, propios)` los devuelve (solo los que giran). El esqueleto solo da nombres y padres.
2. **Partes (8):** cabeza (Head, Neck, Jaw, ojos), torso (Root, Hips, Spine, Chest, UpperChest), brazo izquierdo y
   derecho (Shoulder → Hand), mano izquierda y derecha (los 15 dedos) y pierna izquierda y derecha (UpperLeg → Toes).
   Lado = el del personaje (como `BoneLabels`).
3. **Bloquear** = la parte conserva sus giros propios: aplicar, mezclar, espejar y los gestos no la cambian (si el
   torso se mueve, un brazo bloqueado le sigue sin doblarse distinto). `merge(actual, nueva, bloqueadas)`.
   «Pose de reposo» y «Restablecer hueso» (M11) siguen igual: sin bloqueos.
4. **Espejo:** completo = `WorldPose.mirror` sobre los giros propios (cambia Left ↔ Right y refleja en X, que conserva
   el sentido de cada giro); de un lado al otro = solo los huesos `Left…` (o `Right…`) reflejados sobre el otro lado; el
   centro no cambia.
5. **Mezcla:** por hueso, `slerp(A, B, peso)` y, con límites encendidos, `JointLimits.clamp_turn` con su fila: el
   resultado siempre está en rango. Peso 0 = A y 1 = B. En la interfaz, dos listas (A y B) y un deslizador 0–1
   (paso 0,05) que aplica al moverse.
6. **Gestos:** tabla en el núcleo con los grados propios de los dedos de la mano izquierda (`z` = cerrar, −; `y` =
   separar; pulgar: `x` +, cierra hacia la palma, medido en el esqueleto real); la mano derecha usa el espejo
   (`JointLimits.dial_limit(..., false)` da la fila con `espejo`). Un gesto solo cambia los 15 dedos de esa mano.
   Abierta = dedos rectos (como la pose T); puño, señalar (índice recto) y paz (índice y corazón rectos y separados).
7. **Biblioteca:** `res://datos/poses/*.json` (de serie, viajan en el `.pck` con `datos/*`) + `user://poses/` (las del
   usuario, M11). `PoseFile.list(carpeta)` (la carpeta por defecto sigue siendo `user://poses`) y
   `PoseFile.library(de_serie)` (las de serie y luego las del usuario, con `mine`). Lista de toque
   (`ItemList`, un toque aplica con los bloqueos); las del usuario llevan «(mía)». Sustituye a la lista + «Abrir pose»
   de M11; `open_pose(nombre)` sigue abriendo las del usuario.
8. **Poses de serie (propias, sin terceros):** `brazos_abajo`, `brazos_en_jarra` y `saludo`, hechas con grados
   propios dentro de los límites de `limites.json` y guardadas con `PoseFile` (formato v1).
9. **Formato (D73):** no cambia (v1): la biblioteca, la mezcla y el espejo usan poses enteras; gestos y bloqueos no se
   guardan en el archivo.

## 3. Archivos

- Nuevos: `godot/addons/creador/pose_tools.gd`, `godot/datos/poses/{brazos_abajo,brazos_en_jarra,saludo}.json`,
  `pruebas/godot/probar_poses_estudio.gd`.
- Cambian: `godot/addons/creador/pose_file.gd` (`list(carpeta)`, `library`), `godot/app/studio_panel.gd` (biblioteca, espejo,
  mezcla, bloqueos y gestos).
- No se tocan: malla, huesos, `datos/humana`, `limites.json`, presets, formato del preset y del `.gmolde`, `.glb`,
  `world_pose.gd`, `joint_limits.gd`, `studio_view.gd`, `main.gd`, las otras pestañas, límites de pruebas existentes.

## 4. Prueba (`probar_poses_estudio.gd`, sin ventana, `--path godot`)

- Espejo completo dos veces = pose original; un brazo izquierdo subido, «izquierda → derecha», sube el derecho (mano
  derecha = la izquierda reflejada en X) y deja el izquierdo; «derecha → izquierda» con el izquierdo subido lo baja.
- Mezcla: 0 = A, 1 = B; 0,5 entre medias (cada hueso más cerca de A y de B que A de B) y dentro de límites; una B
  fuera de rango (codo hacia atrás) sale recortada.
- Bloqueo: con el brazo izquierdo bloqueado, aplicar, espejar y mezclar no cambian sus giros propios; lo demás sí.
- Gestos: puño baja las puntas hacia la palma (−Y) en las dos manos; abierta las devuelve a la pose T; señalar deja el
  índice recto; paz, índice y corazón; un gesto no toca la otra mano.
- Biblioteca: lista las 3 de serie y una del usuario; un toque aplica; las de serie son v1, abren y están en rango;
  una pose v1 escrita a mano abre.
- Control negativo: en `mirror_side`, no reflejar → falla «sube el derecho»; en `blend`, no recortar → falla «fuera de
  rango sale recortada»; en `merge`, ignorar bloqueos → fallan los de bloqueo; gesto con el signo cambiado → falla
  «puño hacia la palma»; `library` sin las del usuario → falla la biblioteca.

## 5. Juicio visual (del usuario)

Editor abierto, pestaña Estudio: tocar cada pose de serie, espejar, mover la mezcla, bloquear un brazo y aplicar otra
pose, poner cada gesto en cada mano. ¿Las poses de serie se ven naturales? ¿El espejo y los gestos salen como se espera?
