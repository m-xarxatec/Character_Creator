# F28 — Cuelgue de GLTFDocument

> Ficha del 2026-12-07 (nivel: medio). Solo un ejemplo mínimo en una carpeta nueva; no se toca `godot/` ni el exportador. Nada se envía fuera.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** reproducir en aislado el cuelgue que se vio al leer un glTF con `BoneAttachment3D` y sin malla, y dejar escrito el informe por si el responsable decide avisar a Godot.
**Hecho cuando:** hay ejemplo ejecutable con límite, resultado medido en Godot 4.7.2 y borrador de informe.

## 2. Archivos

- Nuevos: `pruebas/reproducir_cuelgue_gltf/` con `project.godot`, `reproducir.gd`, `leer_gltf.gd` y `nodos_sin_piel.gltf` (texto, escrito a mano por nosotros, sin terceros).
- No se tocan: `godot/`, `glb_exporter.gd`, ningún límite de prueba.

## 3. Dónde se describió

`REGISTRO.md`, fila 3.6.5 (2026-11-11): «exportar un `BoneAttachment3D` con hijo funciona; el cuelgue era al leer un glTF **sin malla ni piel** (apuntado en IDEAS.md)». `IDEAS.md` ya no existe; no queda más detalle (ni versión de Godot ni script). Con mallas el proyecto nunca se ha colgado.

## 4. Cómo lo evita hoy el proyecto

El exportador (`glb_exporter.gd`) y las pruebas siempre leen `.glb` con malla y piel (el personaje horneado). No se lee ningún glTF sin malla. Regla relacionada: `P.6_animaciones_ligeras.md` §7 («no quitar la malla del maniquí»).

## 5. Pasos y resultado (Godot 4.7.2.stable, Linux)

Uso: `(ulimit -v 4000000; timeout 60 godot --headless --path pruebas/reproducir_cuelgue_gltf -s reproducir.gd [-- con_malla])`

1. Construir `Skeleton3D` (2 huesos) con `BoneAttachment3D` hijo y un `Node3D` dentro; sin malla.
2. `append_from_scene` + `write_to_filesystem` a `user://`.
3. `append_from_file` + `generate_scene`.

| Variante | Esperado | Real |
| --- | --- | --- |
| Sin malla (`reproducir.gd`) | leer y generar la escena | OK, llega a «PASO 6», salida 0 |
| Con malla (`-- con_malla`) | igual | OK, salida 0 |
| glTF a mano solo con nodos, sin `skin` (`leer_gltf.gd -- nodos_sin_piel.gltf`) | igual | OK, salida 0 |

**Conclusión: NO se reproduce en 4.7.2.** Puede que ya esté arreglado, o que el caso original fuera otro (un `.glb` de Blender con `skin` y sin malla, no probado: no hay archivo ni descripción). Sin más datos no hay informe que valga.

## 6. BORRADOR — no enviado; lo decide el usuario

**No recomendado enviarlo tal cual: no se reproduce.** Solo valdría si el responsable recuerda el caso exacto (versión y archivo).

> **Title:** GLTFDocument.append_from_file hangs on glTF with BoneAttachment3D and no mesh (could not reproduce on 4.7.2)
>
> **Version / system:** Godot 4.7.2.stable.official, Linux x86_64, headless.
>
> **Steps:** Run `reproducir.gd` (in `pruebas/reproducir_cuelgue_gltf/`): build a `Skeleton3D` with 2 bones + `BoneAttachment3D` child, no mesh; export with `GLTFDocument.append_from_scene` + `write_to_filesystem`; read back with `append_from_file` + `generate_scene`.
>
> **Expected:** the scene loads. **Actual on 4.7.2:** it loads (exit 0). The hang was seen earlier (Godot version not recorded) when reading a glTF without mesh or skin.
>
> **Script:** the contents of `reproducir.gd` (minimal project, no assets).
