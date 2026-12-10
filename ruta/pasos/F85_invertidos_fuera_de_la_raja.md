# F85 — Triángulos invertidos fuera de la raja del ojo en `probar_expresiones.gd`

Nivel: fuerte (regenera `cuerpo.glb`).

## Causa (medida el 2026-12-10, cuerpos de `probar_expresiones.gd`, semilla 38)
- 550 invertidos fuera de la raja, en 67 casos: parpadeo 6 (anime) a 58 (`azar_1`); happy hasta 36, angry 10,
  surprised 6, sad 2, visemas 2–8.
- **Dónde:** triángulos pequeños (0,01–2 mm², algunos casi planos) junto al lazo del ojo (esquina de fuera, debajo de
  la esquina de dentro), en la mejilla bajo el ojo (happy), en las comisuras y el labio (visemas, surprised) y en la
  ceja (angry). En la cara anime, solo los 6 del parpadeo (los de M5).
- **Por qué:** cada expresión es un desplazamiento fijo, calculado sobre la cara anime. Otra cara (deslizadores)
  deforma esos triángulos y el mismo desplazamiento los cruza. No hay un culpable: quitando un deslizador cada vez en
  los cuerpos al azar, bajan con muchos (Complexión, Cabeza › Ancho y Alto, los de Ojos, `boca_anime`, Boca › Ancho,
  Alto y Posición, Nariz, `lip_lower`…). Solos, a 0 o a 1: el parpadeo con Complexión (10/24), Cabeza › Ancho (28) y
  Alto (18/14); happy y sad con Cabeza a 0; las visemas con `boca_anime` a 0.
- **Parpadeo (316 de 550):** (1) en `cara_anime.EyeFit.lid_delta`, la piel del anillo (no lazo ni bolsa) que en otra
  cara cae entre los dos arcos de su columna no recibe movimiento (0 mm junto a vecinos que suben 5 mm): un agujero.
  (2) Cerca de las esquinas, el propio lazo se dobla al cerrar (el arco de arriba, empinado, cae sobre el de abajo y la
  arista del lazo se da la vuelta): el triángulo lazo-lazo-piel se invierte haga lo que haga la piel (los 6 de M5).
  (3) La piel de encima sigue a la columna mayor de LID_WIDTH a los lados y alcanza al párpado en tiras de 0,3–0,5 mm.
- **Happy, visemas, surprised (234):** la deformación `boca` (happy: 102 → 26 sin ella) y el giro de `mandibula`
  (aa, ee, ih: 0 sin él) se calculan una vez sobre la boca anime; en otras bocas pliegan la tira de la comisura.
  **Angry (18):** las unidades ARKit (ceja).

## Lo que se probó y no sirve (prototipo, medido sobre los 21 cuerpos de la prueba)
- Suavizar el desplazamiento donde se invierte, entrenando con otras caras: no converge y el parpadeo empeora (550 → 940).
- La piel junto al lazo sigue al lazo (radio 1–8 mm): 316 → 252 en el mejor caso, la cara anime de 6 a 8–14.
- LID_KAPPA 0 / 0,25, LID_WIDTH 1 / 4 mm (con el arreglo del agujero): 464–654, no mejora a (1) solo.
- Correcciones `expr_<x>*<forma>` de `boca` y `mandibula` (como F81) para `boca_anime` y hasta 18 formas de la boca:
  happy 102 → 38–68, pero las visemas empeoran (aa 28 → 50) y serían 7–126 formas más (> 1 MB).

## Diseño
- `blender/cara_anime.py`, `EyeFit.lid_delta`: la piel del anillo que queda entre los dos arcos de su columna sigue al
  párpado más cercano (como la de justo encima o debajo, con h = 0). Solo cambia esa piel: lazo, bolsa, la cara anime
  (6 invertidos, los mismos) y `ojos.json`, igual. Lo usan solo las expresiones (parpadeo y «parpados»).
- Regenerar `godot/datos/humana/` con `exportar_datos.py` (cambian las `expr_*` y los sha256; malla, huesos, formato,
  `version`, presets y nombres de formas, no).
- Lo que queda (esquinas del lazo, comisura con la boca y la mandíbula, ceja) se acepta: `probar_expresiones.gd`
  comprueba que no pasa del peor cuerpo medido por expresión (`MAX_INVERTED`, PROVISIONAL).

## Archivos
`blender/cara_anime.py`, `godot/datos/humana/` (regenerado), `pruebas/godot/probar_expresiones.gd` (límites).

## Prueba
`probar_expresiones.gd` (sin tocar), `pruebas/fase_3/probar_expresiones_m5.py` y `probar_expresiones.py` (con la
carpeta de antes), `probar_ojos_extremos.py` (usa `blink_delta`), `probar_carga.gd` y la autoprueba. Control negativo:
sin el arreglo, el prototipo y la prueba vuelven a 316 invertidos con el parpadeo.

## Estado
Hecho (2026-12-10). El usuario aprueba aceptar lo que queda: `probar_expresiones.gd` comprueba `MAX_INVERTED` por expresión (peor cuerpo medido, PROVISIONAL) en vez de 0; en verde.
- Invertidos fuera de la raja (21 cuerpos de la prueba): 550 → 474. Parpadeo 316 → 240 (peor `azar_1` 58 → 36; anime
  6, igual); happy 102, visemas 92, angry 18, surprised 16, sad 6, sin cambios. Hueco del parpadeo igual (3,207 mm).
- Cambian 9 correcciones (`expr_blink*gender_incr`, `*head_height_decr`, `*head_width_decr`,
  `*cuenca_plana*head_height_incr`, hasta 5,3 mm, y `expr_surprised*eye_spacing_incr`, 0,13 mm); la cara anime, igual
  (≤ 0,0001 mm). `cuerpo.glb` +328 bytes.
- Lo que queda: tiras de 0,3–0,5 mm junto al lazo en las esquinas del ojo (el lazo se dobla al cerrar) y en la piel de
  encima del párpado; la comisura con `boca` y `mandibula`; la ceja con angry. Aceptado.
- `pruebas/fase_3/probar_expresiones.py` ya tenía 13 FALLOS antes de F85 (cuenta la raja del ojo como invertidos); con
  la carpeta de antes suma «las formas de antes, idénticas» (a propósito: cambian 9 correcciones).
