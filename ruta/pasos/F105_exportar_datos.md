# F105 — probar_exportar_datos: 2 FALLOS por cuentas viejas y tiempo

Nivel: simple. Archivos: `pruebas/fase_2/probar_exportar_datos.py`, `pruebas/bateria.sh`.

- Tiempo medido: ~1086 s (243 cuerpos aleatorios comparados con MPFB). Con 600 s no termina.
- Causa de los FALLOS: cuentas viejas. M30/M30b (commit 7fcefab) añadieron filas a `deslizadores.csv`. Con el CSV de antes de ese commit: tabla 118 y propias 7; con el de después: tabla 132 y propias 9. La diferencia se explica solo por esas formas (pies, orejas, elfo, hombros, glúteos).
- Aprobado (2026-12-11): la prueba pide 132 formas de la tabla y 9 propias (`shoulder_height`, `buttocks_height`, `buttocks_roundness` en decr/incr, `alisado`, `ear_elf` decr/incr).
- `bateria.sh`: 1500 s solo para `probar_exportar_datos.py` (excepción por nombre en `limite_blender`); las demás siguen con 600.
- Control negativo (sin relanzar 18 min): script `scratchpad/f105/cuenta.py` (Blender -b sobre `exportar_datos`): con el CSV actual `len(expected)==118` da False y `len(own)==7` da False; con 132 y 9 da True. Con el CSV viejo (118/7) las cuentas viejas daban True: la comparación sí distingue.
- Idea apuntada: F111 (versión rápida para la batería).
