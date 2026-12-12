# F111 — probar_exportar_datos: versión rápida para la batería

Nivel: simple. Archivos: `pruebas/fase_2/probar_exportar_datos.py`, `pruebas/bateria.sh`.

- Hoy: ~1086 s (F105). Casi todo son cuerpos de MPFB: 243 esquinas (5 macros a 0, 0,5 o 1) y 243 al azar.
- Diseño: argumento `-- --rapida`: esquinas solo a 0 o 1 (32, las más extremas) y los 27 primeros cuerpos al azar
  (misma semilla: son los mismos 27 primeros que en la larga), y genera los datos una sola vez (sin «generar dos veces
  da los mismos sha256»: con solo menos cuerpos tardaba 737 s, medido). Lo demás (formas sueltas, macros combinadas, huesos,
  pesos cruzados) igual. Sin argumento, la larga de siempre.
- `bateria.sh`: lanza esta prueba con `-- --rapida` (función `args_blender`). Los límites de error no cambian; el límite
  de tiempo de 1500 s se deja (quitarlo es cambiar un límite: requiere propuesta con la medida).
- La larga se pasa a mano al tocar `blender/exportar_datos.py`, `deslizadores.csv` o los cálculos de macros.
- Prueba: la rápida da `RESULTADO: 0 fallos` y se mide su tiempo; control negativo: la rotura de la cabecera
  (`_scale` sin escalar) también la detecta la rápida.

## Estado

Hecho el 2026-12-12 (el usuario pidió F111, M71b y F113 seguidas). Medido por `bateria.sh` con filtro: solo menos
cuerpos, 737 s; además generando una vez, 387 s (0 fallos; 32 esquinas y 26 al azar comparados, 1 saltado por hueco de
MPFB). Control negativo con la rápida (`_scale` sin escalar): 1 FALLO «un target con alcance: orejas» (1,627 mm); deshecho.
