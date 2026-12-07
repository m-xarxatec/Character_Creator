# F33 — Pelo exportado en un proyecto vacío

> Ficha del 2026-12-07 (nivel: medio). Es una COMPROBACIÓN (PE.5 §8): no se arregla nada. Solo una prueba nueva y documentos; no se toca `godot/`, el exportador ni ningún límite.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** abrir `heroe.tscn` (exportado con pelo con física) en un Godot vacío, con y sin BoneMap: ¿abre sin errores y el pelo se mueve como en el editor?
**Hecho cuando:** hay cifras de los dos casos con la trenza y long01, los fallos descritos y una prueba reproducible.

## 2. Archivos

- Nuevo: `pruebas/godot/probar_pelo_proyecto_vacio.gd` (crea el proyecto vacío en `user://f33_vacio`, importa, lanza un hijo —el mismo script con `--hijo`— y lo borra al final).
- Se leen: `hair_scene.gd`, `glb_exporter.gd`, `hair_physics.gd`, `probar_pelo_exportado.gd`, F12.
- No se tocan: `godot/`, `glb_exporter.gd`, límites de pruebas.

## 3. Cómo se hizo (Godot 4.7.2, sin ventana, `ulimit -v 4000000`)

1. Se exporta con `GlbExporter` + `HairScene` como `body_view.gd`: trenza (`claude_pelo/cabello_trenza`, arrastre 0,6) y `long01`.
2. Proyecto vacío (solo `project.godot`), `godot --headless --import`; caso (a) sin BoneMap; caso (b) `.import` del `.glb` con un BoneMap humanoide de nombres idénticos (no hay uno de referencia para nuestro `.glb`: el de `pruebas/godot/` es de Quaternius).
3. Se instancia `heroe.tscn`, se gira la cabeza 30° y luego el tronco 30° (eje Y del mundo; el eje local de los huesos cambia en pose T) y se mide cuánto se queda atrás la punta de cada cadena respecto a donde la lleva la cabeza. Mismo movimiento sobre el simulador del editor.

## 4. Resultado

| | Sin BoneMap | Con BoneMap |
| --- | --- | --- |
| Carga de `heroe.tscn` | bien, 0 errores, 0 avisos | carga, **27 avisos** (trenza) / 33 (long01) |
| Esqueleto | `Armature/Skeleton3D`, 94 huesos (102 long01), 38 (46) `x_pelo_*` | `Armature/GeneralSkeleton`, mismos huesos y nombres |
| Simulador | `FisicaPelo` bajo el esqueleto, 7 cadenas, 26 choques (32 long01), todos con hueso, arrastre 0,6 | **ninguno bajo el esqueleto**: `FisicaPelo` y sus choques quedan colgando de la raíz (`Armature_Skeleton3D#FisicaPelo`), sin efecto |
| Trenza: giro de cabeza / tronco | 116,6 / 132,3 mm (editor 116,6 / 133,1) | sin simulador: el pelo no se mueve solo (sigue rígido a la cabeza) |
| long01: giro de cabeza / tronco | 257,7 / 250,9 mm (editor 288,3 / 250,3) | igual |
| Quieto | trenza 8,8 mm (2 cadenas, 8,1 y 8,8; editor 0), long01 0,00 mm | — |

Avisos con BoneMap: `Parent path './Armature/Skeleton3D' for node 'FisicaPelo' has vanished when instantiating` (y uno por choque).

## 5. Fallos encontrados (no se arreglan aquí)

1. **Con BoneMap el pelo pierde la física** (el que cuenta). Al importar con BoneMap, Godot renombra `Skeleton3D` a `GeneralSkeleton`; la `.tscn` cuelga el simulador de `Armature/Skeleton3D` (ruta fija, PE.5 §7 «NO VERIFICADO»: ahora verificado). Los huesos `x_pelo_*` siguen y el pelo acompaña a la cabeza, pero rígido.
2. **Trenza quieta, 8,8 mm fuera de su sitio** (dos cadenas laterales, 8 articulaciones) en el `.tscn` exportado; en el editor 0,00. Probablemente un choque de pose T lo aparta; sin diagnosticar. Supera el 2 mm de PE.4 (`probar_pelo_exportado` solo prueba bob02 y long01).
3. **long01, giro de cabeza: 257,7 mm frente a 288,3 del editor (-30,6 mm, 11 %)**; el resto (trenza, tronco) coincide a ≤ 0,8 mm. Sin diagnosticar.

## 6. Prueba

`probar_pelo_proyecto_vacio.gd` (solo la trenza, sin BoneMap; con BoneMap solo imprime un AVISO): carga sin avisos, 7 cadenas / 26 choques / arrastre 0,6, quieto ≤ 10 mm (`# PROVISIONAL`, medido 8,8), punta atrás ≥ 10 mm, cabeza y tronco como el editor ≤ 5 mm (`# PROVISIONAL`, medido 0,0 y 0,8). Control negativo: la misma `.tscn` sin simulador no pasa las comprobaciones. Uso en la cabecera. Tarda unos 2 min.

## 7. Para el responsable

Proyecto vacío preparado (no es parte del repo): `/tmp/claude-1000/s/312808523137/scratchpad/f33/vacio`, con `trenza/`, `long01/` (sin BoneMap) y `trenza_bonemap/`, `long01_bonemap/` (con BoneMap). Abrir con `godot --path <ruta>` y abrir `heroe.tscn` de cada carpeta. Qué hacer con el fallo 1 (ruta del simulador con BoneMap) queda a decisión suya.

---

# F33b — Arreglar los fallos de F33

> 2026-12-07 (nivel: medio). Aprobado por el responsable («Acepto tus sugerencias y hazlas»). Toca la exportación del pelo.

## 1. Archivos

- `godot/addons/creador/hair_scene.gd`: `save(simulator, glb_path)` sin `skeleton_path`; el simulador va en la raíz de la `.tscn` con el script `MOUNT` incrustado (sub-recurso GDScript).
- `godot/addons/creador/hair_physics.gd` (`_inflate`): un choque que, quieto, ya toca una articulación, encoge.
- Llamadas a `save`: `godot/app/body_view.gd`, `pruebas/godot/probar_pelo_exportado.gd` (además, busca el simulador tras un fotograma en el árbol), `probar_fisica_por_peinado.gd`, `probar_pelo_proyecto_vacio.gd`.
- No se tocan: `glb_exporter.gd`, las reglas del personaje exportado, los límites (salvo los de F33).

## 2. Diseño

1. **BoneMap.** Con BoneMap Godot renombra el esqueleto (`GeneralSkeleton`) y la ruta fija se pierde. `MOUNT` (`extends SpringBoneSimulator3D`, 10 líneas, MIT) en `_ready`: si su padre no es un `Skeleton3D`, busca bajo la raíz el esqueleto que tiene su primer hueso de pelo y se cuelga de él con `reparent.call_deferred(esqueleto, false)` (en `_ready` el padre aún está preparando a sus hijos). Va incrustado en la `.tscn`: viaja con ella, no necesita el addon ni el editor. El código va en una constante de texto porque el programa exportado (`.pck`) no guarda el texto de sus `.gd`. Por qué así: es lo más corto que no depende del nombre del esqueleto ni de las opciones de importación; renombrar el esqueleto del `.glb` a `GeneralSkeleton` dependería de una opción de Godot que el usuario puede cambiar.
2. **Trenza quieta 8,8 mm.** Causa (medida): `refit` mide los choques en el cuerpo exportado en **pose T**; allí el choque `UpperChest` sale más ancho y queda a 1,8 mm de las articulaciones 6 de las dos cadenas laterales, menos que su radio mínimo (5 mm) → al empezar las empuja. En el editor (pose A), 6 mm. No es el orden de carga ni la `.tscn`: con el simulador en memoria sobre el personaje exportado ya pasaba. Arreglo: en `_inflate`, si un choque quieto queda a menos del radio mínimo de una articulación, encoge (radio y, en cápsulas, también la altura, para que toda la superficie se retire) hasta dejar «radio mínimo + margen». En el editor no cambia nada mientras el pelo quieto no tocaba (era la condición de 0 mm).
3. **long01, giro de cabeza −30,6 mm.** Causa (medida): las **tiras** de la espalda medidas en pose T (sin tiras: editor 271,3, exportado 269,9 mm). No son los choques grandes, los radios, la altura del pecho ni la pose de los brazos al mover (probado uno a uno). No se arregla aquí: medir todo en pose A deja la trenza quieta a 33 mm en pose T (los hombros suben). Propuesta: medir solo las tiras con el cuerpo exportado puesto en la pose A del editor (rotaciones globales de pose A respecto a pose T, por nombre de hueso), y los choques en pose T. Queda en el listado.

## 3. Pruebas

- `probar_pelo_proyecto_vacio`: sin y **con** BoneMap se comprueba lo mismo (0 avisos, simulador bajo el esqueleto con 7 cadenas y 26 choques con hueso, quieto ≤ 2 mm `# PROVISIONAL` = PE.4, cabeza y tronco como el editor ≤ 5 mm `# PROVISIONAL`) y además con BoneMap = sin BoneMap (≤ 5 mm).
- Afectadas: `probar_pelo_exportado`, `probar_fisica_por_peinado`, `probar_fisica_pelo`, `probar_traspaso_pelo`.
- Control negativo: volver a la ruta fija en `save` → falla «con BoneMap». Quitar el encogido de `_inflate` → falla «quieto».

## 4. Trampas

- En el editor de Godot (sin jugar), el simulador se ve colgando de la raíz y el pelo no se mueve en la vista previa: el script no es `@tool` a propósito (movería nodos de la escena del usuario al abrirla).
- El simulador se cuelga un fotograma después de entrar en el árbol: quien lo busque bajo el esqueleto debe esperar un `process_frame`.
- `MOUNT` va con comillas simples: con dobles, la `.tscn` lleva `\"` y `probar_pelo_exportado` («sin `\`») falla.
- En `probar_pelo_proyecto_vacio`, el BoneMap a veces no se aplicaba (1 de cada 3): Godot ve un `.import` cambiado por su hora en segundos y, en el mismo segundo de la importación anterior, no reimporta. La prueba espera 1,1 s antes de guardarlo (6 de 6 bien después).

## 5. Resultado (F33b)

| | Antes | Después |
| --- | --- | --- |
| Avisos con BoneMap (trenza) | 27 | 0 (simulador bajo `GeneralSkeleton`, 7 cadenas, 26 choques) |
| Trenza quieta | 8,8 mm | 0,00 mm (con y sin BoneMap) |
| Trenza cabeza / tronco (editor 116,6 / 133,1) | 116,6 / 132,3 | 116,5 / 132,1 (con BoneMap, igual) |
| long01 cabeza (editor 288,3) | 257,7 | 257,7 (sin arreglar: F52) |
