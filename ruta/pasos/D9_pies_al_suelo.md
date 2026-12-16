# D9 — Pies al suelo al animar

> Ficha del 2026-12-16 (nivel: fuerte). Rama `trabajo-b`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que los pies no floten ni se hundan al animar con las rodillas dobladas, con cualquier cuerpo.
**Hecho cuando:** con los clips de serie y cuerpos de otras piernas (largas, cortas, bajo, alto, huesos largos, una
pierna más larga), cuando la fuente apoya un pie, el pie más bajo del personaje está en su suelo (± 3 mm).

Medido antes del arreglo: de 10 a 96 mm de error (330 mm con una pierna más larga), también en el cuerpo neutro.
Causa: `PoseRetarget` baja la cadera lo que la fuente, por la proporción de alturas de cadera; con muslo y pierna de
otra proporción, las rodillas dobladas dejan el pie a otra altura.

## 2. Archivos

- `godot/addons/creador/pose_retarget.gd`.
- Se crea `pruebas/godot/probar_pies_animados.gd`. Listado (D9), `PLAN.md`.

## 3. Diseño

1. `PoseRetarget` saca los pies solo: huesos del personaje acabados en `Foot` o `Toes` con pareja (como `FootGround`).
   Guarda el pie más bajo de la fuente en su reposo (`source_floor`) y el del personaje en `capture()` (`target_floor`).
2. En `apply()`, tras los giros y los límites (F22) y antes de la mezcla (F49), `_plant_feet()`: con
   `lift` = altura del pie más bajo de la fuente sobre su reposo, la cadera sube o baja para que el pie más bajo del
   personaje quede a `target_floor + lift × hips_ratio`.
3. Peso: 1 con `lift` < `PLANTED` (2 cm), 0 desde `RELEASED` (6 cm), `smoothstep` entre medias: en el aire (saltos,
   carrera) el clip manda y no hay tirón. Los dos, `PROVISIONAL`.
4. Sin IK: solo se mueve la cadera. Con una pierna más larga, la corta queda algo en el aire (el pie más bajo manda).

Vale en el editor (estudio y clips) y en `ExportScene._bake`, que solo guarda giros: el clip exportado no lleva la
posición de la cadera (ya pasaba antes; apuntado en el listado).

## 4. Prueba

`probar_pies_animados.gd` (sin ventana): 7 cuerpos × 4 clips × 48 instantes. Detecta el fallo: sin `_plant_feet()`,
28 fallos. Siguen pasando `probar_animaciones`, `probar_mas_clips`, `probar_pose_mundo`, `probar_pies_en_el_suelo`,
`probar_limites`, `probar_huesos_largos_gruesos`, `probar_reservas_revisor`, `probar_espada`, `probar_pelo_al_atacar`,
`probar_variante_t`, `probar_exportar_juego` y `probar_giro_animado` (con ventana).

## 5. Juicio visual

En el estudio, con «Caminar», «Correr», «Atacar» y «Sentarse», y cuerpos con piernas largas o cortas: ¿los pies pisan
el suelo sin deslizarse arriba y abajo? ¿Hay algún tirón al despegar el pie al correr?
