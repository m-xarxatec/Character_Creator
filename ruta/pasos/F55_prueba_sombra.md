# F55 — Prueba de sombra recibida

> Ficha del 2026-12-07 (nivel: simple). Pedido: mirar el FALLO de `probar_sombra` («`shadow_receive 0,5`», visto en F36 sin ventana).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que `probar_sombra` no dé un FALLO falso sin ventana.
**Hecho cuando:** con ventana da TODO BIEN (Forward+ y Mobile); sin ventana dice «AVISO: necesita ventana». Sin tocar límites ni shader.

## 2. Archivos

- Tocado: `pruebas/godot/probar_sombra.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md` (casilla de coste, F36).
- No se tocan: shaders, límites, exportador, malla, huesos.

## 3. Causa

No es el shader: con ventana todo pasa. Sin ventana (`--headless`) el viewport no devuelve imagen (textura nula), los píxeles salen (0,0,0) y la prueba daba un FALLO falso.

## 4. Arreglo

Al empezar, si `DisplayServer.get_name() == "headless"`, imprime el AVISO y sale con 0.

## 5. Medidas (con ventana)

- Forward+: sin sombra 0,58 ms por fotograma, con sombra 0,73 ms.
- Mobile: sin sombra 12,75 ms (calentamiento del primer bloque), con sombra 0,63 ms; no comparable.

## 6. Pruebas

`probar_sombra` con ventana: TODO BIEN (Forward+ y Mobile). Sin ventana: AVISO. Control negativo: quitar el guardia da otra vez 1 FALLO sin ventana.
