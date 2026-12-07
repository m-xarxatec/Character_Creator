# F41 — Perfil para Blender

> Ficha del 2026-12-07 (nivel: **fuerte**: toca la exportación y una decisión ya tomada, D11). Estudio medido primero;
> **decidido por el responsable el 2026-12-07 (D64): opción C**; con «Para Blender» sale **solo el `.glb`** (sin `.tres`
> ni `.tscn`); el `.glb` normal para Godot no cambia. Hecho: ver §8.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que el personaje exportado funcione bien en Blender: abrirlo, posarlo o animarlo y, si se quiere,
volver a exportarlo a un juego sin perder nada.
**Hecho cuando** (opción C, la recomendada): el `.glb` normal y el «para Blender» pasan `probar_glb_en_blender.py`
ampliada: 56 huesos, anclajes, pesos, color por vértice; en el «para Blender» los huesos apuntan a su hijo; la ida y
vuelta (Blender importa y exporta) conserva huesos y prenda; el `.glb` normal sale idéntico byte a byte al de antes.

## 2. Lo que hay (medido el 2026-12-07, Blender 5.2.2, importador glTF con sus opciones por defecto)

Se generaron los `.glb` como dice la cabecera (`referencia_reajuste.py` → `probar_exportar.gd` →
`probar_prenda_exportada.gd`) y `probar_glb_en_blender.py` da **0 fallos**. Medidas extra con scripts temporales
(fuera del proyecto) sobre `t/neutro.glb`, `prenda/visible.glb`, `glb_piezas/con_piezas.glb` y la trenza:

| Qué | Hoy en Blender |
| --- | --- |
| Abrir | Sin errores ni avisos. La extensión `GODOT_single_root` solo está en `extensionsUsed`: Blender la ignora |
| Escala y ejes | Armature sin giro ni escala; pies en z = 0, 1,659 m de alto; mira a −Y (la vista frontal de Blender) |
| Pesos | 0 vértices que no sumen 1; máximo 4 influencias (cuerpo, pelo, ropa); ojos y líneas, 1 |
| Normales | Normales propias (`has_custom_normals`) en todas las mallas: las del estilo llegan |
| Material | Principled + textura × color por vértice; el alfa (`garment`) **no** va al Alpha: no se transparenta. Boca oscura (2596 esquinas). Líneas y cejas, `BLENDED`; el resto, `DITHERED` |
| Anclajes | 4 vacíos `socket_*` hijos de su hueso |
| Formas | Ninguna: `blender/expresiones.json` está vacío desde el 2026-11-25 (la prueba compara con esa lista vacía) |
| Huesos, pose T (ejes del perfil, D11) | De 40 huesos con hijo en su cadena, **29 apuntan a más de 5°** de su hijo, 24 a más de 15°, 6 a más de 30° (pulgares 48°, meñiques 34–38°; también piernas, columna y cuello). Con el «Bone Dir» `TEMPERANCE`, igual |
| Huesos, pose T **sin** ejes del perfil (exportado con `bases` vacías, sin tocar el código) | Solo 4 a más de 5°: `Root` (91°, tumbado hacia atrás), manos y `UpperChest` (7°). Pasa la prueba existente (0 fallos) |
| «Bone Dir» `FORTUNE` (opción del importador) | Sobre el `.glb` normal deja 1 hueso a más de 5°, pero cambia el reposo: al reexportar, 47 nodos giran hasta 62° → Godot perdería los ejes del perfil |
| Ida y vuelta (importar y exportar con las opciones por defecto) | Huesos: 0,00 mm y 0,00°. Anclajes, normales, pesos: bien. **La prenda se pierde**: `COLOR_0` sale RGB (VEC3) y todo el alfa vale 1 (80268 de 80268 esquinas «prenda»; antes 5701). Con «Vertex Color: Active» (`export_vertex_color="ACTIVE"`) sale VEC4 y se conserva (5701) |
| Detalles | Un vacío `_PhysicalBoneSimulator3D_N` en los `.glb` con pelo o piezas; materiales de las piezas con un «2» al final (`hair_long2`); `Root` de 875 mm y ojos y mandíbula de 88 mm (longitud que pone el importador: glTF no guarda la longitud del hueso) |

En Godot, `toon.gdshader` y `toon_soft.gdshader` leen la prenda como `min(COLOR.r, COLOR.a)`: tras la ida y vuelta
por defecto, con el `.tres`, todo el cuerpo saldría como prenda (deducido del shader; **no comprobado** en Godot).

## 3. Qué falla o molesta de verdad

1. **Ida y vuelta pierde la prenda** si se exporta desde Blender con las opciones por defecto (dato que se pierde).
2. **Huesos que no apuntan a su hijo** con los ejes del perfil (29 de 40): se ve un esqueleto «roto» en manos, piernas
   y columna; posar dedos a mano es incómodo (el eje del hueso no sigue al dedo). La malla deforma bien igual.
3. Menores: el vacío `_PhysicalBoneSimulator3D_N`, los nombres con «2», el `Root` largo. No rompen nada.
4. El aspecto toon no viaja (el `.tres` es de Godot): en Blender se ve PBR mate. Es lo esperado; glTF no lleva shaders.

## 4. Opciones para el usuario

- **A — Solo nota y prueba (sin cambiar lo exportado).** README, «Abrir en Blender»: importar con opciones por
  defecto; para volver a exportar, marcar «Vertex Color: Active»; `FORTUNE` solo para mirar, nunca para reexportar.
  La prueba de Blender añade la ida y vuelta. *Coste:* bajo. *Riesgo:* ninguno en el `.glb`. *Queda:* problema 2.
  *Archivos:* `README.md`, `pruebas/fase_3/probar_glb_en_blender.py`.
- **B — Casilla «Para Blender» al exportar.** Mismo `.glb` pero sin los ejes del perfil (huesos hacia su hijo).
  *Coste:* medio. *Riesgo:* ese archivo, en Godot, vuelve a pedir «Overwrite Axis» (D11 deja de valer para él); la
  `.tscn` de F40 con ese esqueleto no está comprobada. *Archivos:* `glb_exporter.gd`, `body_view.gd`,
  `body_actions.gd`, `probar_exportar.gd`, `probar_glb_en_blender.py`, `README.md`.
- **C — A + B (recomendada).** La casilla para quien posa o anima en Blender, y la nota y la prueba de ida y vuelta
  para todos.
- **D — Limpieza aparte** (idea para el listado, no para F41): quitar el vacío `_PhysicalBoneSimulator3D_N` y el «2»
  de los nombres. Cambia el `.glb` normal: otra tarea.

**Recomendación en una frase:** C, porque A arregla el único dato que hoy se pierde y B quita los huesos torcidos sin
tocar el `.glb` que usa Godot.

Decisiones del responsable (2026-12-07): (1) C. (2) Con la casilla, solo el `.glb`. (3) D64 en `ruta/DECISIONES.md`,
excepción a D11 solo para el perfil Blender.

## 5. Diseño (si se elige B o C)

```gdscript
## GlbExporter: un argumento más al final de start/prepare/build/save (por defecto, como hoy).
static func start(..., cache: Variant = null, for_blender := false) -> Dictionary
#   CharacterBaker.prepare_bake(mesh, skeleton, t_pose, t_pose and not for_blender, ...)
```

1. `CharacterBaker` no cambia: con `profile_axes = false` ya deja `bases` vacías (es lo que se midió).
2. `GlbExporter.write(character, null, path)` no escribe `.tres`; `save(..., for_blender)` pasa `null`.
3. `body_view.start_export(use_cache, for_blender)`; `finish_export` con `job["for_blender"]`: solo `write` (sin
   `ExportScene` ni pelo). `body_actions.gd`: casilla «Para Blender» **dentro del diálogo de guardar**
   (`FileDialog.add_option(nombre, [], 0)`, comprobada en 4.7.2: `get_selected_options()` da `{"Para Blender": bool}`
   tras abrirlo). El aviso dice «Guardado para Blender» y solo la ruta del `.glb`.
4. Sin la casilla, todo igual: el `.glb` normal idéntico byte a byte.

## 6. Pruebas

- `probar_exportar.gd`: escribe también `pruebas/fase_3/salida/b/neutro.glb` y `al_azar.glb` (pose T, para Blender),
  con las comprobaciones que ya tiene la pose T salvo los ejes.
- `probar_glb_en_blender.py`: «hay 4 .glb» pasa a 6 (cambia el requisito, no un límite); en `b/`, como mucho 4 huesos
  de cadena a más de 5° de su hijo (`# PROVISIONAL`, medido: 4); ida y vuelta de `prenda/visible.glb` con
  `export_vertex_color="ACTIVE"`: huesos ≤ 0,01 mm y ≤ 0,01° (`# PROVISIONAL`, medido 0,00), misma cuenta de esquinas
  de prenda (5701) y de boca (2596), 4 anclajes.
- Control negativo: con las opciones por defecto la prenda sale 80268 (falla, medido); exportar `b/` con ejes → 29
  huesos torcidos (falla).
- Para A sola: solo la ida y vuelta en `probar_glb_en_blender.py`.

## 7. Trampas

- `FORTUNE` arregla la vista pero cambia el reposo al reexportar (47 nodos, hasta 62°).
- El exportador de Blender, por defecto, escribe el color por vértice sin alfa (`export_vertex_color="MATERIAL"`).
- La longitud de los huesos la pone el importador; desde el `.glb` no se controla (no hay dato en glTF; no se ha
  comprobado si alguna extensión lo permite).
- `Root` en «para Blender» queda tumbado (875 mm, hacia atrás): su hijo `Hips` está justo encima, pero el eje Y del
  reposo de MPFB no apunta allí. Es solo de vista.
- No se toca: `character_baker.gd`, `export_scene.gd`, `blender/`, `datos/`, límites existentes.

## 8. Resultado (2026-12-07)

Archivos: `glb_exporter.gd`, `app/body_view.gd`, `app/body_actions.gd`, `pruebas/godot/probar_exportar.gd`,
`pruebas/fase_3/probar_glb_en_blender.py`, `README.md` (apartado «Usar el personaje en Blender»), `ruta/DECISIONES.md`.

| | Medida |
| --- | --- |
| `.glb` normal (`t/`, `a/`, `prenda/` y el del camino del editor) | idéntico (sha256) |
| Huesos a más de 5° de su hijo en Blender, `b/` | 4 (Root 91°, UpperChest 7–10°, manos 7°); con ejes, 29 |
| Ida y vuelta con «Active» | 56 huesos, 0,0006 mm, 0,00°; prenda 5701 → 5701, boca 2596 → 2596, 4 anclajes |
| `b/` | sin `.tres` |

Control negativo (a mano, deshecho): la casilla sin quitar los ejes → 2 FALLOS; ida y vuelta con «Material» (por
defecto) → 1 FALLO (prenda 5701 → 80268). Pasan `probar_exportar`, `probar_prenda_exportada`, `probar_exportar_hilo` y
`probar_glb_en_blender` (0 fallos). `probar_acciones` da 1 FALLO («una pose fija no cambia con el tiempo») que ya
estaba: sale igual quitando a mano todo lo de F41 (anotado también en F39).
