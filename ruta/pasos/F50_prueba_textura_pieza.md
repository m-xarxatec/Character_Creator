# F50 — Prueba de textura de pieza

> Ficha del 2026-12-07 (nivel: simple).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que `probar_textura_pieza` deje de dar los 3 FALLOS antiguos (vistos en F22 y F46).
**Hecho cuando:** da TODO BIEN (con un aviso por la referencia que falta) y sigue detectando un parámetro de más.

## 2. Causa (una frase por fallo)

- `zone_fur`, `zone_fur_density`, `zone_fur_layers` (2 fallos, clásica y anime): MZ.7 añadió a propósito el pelaje al
  shader de piezas (`PieceShader.ZONE_KEYS`) y la prueba no los esperaba; sin pelo valen 0, como los demás `zone_*`.
- sha256 del `.glb` sin textura (1 fallo): la referencia `pruebas/capturas/13.3h/antes/plano.glb` solo se podía sacar con
  el código de antes de 13.3h-c y nunca llegó al repositorio; no se puede regenerar hoy sin inventarla.

## 3. Archivos

- `pruebas/godot/probar_textura_pieza.gd`: los tres `zone_fur*` entran en la lista de parámetros a 0; sin referencia,
  la comparación se salta con `AVISO falta la referencia ... generar con -- --guardar-referencia sobre el código de
  antes de 13.3h-c` (con referencia, se compara igual que antes).
- **No se tocan:** el shader, ningún límite numérico, ninguna referencia.

## 4. Pruebas

`probar_textura_pieza` TODO BIEN (+ aviso); también `probar_piezas`, `probar_materiales`, `probar_material`.
Control negativo (deshecho a mano): quitar `zone_fur_layers` de la lista esperada -> saltan los dos «los demás parámetros».
