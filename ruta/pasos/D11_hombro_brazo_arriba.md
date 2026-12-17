# D11 — Hombro con el brazo arriba (y abajo)

> Ficha del 2026-12-17 (nivel: fuerte, Opus 5.5 high). Fila D11 del listado: «La piel se hunde. Hace falta una forma que
> lo corrija». Escrita tras leer `t_pose.gd`, `mesh_baker.gd`, `export_scene.gd` (SETUP, D29), `probar_variante_t.gd`
> y la ficha 5.15, con medidas propias (scripts en el scratchpad, fuera del proyecto). Rama `trabajo-b`.
> **Decidido el 2026-12-17 (D82): 1c, 2b, 3a.** D11a = formas automáticas (arriba, abajo y adelante; 6 formas) en el
> `.glb`; D11b = repartir mejor los pesos, después y solo si las medidas lo piden.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la piel del hombro y la axila no se hunda al subir o bajar el brazo, sin que se note el arreglo.
**Hecho cuando:**
1. Con el brazo muy arriba o muy abajo, el hundimiento del §2 baja de ~13 mm a menos de 3 mm (PROVISIONAL).
2. Con el brazo en la T no cambia nada: malla y `.glb` en reposo idénticos (sha256 de la malla sin las formas nuevas).
3. Funciona en el editor (Estudio, poses y clips) y en el juego (`heroe.tscn`), con cualquier cuerpo de los deslizadores.
4. `probar_glb.gd`, `probar_exportar_juego` y las pruebas de pose siguen en verde.

## 2. Qué pasa (medido)

**Causa:** Godot deforma la malla con *skinning* lineal (LBS): un vértice que reparte su peso entre dos huesos que giran mucho
entre sí queda en la media de las dos posiciones, en la cuerda del arco, y se mete hacia dentro (el «colapso» clásico del
LBS). La referencia que conserva el volumen es el *skinning* de cuaternión dual (DQS). **Hundimiento** = cuánto queda el
LBS por dentro del DQS, a lo largo de la normal, en la zona de mezcla del hombro derecho (peso de `RightShoulder` +
`RightUpperArm` entre 0,3 y 0,97; sin antebrazo; 164 vértices; cuerpo neutro).

| Brazo, girado desde la T | Hundimiento máx. (todo el hombro) | Solo la cara de arriba | Vértices > 5 mm |
| --- | --- | --- | --- |
| 80° abajo (brazo pegado al cuerpo) | 13,2 mm | 8,2 mm | 31 |
| 40° abajo | 3,4 mm | 2,1 mm | 0 |
| 40° arriba | 3,3 mm | 2,0 mm | 0 |
| 60° arriba | 7,5 mm | 4,4 mm | 12 |
| 80° arriba (casi vertical) | 13,4 mm | 7,5 mm | 33 |

En los clips: «Reposo» 12,9 mm y «Caminar» 13,1 mm (brazos abajo); «Atacar» 9,0 mm. Los peores vértices (1776 y 1780)
están en la axila, con el peso repartido entre `RightUpperArm` y `UpperChest`, casi sin `RightShoulder` (0,02–0,03).

**Descartado, medido:** clavícula automática (que la clavícula suba ~1/3 de lo que sube el brazo, el ritmo
escapulohumeral, como en la T del 5.15). Con 0, 25, 33 y 50 % el hundimiento no cambia (27,7 → 27,7 mm, 9,0 → 9,0 mm), y
la mano se desplaza de 15 a 67 mm (neutro), lo que estropea las armas en la mano.

## 3. Cómo se hace en otros sitios (referencias)

- **Formas correctivas por pose** (*pose space deformation*): una forma por postura extrema que se activa sola según el
  giro del hueso. Lo habitual en juegos y cine cuando los pesos no bastan (Autodesk, *Create pose space deformations*;
  foros de Blender sobre formas correctivas en hombros y muslos).
- **Mejores pesos:** quitar influencia del brazo en el hombro y el torso y repartirla mejor (Polycount, BlenderArtists).
- **Huesos de ayuda** (*helper/twist bones*): no caben (el esqueleto es de 56 huesos fijos, perfil humanoide).
- **Clavícula automática:** ayuda en otros rigs; aquí, medido, no (§2).
- En Godot 4 no hay DQS. El sitio para mover formas según los huesos cada fotograma es un `SkeletonModifier3D` o el
  `_process` del script SETUP (D29).

## 4. Decisiones del usuario (tomadas: 1c, 2b, 3a)

**1. Método**
- **a) Formas correctivas automáticas (recomendado).** Al hornear y al exportar se calcula, para el cuerpo de ese
  momento, la diferencia DQS − LBS en unas posturas clave del brazo, y se guarda como forma (`corr_*`). Un pequeño
  controlador lee el ángulo del brazo y la enciende poco a poco (0 en la T, 1 en la postura clave). Se adapta solo a
  cualquier cuerpo, no hay que esculpir nada y no toca los pesos.
- b) Repartir mejor los pesos del hombro y la axila (que entre `RightShoulder`). Funciona en cualquier motor, pero
  cambia la malla base (hay que regenerar con Blender y volver a aprobar las capturas) y solo arregla una parte.
- c) Las dos: primero a), y b) después si hace falta.

**2. Posturas clave (con a)**
- **a) Brazo arriba y brazo abajo (recomendado):** 2 formas por brazo, 4 en total. Son los dos extremos medidos.
- b) Además, brazo adelante: 6 formas. Más fino al apuntar o abrazar; +50 % de tamaño y de cálculo.

**3. En el `.glb` (con a)**
- **a) Sí (recomendado):** las formas van en el `.glb` y el script de `heroe.tscn` las mueve. En otros motores salen a 0,
  igual que hoy. Cambia la regla de `CLAUDE.md` «Formas: ninguna salvo las expresiones VRM» (sería D82). Tamaño: unos
  +0,7 MB con 4 formas (14.517 vértices × 12 bytes cada una; formas densas, sin comprobar si se pueden guardar dispersas).
- b) Solo en el editor (Estudio y vista). El `.glb` no cambia, pero en el juego el hombro se sigue hundiendo.

## 5. Diseño (D11a)

- **Núcleo, `shoulder_correctives.gd` (nuevo):** `build(mesh, skeleton) -> {nombre: deltas}`. Por cada lado y postura:
  pone el brazo en la postura clave (giro desde la T en el plano frontal, ±80°), calcula LBS y DQS de los vértices con
  peso en `Shoulder`/`UpperArm` y guarda la diferencia en el espacio de reposo (la inversa de la matriz LBS del vértice).
  Fuera de esa zona, 0. `weight(skeleton, side, pose) -> float`: ángulo del brazo respecto al pecho, curva suave
  (0 en la T, 1 a ±80°, `smoothstep`; la medida crece casi con el cuadrado del ángulo).
- **Controlador:** en el editor, un `SkeletonModifier3D` (o el `_process` de la vista) pone los pesos de las formas tras
  la animación. En el juego, el mismo cálculo copiado en `ExportScene.SETUP` (como `head_of` en D29, sin el addon).
- **Horneado y exportación:** `MeshBaker` aplica las formas activas al hornear una pose (Estudio) y el exportador las
  escribe como formas a 0 junto a las VRM.
- **Delicadeza:** DQS − LBS vale 0 donde el peso del brazo es 0 o 1 y cambia poco a poco entre medias, así que la forma
  ya sale suave en el borde (sin pasadas de alisado). Tope de seguridad de 100 mm por vértice (el cuerpo extremo pide
  hasta ~60 mm; con 25 mm se quedaba en 14–19 mm de hundimiento).
- **Hecho así (2026-12-17):** `ShoulderCorrectives` (núcleo) calcula en `CharacterBaker.compute_bake` las formas de cada
  malla con peso en los brazos (cuerpo y ropa); `weights_of` lee los ángulos encadenando las poses locales
  (`get_bone_global_pose` se pone al día en diferido); `StudioView.follow` llama a `apply` tras cada pose; SETUP lleva la
  copia `shoulder_weights`. `character_checks.gd` (informe) admite `corr_*`. **Vista principal** (petición del usuario,
  2026-12-17): la copia del estilo (`style_view.gd`) lleva las formas calculadas para su reposo en pose A, y
  `body_view.gd` las mueve cada fotograma. Desde la A, arriba son ~135°: una segunda forma `*_far` (solo en la A, no en
  el `.glb`) va de 90° a la clave, con peso al cuadrado. Medido: 0,1–1,9 mm salvo brazo arriba 80° (5,7 mm, antes 34,8)
  y adelante 80° (4,6 mm, antes 17,2): por encima del límite de 4 mm, a juicio del usuario en la revisión visual.
  Mientras se mueve un deslizador se ve la malla original, sin formas.
- **Tamaño medido:** Godot escribe las formas como *sparse accessors*: las 6 ocupan 36 KB en el `.glb` neutro (1,77 MB).

## 5b. D11b, pesos: descartado (2026-12-17)

Probado a petición del usuario: suavizar al cargar la parte brazo–pecho de los pesos alrededor del hombro (632 vértices).
El usuario lo vio en el programa: en la pose T mejora un poco, pero empeora todo lo demás. Se quitó el código. No
reproponer el suavizado de pesos del hombro.

**Cerrado (2026-12-17):** revisado por el usuario; límite de hundimiento 6 mm, aprobado.

## 6. Archivos (D11a)

Nuevos: `godot/addons/creador/shoulder_correctives.gd` y `pruebas/godot/probar_hombro_correctivo.gd`. Se tocan:
`character_baker.gd` o `glb_exporter.gd` (escribir las formas), `export_scene.gd` (SETUP), la vista del Estudio (el
controlador) y `CLAUDE.md` (regla de formas, con D82 en `ruta/DECISIONES.md`).

## 7. Pruebas

`probar_hombro_correctivo.gd` (sin ventana): hundimiento DQS − LBS a ±40° y ±80° en neutro y extremo, antes y después
(< 3 mm, PROVISIONAL); en la T, pesos a 0 y malla idéntica; formas a 0 fuera de la zona; el `.glb` tiene 4 formas `corr_*`
a 0 y pasa `probar_glb.gd`; en un proyecto vacío, `heroe.tscn` con «Reposo» enciende `corr_*_abajo`. Que detecta el
fallo: con el controlador apagado, el hundimiento vuelve a ~13 mm y falla.

## 8. Juicio visual

El usuario, en el programa: Estudio › «Reposo», «Caminar» y «Atacar», y una pose con los brazos arriba; antes y después
(casilla para apagar la corrección mientras se revisa).

## 9. Si te atascas

Si la forma única por postura deja bultos a ángulos intermedios, añadir una postura a ±40° (interpolación por tramos).
Si sigue sin convencer, pasar a 1b (pesos) y decirlo con las medidas.
