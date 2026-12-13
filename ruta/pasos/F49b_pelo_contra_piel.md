# F49b — El pelo choca contra la piel de verdad (corrección tras el simulador)

> Ficha del 2026-12-13 (nivel: fuerte). Sale de F49 (§6: «no baja claramente») y de una investigación con prototipo
> fuera del repo (`hair_guard.gd` y `probar_guard.gd`, adjuntos). **Pendiente del visto bueno del responsable.**
> Límites marcados PROVISIONAL hasta medirlos en el proyecto.

## 0. Qué se encontró (por qué entra el pelo)

- Godot (`SpringBoneSimulator3D`) solo choca **una esfera por articulación**; los tramos entre articulaciones no chocan
  (limitación abierta: godot-proposals #14581).
- El proyecto mete a propósito los choques **dentro de la piel** (`percentil` 0,25 y tiras con `piel` 0,9) para que
  el pelo quieto no salga empujado. **El pelo entra en la piel lo que están metidos los choques.**
- Prototipo (torso, cabeza y cadena de 10 articulaciones, cuerpo echándose atrás y girando de golpe), medido en
  Godot 4.7.2 sin ventana:

| Caso (choques 3 cm dentro de la piel) | Entra (articulaciones) | Entra (tramos) | Quieto | Coste (8 cadenas) |
| --- | --- | --- | --- | --- |
| Normal (8 fot., 80°), solo Godot | 30,3 mm | 35,4 mm | 0,00 mm | — |
| Normal, corrección con cápsulas | 27,0 mm | 27,0 mm | 0,00 mm | 1,1 ms |
| Normal, **corrección con la piel** | **0,0 mm** | **0,0 mm** | 0,00 mm | **0,7 ms** |
| Brusco (2 fot., 120°), solo Godot | 36,5 mm | 40,7 mm | 0,00 mm | — |
| Brusco, **corrección con la piel** | **0,0 mm** | **0,0 mm** | 0,00 mm | **0,8 ms** |
| Control: choques justo en la piel, solo Godot | 0,0 mm | 2,2 mm | 0,00 mm | — |

  La corrección no añade saltos (el mayor salto de una articulación entre fotogramas es el mismo con y sin ella).
  Preparar la piel: ~150 ms, una vez. Medido en una máquina en la nube; el PC del responsable puede variar.

## 1. Objetivo y «Hecho cuando»

Que el pelo no entre en la piel en ninguna animación (también «Atacar»), sin que el pelo quieto se mueva.

1. `probar_pelo_al_atacar`: long01 y trenza entran ≤ 5 mm (PROVISIONAL; hoy 27,1 y 46,4 mm), midiendo también
   puntos de los tramos, no solo las articulaciones.
2. Quieto 2 s: cada articulación a ≤ 2 mm de su reposo (como PE.4).
3. «Caminar»: no entra más que hoy (10,8 y 27,9 mm) y, si baja, se anota.
4. Coste de la corrección ≤ 1 ms por fotograma con long01 (`MEDIDA`; si pasa, avisar antes de seguir).
5. Igual con Altura 0,65 y Cabeza ×2,5. La `.tscn` exportada hace lo mismo (F33/F40).
6. Juicio del responsable en el programa.

## 2. Nivel de modelo

Fuerte: un modificador nuevo del esqueleto, física, exportación (tabla de `GUIA_MODELOS.md` §2).

## 3. Contexto mínimo

- `godot/addons/creador/hair_physics.gd` (`attach`, `refit`, `_owners`), `hair_chains.gd`, `hair_scene.gd` (`MOUNT`).
- `godot/app/body_view.gd`: `set_piece` (~797–880) y donde se llama a `HairPhysics.refit`.
- `pruebas/godot/probar_pelo_al_atacar.gd` (F49).
- El prototipo adjunto `hair_guard.gd` (modificador) y `probar_guard.gd` (escena sintética).

## 4. Archivos

- **F49b.1 (núcleo):** `godot/addons/creador/hair_guard.gd` (nuevo, desde el prototipo) y cambios en
  `hair_physics.gd` (`attach` lo crea detrás del simulador; `refit` le pasa la piel nueva).
- **F49b.2 (prueba):** `pruebas/godot/probar_pelo_al_atacar.gd` (mide también tramos) y una prueba propia del
  modificador (quieto, coste, control negativo).
- **F49b.3 (exportar):** `hair_scene.gd` (que la `.tscn` lleve el modificador y prepare la piel al cargar).
- **No se tocan:** el algoritmo de `HairChains`, los valores de `DEFAULTS` de `HairPhysics` (salvo propuesta), los
  límites de otras pruebas, `blender/`, los packs.

## 5. Diseño

```gdscript
class_name HairGuard
extends SkeletonModifier3D        # hijo del Skeleton3D, DESPUÉS del SpringBoneSimulator3D: los modificadores
                                  # corren en el orden de los hijos y cada uno recibe la pose del anterior
var margin := 0.003               # m fuera de la piel  PROVISIONAL
var iterations := 2
var skin_reach := 0.05            # m: más lejos de la piel no se mira
var voxel := 0.02                 # m: celda de la tabla
var skin_samples := [0.5, 1.0]    # muestras de cada tramo (1 = punta)
func setup(skeleton, chain_names: Array, shapes: Array[Dictionary]) -> void   # shapes [] = sin cápsulas
func set_skin(skeleton, points, normals, bones) -> void                        # en reposo
```

1. **Piel:** de `MeshBaker.bake(body, skeleton)` (posiciones y normales con las formas), los vértices cuyo hueso
   principal (`HairPhysics._owners`) es `Head`, `Neck`, `UpperChest`, `Chest`, `Spine`, `LeftShoulder`,
   `RightShoulder`, `LeftUpperArm` o `RightUpperArm`. Cada punto queda fijo en el marco de su hueso.
2. **Tabla por hueso** (una vez, en `set_skin`): cada celda de `voxel` a menos de `skin_reach` de la piel guarda su
   punto de piel más cercano. Por fotograma no se recoloca la piel: se pasa la muestra al marco del hueso y se lee una
   celda.
3. **Por fotograma**, en cada cadena de la raíz a la punta (Follow The Leader): para cada tramo, sus muestras; si una
   entra bajo el plano de su punto de piel (normal del punto) más que en el primer fotograma tras `set_skin`
   (calibración en reposo), se mueve la punta del tramo lo que falta ÷ la posición de la muestra; se conserva el largo;
   al final se giran los huesos (`set_bone_global_pose`) para que apunten a las posiciones nuevas.
4. **`HairPhysics.attach`**: crea el `HairGuard` justo después del simulador. **`refit`**: le pasa la piel nueva
   (tras cambiar el cuerpo) y así se recalibra. Los choques de Godot siguen como están (el pelo quieto no cambia).
5. **Exportado:** el modificador es un script, como `HairScene.MOUNT`: va incrustado en la `.tscn` y prepara su piel
   al cargar desde la malla del `.glb` (~150 ms) o desde un recurso guardado al lado (decidir midiendo).

## 6. Pruebas

- `probar_pelo_al_atacar`: añadir la medida en puntos de los tramos (como el prototipo: 9 por tramo); long01 y trenza
  sin y con `HairGuard`; `MEDIDA` del coste por fotograma.
- Prueba del modificador: quieto 2 s ≤ 2 mm; coste ≤ 1 ms; Altura 0,65 y Cabeza ×2,5.
- **Que detecta el fallo:** sin la parte de la piel en `_process_modification_with_delta` (solo largos), long01 vuelve
  a ~27 mm.

## 7. Trampas conocidas

- **`Packed*Array` en un `Dictionary` se copia:** `(dic[k] as PackedInt32Array).append(i)` no guarda nada; leer,
  añadir y volver a guardar (pasó en el prototipo: la rejilla quedaba vacía y la corrección no hacía nada).
- **La pose corregida solo se ve en `skeleton_updated`** (PE.2), como la del simulador.
- **Calibración:** se calibra en el primer fotograma tras `set_skin`; debe ser en reposo (tras `refit` +
  `simulator.reset()`). Si no, el pelo tendría permiso para entrar lo que entraba en ese momento.
- **Piel rígida por hueso:** en hombros y cuello, al levantar los brazos la piel real se deforma entre dos huesos y la
  nube no; medir con «Atacar» y el rango de movimiento. Si falla, repartir esos puntos entre sus 2 huesos principales.
- **Grosor del mechón:** la corrección mantiene la LÍNEA de las articulaciones fuera de la piel; la malla del pelo
  tiene volumen hacia dentro. Si se ve piel atravesando el pelo con la línea fuera, probar margen por articulación =
  su holgura quieta (con tope, como `HOLGURA` de `HairPhysics`).
- **No cambia el estado del simulador:** al soltar el contacto, el pelo vuelve a la posición del simulador. En el
  prototipo no hubo saltos mayores que los del propio movimiento, pero hay que mirarlo en el programa.
- **El primer caso de cada ejecución del prototipo salía a 0** (artefacto del arranque): por eso lleva calentamiento.
  Revisar si `probar_pelo_al_atacar` tiene lo mismo.

## 8. Juicio visual (del responsable)

Poner long01, la trenza y ponytail01; reproducir «Atacar», «Caminar» y el rango de movimiento. ¿Atraviesa algo?
¿El pelo se pega o tiembla al rozar la espalda? ¿Algún salto al soltar el contacto?

## 9. Si te atascas

- Si cuesta más de 1 ms con long01: bajar `skin_samples` a solo la punta o `iterations` a 1, medir y avisar. Si aun
  así no llega, pasar el modificador a C++ (GDExtension) sin cambiar el diseño.
- Si el pelo tiembla al rozar: subir `margin` o suavizar la corrección (no toda en un fotograma), medir y avisar.
- Si los saltos al soltar el contacto se ven: plan B, un simulador propio (cadena Follow The Leader con la piel
  dentro de la simulación) que sustituya a `SpringBoneSimulator3D`. Es más trabajo: pedir aprobación.

## 10. Después (ideas, no se construyen ahora)

- Viento y fuerzas por acción (`SpringBoneSimulator3D` tiene fuerza externa por cadena).
- Choques con armas, manos y prendas (la misma piel, añadiendo sus mallas).

## Fuentes

- Godot, diseño de `SkeletonModifier3D` (orden de los modificadores): https://godotengine.org/article/design-of-the-skeleton-modifier-3d/
- Godot, limitación de los choques por articulación: https://github.com/godotengine/godot-proposals/issues/14581
- Follow The Leader (Müller, Kim y Chentanez, 2012): https://matthias-research.github.io/pages/publications/FTLHairFur.pdf
- TressFX 4 (choque del pelo contra campos de distancia de la malla con piel): https://gpuopen.com/tressfx-4-simulation-changes/
- VRChat PhysBones (límites de ángulo y choque por tramo): https://creators.vrchat.com/common-components/physbones
- Kawaii Physics (choques y límites tras la física): https://pafuhana1213.github.io/KawaiiPhysics-Portal/en/docs/parameters/limits
