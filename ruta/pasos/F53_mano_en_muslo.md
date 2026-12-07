# F53 — Mano y dedos dentro del muslo al sentarse

> Ficha del 2026-12-07 (nivel: fuerte). Primera fase: ESTUDIO (sin tocar código, datos ni pruebas). Espera la decisión
> del responsable entre las opciones del §6; después se completa el diseño de la elegida y se trabaja con ella.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que en el clip «Sentarse» las manos se apoyen en el muslo sin hundirse en él, con cualquier cuerpo.
**Hecho cuando (si se elige la opción A):** con límites encendidos y apagados, neutro y todo a 1, en todo el clip, la
penetración mano–muslo de `probar_reservas_revisor` baja de 58–103 mm a ≤ 5 mm (`PROVISIONAL`), la mano no queda
separada del muslo más de 15 mm (`PROVISIONAL`), los otros clips no cambian y el control negativo salta.

## 2. Nivel de modelo

**Fuerte** (geometría de giros sobre el esqueleto, en cada fotograma).

## 3. Archivos (opción A; las otras, en su fila del §6)

- Nuevo `godot/addons/creador/hand_contact.gd` (núcleo, sin interfaz): muslo como cápsula medida al capturar; si un
  punto de la mano entra, gira el brazo (`UpperArm`) lo justo para dejarlo en la superficie.
- `godot/addons/creador/pose_retarget.gd`: lo llama tras el recorte de F22 (en `capture` mide, en `apply` corrige).
- Nueva `pruebas/godot/probar_apoyo_manos.gd`. `probar_reservas_revisor.gd`: bajar `PEN_LIMITS_*` a la medida nueva
  (cambio de límite: necesita aprobación con la medida real, regla 9).
- No se toca: `UAL1_Standard.glb`, `humanoide.json`, `limites.json`, malla, pesos, exportación (el `.glb` no lleva
  «Sentarse»: `ExportScene` hornea solo el primer clip, Reposo), `body_view.gd`.

## 4. Medidas del estudio (Godot 4.7.2, Linux; scripts temporales, no se guardan)

Método de F34 (`probar_reservas_revisor`, personaje exportado en pose T, mitad del clip): **reproducido igual**:
con límites 58,2 / 70,5 mm (neutro / todo a 1), sin límites 51,5 / 102,7 mm.

- **Cuándo:** todo el clip, no un instante. «Sentarse» es `Sitting_Idle_Loop` (bucle de 1,67 s, casi quieto). En 20
  instantes: neutro 58–59 mm siempre (1.157–1.224 vértices de mano a más de 5 mm); todo a 1, 69–73 mm (586–644).
- **Dónde:** las dos manos, y la mano entera, no solo las puntas. Neutro, mitad: palma, dorso y canto a la vez (mano
  izquierda: 91 de palma, 75 de dorso; dedos izquierdos 83 / 102 / 95; dedos derechos 650). El punto más hondo es
  `LeftHand` (la muñeca y la palma), a 15 mm del eje de un muslo de 54 mm de radio. Sin límites, en todo a 1, el peor
  es `RightThumbProximal`.
- **Segunda medida, dentro / fuera** (rayo hacia abajo contra las piernas; cuenta vértices de mano dentro):

  | Cuerpo, mitad de «Sentarse» | Vértices de mano dentro | Hondura máx. (aprox.) |
  | --- | --- | --- |
  | **Fuente**: maniquí `Mannequin` del mismo `UAL1_Standard.glb` | 591 de 1.264 (47 %) | 73 mm |
  | Neutro, con / sin límites | 1.757 / 1.964 de 3.622 (49 / 54 %) | 58 / 53 mm |
  | Todo a 1, con / sin límites | 1.421 / 1.817 (39 / 50 %) | 70 / 103 mm |

  Control: en «Reposo» (de pie) la fuente da 0 y el personaje 1–80 vértices (ruido del método por la entrepierna).
- **Proporciones** (brazo + antebrazo / alto de cadera): fuente 0,597; neutro 0,549; todo a 1 0,609. Muñeca sobre el eje
  del muslo: fuente 0,103 m; neutro 0,060 m; todo a 1 0,026–0,031 m. Deslizadores sueltos (`muscle`, `shoulder_muscle`,
  `arm_muscle` a 1): 54–58 mm, casi igual que el neutro.
- **Viabilidad de A** (girar `UpperArm` en el mundo, alejando la mano del eje del muslo, en la mitad del clip):
  neutro 9° → 31 mm, 12° → 15 mm, **15° → 0**; todo a 1 12° → 39 mm, 15° → 32 mm, **20° → 0**. 15° equivale a mover la
  mano unos 6 cm, lo mismo que la hondura.
- **Comprobado en 4.7.2:** existen `SkeletonModifier3D`, `IKModifier3D`, `TwoBoneIK3D` (métodos `set_root_bone`,
  `set_middle_bone`, `set_end_bone`, `set_target_node`, `set_pole_node`…) y `FABRIK3D` (`ClassDB.class_exists`). **NO
  VERIFICADO:** cómo encajan con el núcleo, que lee `get_bone_global_pose` justo después de `retarget.apply()`
  (`mesh_baker`, informe del 5.4, `StaticPose`): un modificador se aplica en la actualización del esqueleto.
- No medido aparte: la vista viva del editor (`species.skeleton`); usa la misma referencia (pose T) que la prueba.

## 5. Causa

**Sobre todo, la animación original:** el maniquí de Quaternius ya mete medio puño en su propio muslo en
`Sitting_Idle_Loop` (47 % de los vértices de la mano, ~7 cm). El retargeting solo copia giros, así que lo hereda. Las
proporciones cambian cuánto: con brazos relativamente más largos (todo a 1) llega a 103 mm. Los límites de F22 recortan
el giro de muñeca de la fuente (49–59° → 15°): en el neutro la hunden un poco más (52 → 58 mm) y en todo a 1 menos
(103 → 71 mm). Escalar el retargeting por proporciones no basta: aun con proporciones iguales, la fuente ya entra.

## 6. Opciones para el usuario

| | Opción | Qué hace | Coste | Riesgo | Archivos |
| --- | --- | --- | --- | --- | --- |
| **A** | **Apoyo de manos en el núcleo** | Tras copiar la pose, si la mano entra en el muslo (cápsula), gira el brazo lo justo para dejarla encima. Vale para cualquier cuerpo, clip y pose. | Medio-alto: ~100–150 líneas, 2 archivos + prueba | La mano puede temblar o deslizar entre fotogramas; la cápsula es más simple que la malla (puede quedar algún dedo dentro) | §3 |
| **B** | **IK de Godot** (`TwoBoneIK3D`) | Lo mismo, con el nodo de IK de Godot apuntando a un objetivo sobre el muslo. | Medio | NO VERIFICADO con el núcleo (horneado, informe, exportar leen la pose sin el IK); un nodo más en el esqueleto | `pose_retarget.gd`, `body_view.gd`, prueba |
| **C** | **Retoque fijo del clip** | En `humanoide.json`, un giro de brazo de más solo para «Sentarse» (15–20°). | Bajo: datos + ~15 líneas | Un ángulo no sirve para todos: el neutro necesita 15° y todo a 1 20°; en unos cuerpos la mano flotará y en otros seguirá dentro | `humanoide.json`, `FORMATO.md`, `pose_retarget.gd`, prueba |
| **D** | **Aceptarlo** | Apuntar que es un límite del clip CC0 (el maniquí original ya lo hace); la prueba de F34 sigue vigilando que no empeore. | Casi nada | Se sigue viendo en la vista previa (no se exporta: el `.glb` no lleva este clip) | listado, `PLAN.md` |

**Cómo se probaría A, B o C:** `probar_reservas_revisor` en todo el clip (no solo la mitad), neutro y todo a 1, con y
sin límites; `probar_apoyo_manos`: penetración ≤ 5 mm, separación ≤ 15 mm, otros clips bit a bit iguales, coste por
fotograma < 0,5 ms (`PROVISIONAL`). Control negativo: quitar la corrección → vuelve a 58 mm y salta.

**Recomendación:** la A, porque la mano entra por culpa del clip original y solo una corrección que mire el cuerpo real
sirve para todas las proporciones; si se prefiere no gastar ahora, la D.

## 7. Trampas

- `capture()` guarda la pose actual: el personaje tiene que estar en pose T (lo avisa F34).
- La corrección va **después** del recorte de F22: si va antes, el recorte de muñeca la deshace en parte.
- El radio del muslo cambia con el cuerpo (54 mm neutro, 77 mm todo a 1): medirlo en cada `capture()`, no fijarlo.
- La A no debe tocar los clips sin contacto (Caminar, Correr, Atacar, Reposo): solo actúa si un punto entra.
