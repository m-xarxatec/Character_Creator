# F107 — Las pruebas de formas cuentan leyendo los datos

Nivel: simple. Archivos: `pruebas/godot/probar_formas.gd`, `pruebas/godot/probar_formas_rasgos.gd`.

- Por qué: con cada deslizador nuevo fallaban por números escritos a mano (F93, F105), sin error real.
- Diseño: lo esperado se lee de `deslizadores.csv` con un lector propio de la prueba (`FileAccess.get_csv_line`), no
  con `species_data.gd`: así la prueba sigue comprobando que el programa carga todo lo que declaran los datos.
  - `probar_formas`: valores = filas «Forma» (2 si `lados` = 2); correcciones de macros = formas `a*b…` del `.glb`
    cuyas partes son todas formas de macro (`decr` = `macro:…`); el total de correcciones (303) se compara con el de
    `referencia_reajuste.json` (sale de Blender), no con un número.
  - `probar_formas_rasgos`: filas de cara = filas de las zonas de cara; formas = sus `decr`/`incr` no vacíos.
- Medido hoy (iguales a los números de F93): 76 valores, 81 correcciones de macros, 23 filas y 46 formas de cara.
- Prueba: las dos dan TODO BIEN. Control negativo: que el programa pierda valores (`shape_weights.neutral_values` sin
  los lados `_l`/`_r`) -> falla «76 valores, los de deslizadores.csv» (68); deshecho.

## Estado

Hecho el 2026-12-12 con el OK del usuario. Las dos pruebas TODO BIEN (303 correcciones = referencia; 81 de macros;
76 valores; 23 filas y 46 formas de cara). Control negativo: 3 FALLOS en `probar_formas` (entre ellos «76 valores…»: 68).
