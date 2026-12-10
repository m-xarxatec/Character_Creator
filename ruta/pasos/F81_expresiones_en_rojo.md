# F81 — `probar_expresiones.gd` en rojo (2 FALLOS)

Nivel: fuerte (si se arregla, regenera `cuerpo.glb`).

## Causa (medida el 2026-12-10)
No lo provocó M30b. Los 2 fallos están desde M5 (fila de M5 en `PLAN.md`: «Fallan como en 9.7.2»), y el parpadeo
invierte triángulos desde el 9.7.1.
1. **Invertidos:** «anime + blink» da 186, lo mismo que en M5: las formas del parpadeo no han cambiado. Casi todos son
   de la raja del ojo cerrado (M5: 180 de 186). Se suman unos pocos (2–36) de `happy`, visemas, etc. en cuerpos al azar.
2. **El ojo no cierra:** el parpadeo es un desplazamiento fijo, calculado sobre el cuerpo de serie. Con otras formas de la
   cabeza ya no junta los párpados. Medido quitando un deslizador cada vez (cuerpos al azar, semilla 38): lo abren sobre
   todo `cuenca_plana` por debajo de 1, `head_size`, `head_height`, `gender` y `eye_corner`; peor caso `azar_8`, 17,2 mm.
- Por qué cambiaron los números (M5: 7,6 mm; ahora 17,2 mm): los cuerpos al azar ponen al azar **todas** las claves;
  M27, M30 y M30b añadieron claves, así que con la misma semilla salen cuerpos distintos.

## Arreglo posible (lo decide el usuario)
- **A. Datos:** correcciones `expr_blink*<forma>` para las formas de cabeza (como las 50 `expr_<x>*eye_*` de M5),
  hechas en `blender/expresiones.py`, y regenerar `cuerpo.glb`. Arregla el hueco; los invertidos de la raja, no.
- **B. Prueba:** no contar los triángulos de la raja del ojo cerrado (el ojo cerrado los pliega siempre) o medir el hueco
  solo con los deslizadores que el parpadeo corrige. Es cambiar lo que comprueba la prueba: necesita aprobación (§3.2).
- A y B se pueden combinar.

## Diseño aprobado: A + B (2026-12-10)
- **A.** `blender/expresiones.py`: tupla `BLINK_FIXES` (lista fija, medida) con las formas de cabeza que cambian el
  parpadeo; para `blinkLeft` y `blinkRight`, una corrección `expr_<blink>*<forma>` por cada una, al final (detrás de las
  50 de M5). Corrección = parpadeo(anime + forma) − parpadeo(anime). Las formas que ya están a 1 en `fit.anime`
  (`cuenca_plana`): corrección = parpadeo(anime) − parpadeo(anime − forma), y la base del parpadeo la resta (en el
  cuerpo anime todo queda igual que ahora). `head_size` es escala de hueso: no lleva corrección (el hueco de diseño,
  0,2 mm, crece con la cabeza).
- `pruebas/godot/recetas_expresiones.gd`: la misma `BLINK_FIXES` (copia de la de Python, como `FIXES`).
- Regenerar `godot/datos/humana/` con `exportar_datos.py` (cambian `cuerpo.glb` y los sha256 del manifiesto; malla,
  huesos, formato y `version`, no).
- Al medir (2026-12-10) salió que las dos pruebas de Blender que leen el parpadeo (`pruebas/fase_3/probar_expresiones.py`
  y `probar_expresiones_m5.py`) toman `expr_blink*` solo como el parpadeo de la cara anime: se adaptan sin tocar
  límites (la lista de nombres esperada y, en la cara anime, el parpadeo suma su corrección de `cuenca_plana`, que allí
  pesa 1, como en el editor; la m5 pasa también las formas de `BLINK_FIXES` a `expression_shapes`).
- **B.** `pruebas/godot/probar_expresiones.gd`: con «blink», los triángulos de la raja (sus 3 vértices en la `bolsa`
  de un ojo de `ojos.json`, que incluye el lazo; como `probar_expresiones_m5.py`) no cuentan como invertidos; se
  imprimen en una MEDIDA. Todo lo demás se cuenta igual. Límites sin tocar.

## Archivos
`blender/expresiones.py`, `pruebas/godot/recetas_expresiones.gd`, `pruebas/godot/probar_expresiones.gd`,
`pruebas/fase_3/probar_expresiones.py`, `pruebas/fase_3/probar_expresiones_m5.py`, `godot/datos/humana/` (regenerado).

## Prueba
`(ulimit -v 4000000; timeout 900 godot --headless --path pruebas/godot -s probar_expresiones.gd)` en verde; además
`probar_carga.gd`, `probar_glb.gd`, `probar_importado.gd` (leen las recetas), las dos de Blender (con la carpeta de
antes) y la autoprueba. Control negativo: sin la
corrección de `cuenca_plana` el hueco vuelve a saltar; sin la exclusión de la raja, vuelven los invertidos.

## Estado
Aprobado A + B por el usuario (2026-12-10). Hecho; la prueba sigue en rojo (2 FALLOS), espera decisión:
- Hueco: peor 17,2 → 3,2 mm (`azar_8`); cada deslizador solo, ≤ 0,3 mm salvo `head_size` a 1 (0,5 mm: la escala de
  hueso agranda el hueco de diseño de 0,2 mm). Lo que queda son mezclas (`cuenca_plana` baja con `eye_corner`, etc.):
  necesitaría correcciones de segundo orden `expr_blink*cuenca_plana*<forma>`, que cambian las 20 de M5.
- Invertidos fuera de la raja: 6 con el parpadeo en la cara anime (los mismos de M5, que su prueba admite con
  `BLINK_INVERTED` 6) y 2–36 de otras expresiones (happy, visemas…) en cuerpos al azar, que A no toca.
- `probar_expresiones.py` (Blender) con la carpeta de antes: «las formas de antes, idénticas» falla a propósito (solo
  cambian `expr_blinkLeft` y `expr_blinkRight`, 6,3 mm: su base es ahora la cara sin `cuenca_plana`).
