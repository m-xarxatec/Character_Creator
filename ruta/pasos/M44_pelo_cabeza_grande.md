# M44 — Pelo con la cabeza muy grande en el .glb

> Ficha del 2026-12-10 (nivel: fuerte). Fila M44 del listado. Escrita tras leer `character_baker.gd`, `mesh_baker.gd`,
> `proportions.gd`, `hair_chains.gd`, `hair_physics.gd`, `t_pose.gd`, `probar_cadenas_pelo.gd`, `probar_fisica_pelo.gd`,
> `probar_piezas.gd` (`_neck_depth`) y las filas PE.3b, PE.4b y RE.1b de `PLAN.md`. No existía arreglo.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que con Cabeza › Tamaño ×2,5 el pelo del `.glb` no se meta en cuello y hombros más que en el editor.
**Hecho cuando:** con bob02, long01 y hair_long a ×2,5, lo más hundido del pelo en cuello, hombros y brazos en el `.glb`
(pose T) no pasa, vértice a vértice, de lo del editor (pose A) + `EXTRA_MM`; el pelo lejos de la piel (y fuera) no cambia.

## 2. Nivel

Fuerte: toca el horneado de exportación (hilo, pose T) y hay que medir antes de arreglar.

## 3. Causa (medida, no supuesta)

Medido con un script de prueba (vértice de piel más cercano y su normal), cabeza ×2,5:

| Peinado | Editor (pose A) | `.glb` pose A | `.glb` pose T |
| --- | --- | --- | --- |
| bob02 | 7 vért., 31,0 mm | igual | 20 vért., 49,5 mm (hombro 42 mm) |
| long01 | 48 vért., 62,9 mm | igual | 63 vért., 59,4 mm (hombro 58 mm) |
| hair_long | 60 vért., 43,4 mm (solo brazo) | igual | 76 vért., 49,9 mm (hombro 36 mm, 32 vért.) |

- Pesos, escala de `Head` y horneado de la Proporción dan **lo mismo** en el editor y en el `.glb` en pose A (0,0 mm).
- La física del editor quieta no mueve el pelo (0,0 mm).
- La diferencia es la **pose T** del `.glb` (D11): la clavícula sube (25 %) y el hombro y el brazo suben dentro del pelo,
  que pesa en `Head` y en las cadenas (no se mueven). Con la cabeza a ×1 el pelo no llega a los hombros; a ×2,5, sí.
- En un juego, el muelle con choques en hombros y brazos lo aparta (así lo hacen VRM y VRoid), pero el `.glb` quieto no.

## 4. Archivos

- Nuevo: `godot/addons/creador/hair_contact.gd` (núcleo, solo arrays: vale en el hilo de `compute_bake`).
- Tocado: `godot/addons/creador/character_baker.gd` (`prepare_bake` lee las matrices de reposo; `compute_bake` llama a
  `HairContact.ride`).
- Prueba nueva: `pruebas/godot/probar_pelo_cabeza_grande.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: pesos de la malla base y de los peinados, esqueleto, `t_pose.gd`, presets, manifiesto, formato, límites
  existentes, la física (`hair_physics.gd`).

## 5. Diseño (una frase cada decisión)

1. **Solo en pose T y con cadenas:** el pelo que cuelga (vértices con peso en un `x_pelo_*`) es el único que llega a los
   hombros; en pose A el `.glb` ya es igual que el editor y no cambia.
2. **El pelo que toca la piel en pose A va con ella:** para cada vértice que cuelga, la piel más cercana en pose A
   (reposo con la escala de Proporción, lo que se ve en el editor); posición nueva =
   `lerp(pelo_T, pelo_A + (piel_T − piel_A), w)`. Es lo que hace una tela apoyada: no corta el pelo ni lo empuja a saltos.
3. **Peso `w`:** 1 si el vértice está dentro de la piel o a `NEAR` (0,01 m) o menos; baja suave hasta 0 a `FAR`
   (0,04 m): más allá, el pelo no cambia. Ambos `# PROVISIONAL`. Con la cabeza a ×1, el pelo largo apoyado en los
   hombros también sube con ellos en pose T (antes se quedaba dentro).
4. **Piel de la cabeza y el cuello:** no se mueve en pose T (piel_T = piel_A), así que ahí no cambia nada.
5. **Coste:** un horneado más del cuerpo y del pelo (en el hilo) y una rejilla de 4 cm; solo cuando hay cadenas.
6. **Normales y formas del pelo:** no se tocan (el giro es pequeño; el pelo no tiene expresiones).

## 6. Prueba

`(ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_pelo_cabeza_grande.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')`

- Con bob02, long01 y hair_long, cabeza ×2,5: hundido máximo en cuello, hombros y brazos en el editor (MeshBaker, pose A)
  y en el `.glb` (`CharacterBaker.bake`, pose T). Falla si el `.glb` pasa del editor + `EXTRA_MM` (`# PROVISIONAL`).
- El pelo a más de 6 cm de la piel y fuera de ella, igual que el editor (≤ 0,01 mm).
- Control negativo: quitar la llamada a `_ride_hair` → falla el hundido en los 3 peinados (28–34 mm de más).

**Medido (2026-12-10):** de más en un vértice 1,1 / 7,5 / 6,2 mm (bob02 / long01 / hair_long); hundido máximo del
`.glb` 24,5 / 59,7 / 37,0 mm (antes 49,5 / 59,4 / 49,9; editor 31,0 / 62,9 / 43,4). Horneado +20–40 ms. `EXTRA_MM` = 10.

## 7. Trampas

- El `.glb` está apoyado en el suelo (`to_ground`): comparar pelo y piel del mismo horneado.
- Las binds de las cadenas no tienen nombre (`add_bind`): el nombre sale del hueso (`job["names"]`).
- Medir el hundido con la piel entera en la rejilla (no solo cuello y hombros): si no, el pelo junto a la mandíbula cuenta
  como «dentro del cuello» (falso positivo visto al medir).

## 8. Juicio visual

Exportar con Cabeza › Tamaño al máximo y bob02, long01, hair_long y la trenza; abrir el `.glb` y mirar nuca y hombros.

## 9. Si te atascas

Plan B: subir solo el pelo por la normal de la piel hasta fuera (más saltos). Plan C: girar las cadenas en la exportación
(cambia los huesos del `.glb`: pedir OK).
