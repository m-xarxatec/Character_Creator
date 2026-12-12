# F112 — `probar_textura_pieza` da 3 fallos

> Ficha del 2026-12-12 (nivel: simple).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que `probar_textura_pieza` vuelva a TODO BIEN sin dejar de vigilar lo que vigilaba.
**Hecho cuando:** da TODO BIEN sin ventana y sigue detectando un parámetro de más y un `.glb` distinto.

## 2. Causa (medida el 2026-12-12)

- «los demás parámetros, los de siempre» (2 fallos, clásica y anime): M61b1 pasó las listas `zone_*` del shader de piezas
  de 8 a 32 (`PieceShader.ZONES`, aprobado); la prueba las espera de 8, escrito a mano.
- «sin textura: el .glb, mismo sha256» (1 fallo): la referencia local `pruebas/capturas/13.3h/antes/plano.glb` (fuera de
  git) es del 2026-12-11 11:36, antes de M67. Comparado por dentro con el `.glb` de hoy: solo cambian las posiciones (y
  sus formas) de `ojo_l`, `ojo_r`, `linea_l/r` y `linea_inferior_l/r`, que es el ojo plano de M67; cuerpo, medias, halo,
  las 3 mallas de la daga, materiales e imágenes, iguales byte a byte.

## 3. Archivos

- `pruebas/godot/probar_textura_pieza.gd`: el tamaño de las listas esperadas sale de `PieceShader.ZONES` (ya precargado),
  no de un 8 escrito a mano; `--guardar-referencia` guarda el `.tres` sin la línea del recorte (M60b), igual que lo compara
  (antes la guardaba dentro y la referencia nueva nunca cuadraba).
- Regenerar la referencia (con OK del usuario): `-- --guardar-referencia` con ventana sobre el código de hoy (guarda
  también el `.tres`, que solo se compara con ventana).
- **No se tocan:** el núcleo, ningún límite numérico.

## 4. Pruebas

`probar_textura_pieza` TODO BIEN, sin ventana y con ventana; también `probar_mapa_zonas`.
Control negativo (deshecho a mano): poner `ZONES + 1` en la lista esperada -> saltan los dos «los demás parámetros»;
cambiar un byte de la copia de la referencia -> salta «mismo sha256».

## Estado

Hecho el 2026-12-12 con el OK del usuario (asume que el ojo de M67 queda como referencia). Referencia anterior en el
scratchpad de la sesión (no se guarda).
