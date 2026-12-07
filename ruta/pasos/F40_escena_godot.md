# F40 — Escena de Godot de ejemplo

> Ficha del 2026-12-07 (nivel: medio-fuerte: formato de lo exportado y una API con trampas). Aprobado por el responsable
> tocar la exportación solo para añadir la escena: **el `.glb` no cambia** (ni Blender, ni datos, ni malla, ni huesos).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** al exportar, junto a `heroe.glb` y `heroe.tres` sale **siempre** `heroe.tscn`: hereda del `.glb`, pone el
material toon del `.tres` al cuerpo y lleva un `AnimationPlayer` con el primer clip del juego de animaciones (Reposo en
la humana) en `autoplay`. Se copia la carpeta a un proyecto vacío, se abre `heroe.tscn` y «play».
**Hecho cuando:** en un proyecto vacío, sin y con BoneMap, con y sin pelo con física: carga sin avisos, el cuerpo lleva
el `.tres`, la animación existe, está en `autoplay`, suena y mueve el esqueleto; el `.glb` es idéntico byte a byte al
de antes; lo de F33b (simulador incrustado, rutas sin «\») sigue igual.

## 2. Lo que hay (comprobado)

- El `.glb` **no lleva animaciones** (`GlbExporter.write`: solo el personaje horneado). El `.tres` sí viaja al lado.
- El editor ya pasa los clips de `datos/animaciones` (UAL de Quaternius, CC0) al personaje exportado en pose T
  (`body_view._pose_report`: `PoseRetarget` sobre el esqueleto horneado). La animación se **hornea en la `.tscn`**
  (sub-recurso `Animation`), así que no hace falta tocar el `.glb` ni los datos.
- Comprobado en 4.7.2 (script de 10 líneas): una pista `".:Hueso"` con `root_node` en el esqueleto anima el hueso; el
  `_ready` de un script en el `AnimationPlayer` corre **antes** del `autoplay`.

## 3. Archivos

- Nuevo: `godot/addons/creador/export_scene.gd` (`ExportScene`): `read` (antes de `write`: nombre del cuerpo y la
  animación horneada) y `save` (escribe la `.tscn`; lo que hacía `HairScene.save`, más el material y la animación).
- `godot/addons/creador/hair_scene.gd`: `save` pasa a ser `prepare` (pone `MOUNT` y quita los `meta`); escribir, en
  `ExportScene.save`. `MOUNT` no cambia.
- `godot/app/body_view.gd` (`finish_export`) y `godot/app/body_actions.gd` (el aviso nombra siempre la `.tscn`).
- Pruebas: `pruebas/godot/probar_pelo_proyecto_vacio.gd` (caso nuevo sin pelo y comprobaciones de escena),
  `probar_pelo_exportado.gd` y `probar_fisica_por_peinado.gd` (solo la llamada: `prepare` + `ExportScene.save`),
  `probar_piezas.gd` (PE.5: con el rapado ahora **sí** hay `.tscn`: el requisito cambia, no el límite).
- Documentos: listado, `PLAN.md`, `revision-visual.md`, `README.md` (apartado de exportar).
- No se tocan: `glb_exporter.gd`, `pose_retarget.gd`, `animation_set.gd`, `blender/`, `datos/`, límites existentes.

## 4. Diseño

```gdscript
class_name ExportScene
## Antes de GlbExporter.write (write libera el personaje). animations = AnimationSet o null; limits = los de F22.
static func read(character: Node3D, animations, limits: Dictionary) -> Dictionary  # {"body", "skeleton", "animation"}
## Tras write. hair = HairScene.prepare(copia) o null. scene = {} → solo el pelo (como F33b).
static func save(glb_path: String, scene: Dictionary, hair: SpringBoneSimulator3D) -> Error
```

1. `read`: sobre una **copia** del esqueleto horneado (sin hijos, en el árbol), `PoseRetarget` (fuente = el juego,
   límites del editor), `capture`, y por cada fotograma (30 por segundo, el último = el primero: bucle) `seek` + `apply`
   y una clave de giro por hueso con pareja (pista `".:Hueso"`). Repone el clip y la posición del juego (el editor sigue
   igual). Sin juego de animaciones: sin animación. Medido: meter el personaje en el árbol (aunque se repongan las
   poses) cambia el `.glb`; con la copia sale idéntico.
2. `save`: una raíz temporal con el simulador (si hay) y el `AnimationPlayer` «Animacion» (si hay `scene`), `pack`,
   y el texto como `HairScene.save`: cabecera con `ext_resource` del `.glb` y del `.tres` por ruta relativa, la raíz
   pasa a `instance=`, sin `unique_id` ni índices de hueso.
3. «Animacion» lleva `root_node` = `../Armature/<esqueleto>` (en el editor de Godot se ve sin BoneMap) y un script
   incrustado `SETUP` (como `MOUNT`, comillas simples): en `_ready` pone `material` al cuerpo (`material_override`) y
   apunta `root_node` al esqueleto que haya (con BoneMap, `GeneralSkeleton`). Por qué un script: con una ruta fija,
   el BoneMap la rompe (F33) y daría avisos.
4. Solo giros: la posición de la cadera no se guarda (con BoneMap, Godot la multiplicaría por `motion_scale`).

## 5. Pruebas

`probar_pelo_proyecto_vacio`: exporta como el editor (`ExportScene.read` + `save`) la trenza y, además, sin pelo; en el
proyecto vacío, para sin pelo, sin BoneMap y con BoneMap: carga sin avisos; el cuerpo con `heroe.tres`; «Animacion» con
`autoplay`, sonando, con ≥ 50 pistas; tras 0,5 s, la mano a ≥ 100 mm de la pose T (`# PROVISIONAL`); con BoneMap la
mano donde sin BoneMap ≤ 5 mm (`# PROVISIONAL`); el `.glb` sin pelo idéntico al exportado sin `read`. Las de F33/F33b
siguen (el hijo para la animación antes de medir el pelo). Control negativo: la `.tscn` mínima (sin «Animacion»)
NO pasa las comprobaciones de escena (automático); a mano, no hornear la animación o no poner el material → falla. Ejecutar también `probar_pelo_exportado`, `probar_fisica_por_peinado` y `probar_piezas`.

## 6. Trampas

- `write` libera el personaje: `read` va antes. `measure` también: primero `measure`, luego `read`.
- `read` no puede meter el personaje en el árbol ni moverlo: el `.glb` cambiaría (medido). Por eso, la copia.
- Godot guarda la variable vacía `material = null` del script: `save` la quita y pone la del `.tres`.
- Hay que esperar un fotograma para que `MOUNT` cuelgue el simulador; la animación empieza en el `_ready`.
- En el editor de Godot, sin jugar, el cuerpo se ve sin el toon (el script no es `@tool`, como `MOUNT`).

## 7. Resultado (2026-12-07)

| | Medida |
| --- | --- |
| `.tscn` (Reposo, 2,5 s, 53 pistas, 30 f/s) | 262 KB |
| Proyecto vacío, 4 casos (con/sin pelo, con/sin BoneMap) | 0 avisos; cuerpo con `heroe.tres`; «reposo» en autoplay y sonando; mano a 615,4 mm de la pose T |
| Mano a los 0,5 s, con BoneMap frente a sin BoneMap | 0,00 mm (con y sin pelo) |
| `.glb` sin pelo con la escena frente a sin ella | idéntico (sha256) |
| Pelo (F33b) | igual que antes: quieto 0,00 mm, cabeza 116,5 / tronco 132,1 mm (editor 116,6 / 133,1) |

Control negativo (a mano, deshecho): sin hornear la animación → 8 FALLOS; sin poner el material → 4 FALLOS.
