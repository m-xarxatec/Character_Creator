# M45 — Hombros de la mujer musculada

Nivel: fuerte (regenera `cuerpo.glb`).

## Causa (medida el 2026-12-10, `probar_formas_propias.py` y un prototipo en el scratchpad)
- `shoulder_height_decr` al 100 % invierte 4 triángulos (2 por lado) en los 4 cuerpos con Complexión 0 (mujer),
  Músculo 1 y Grasa 1 (el pecho no influye). Es la única forma propia que invierte en las 32 esquinas.
- **Dónde:** el lado del hombro, junto a la axila (vértices 1653, 1664, 1665 y 1668 y sus simétricos; triángulos
  2629, 2688, 15866 y 15927; 20 y 28 mm², mirando hacia fuera).
- **Por qué:** la forma baja cada vértice 30 mm × su peso en los huesos del brazo (peso del neutro). Ahí el peso pasa
  de 0,46 a 0,75 entre vértices que en ese cuerpo están casi a la misma altura (2,8 mm): el de arriba baja 20,8 mm y
  el de abajo 15,6 mm, lo adelanta y el triángulo se da la vuelta. En el neutro esos triángulos son más altos.
- Probado y no sirve: relajar el desplazamiento (con 1 a 4 anillos alrededor): sigue en 4; reducirlo a la mitad
  (`unflip`): 0, pero deja un hueco de 19 mm en 30 vértices.

## Diseño
- `blender/formas_propias.py`: `untangle(delta, skins, triangles, mirror)`: mientras algún triángulo se dé la vuelta
  en alguno de los cuerpos (como mucho `UNFLIP_PASSES` veces), cada vértice de esos triángulos toma la media del
  desplazamiento de sus triángulos invertidos (el triángulo baja entero) y se simetriza. `untangle_shapes(shapes,
  skins, triangles, mirror)` lo aplica a `UNTANGLE` (`shoulder_height_decr` y `_incr`); los huesos no cambian.
- `blender/exportar_datos.py`, `own_shapes`: lo llama con todas las esquinas de las macros (`bodies`), en el espacio
  de la malla. Solo cambian esos vértices de `shoulder_height_decr` (prototipo: 8, como mucho 2,6 mm).
- Regenerar `godot/datos/humana/` con `exportar_datos.py` (cambian `cuerpo.glb` y los sha256; malla, huesos, pesos,
  formato, `version`, presets, `articulaciones.json` y nombres de formas, no).

## Archivos
`blender/formas_propias.py`, `blender/exportar_datos.py`, `pruebas/fase_6/probar_formas_propias.py`,
`godot/datos/humana/` (regenerado).

## Prueba
- `probar_formas_propias.py` (ampliada): aplica `untangle_shapes` como la exportación y en las 32 esquinas cuentan
  todas las formas, no solo `alisado` (límite 0, como el de las 8). Comprueba además que la forma arreglada se
  separa de la de antes como mucho `UNTANGLE_MM` (PROVISIONAL, con la medida real).
- `probar_carga.gd`, la autoprueba y `probar_expresiones.gd`.
- Medida aparte: en el `.glb` nuevo solo cambia `shoulder_height_decr` (y cuánto); el tamaño.
- Control negativo: sin `untangle_shapes` en la prueba, vuelven los 4 invertidos (FALLO).

## Estado
Hecho (2026-12-10), falta revisión visual. Invertidos 4 → 0. En el `.glb` solo cambia `shoulder_height_decr`
(8 vértices, máx. 2,638 mm); `cuerpo.glb` mismo tamaño (32.366.916 B). `UNTANGLE_MM` 3,0 (PROVISIONAL, medido 2,64).
Control negativo: sin desenredar, peor 4 (FALLO).
