# M30b — Orejas de elfo y forma del pie

> Ficha del 2026-12-09 (nivel: medio). Fila M30b del listado; sigue a §6 de `M30_deslizadores_pies_dedos_orejas.md`.
> Escrita tras leer `deslizadores.csv`, `exportar_datos.py` (`shape_specs`, `own_shapes`), `formas_propias.py`, los
> targets de MPFB 2.0.18 (`ears/`, `feet/`, medidos) y las pruebas que cuentan filas y formas.
> **Aprobado por el usuario (2026-12-09):** formas nuevas, regenerar `datos/humana/`, cuentas de las pruebas y sha256.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** orejas de elfo de anime (largas, hacia los lados y un poco caídas) y forma del pie.
**Hecho cuando:**
1. Orejas (un deslizador para las dos): «Altura» (`ear_height`, MakeHuman `ear-trans-down/up`), «Inclinación»
   (`ear_tilt`, `ear-rot-backward/forward`) y «Elfo» (`ear_elf`, forma propia: a la izquierda punta larga alzada, a la
   derecha punta larga caída hacia fuera y atrás).
2. Pies: «Ancho» (`foot_width`, `foot-scale-horiz`) y «Largo» (`foot_length`, `foot-scale-depth`), de dos lados;
   «Tobillo» (`ankle`, `measure-ankle-circ`), uno.
3. 16 formas nuevas (396 → 412). Las de antes, la malla neutra y los huesos neutros, idénticos.
4. Simetría, Deshacer, azar, presets (los viejos leen neutro) y `.glb` (se hornean) funcionan sin código nuevo.

## 2. Por qué una forma propia

Medido en los targets: la punta de MakeHuman (`ear-shape-pointed`) sube 23,6 mm hacia arriba y atrás; con Tamaño ×1,3
la oreja crece ~14 mm. Ningún target lleva la punta hacia fuera y abajo, y el giro (`ear-rot`) mueve 10 mm.
No dan una oreja de elfo larga y caída: hace falta `ear_elf`.
Quedan fuera (para no pasar de ~16 formas): lóbulo (`ear-lobe`), borde (`ear-flap`) y posición (`ear-trans-forward`).

## 3. Archivos

- `blender/formas_propias.py`: zona `ears` (vértices que mueve `l-ear-wing-incr` > 2 % de su máximo, con su
  simétrico) y `ear_elf_decr` / `ear_elf_incr` en `world_shapes` y `SHAPES`.
- `blender/formas_propias_zonas.json`: regenerado con `--zonas` (las 3 zonas de antes, idénticas).
- `godot/datos/humana/deslizadores.csv` (6 filas) y regenerados `cuerpo.glb`, `articulaciones.json`, `ojos.json`,
  `manifiesto.json` (`version` sigue en 3).
- `godot/app/textos/ayuda_deslizadores.csv` (6 ayudas).
- Pruebas: `probar_carga.gd` (formas y filas), `probar_panel.gd` (filas; buscar «ancho» 9 → 10), `probar_edicion.gd` (simetría y Deshacer de
  `foot_width` y `ear_elf`), `pruebas/fase_6/probar_formas_propias.py`
  (zona permitida de `ear_elf`).
- Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: núcleo, interfaz, presets, huesos, malla base, tolerancias.

## 4. Diseño de `ear_elf` (ejes de Blender: Z arriba, atrás = +Y, fuera = ±X)

Por oreja: `h` = altura del vértice sobre el centro de la zona en el eje U = (0; 0,6; 1) (arriba y atrás);
`f = suave(h / h_max)`, `g = suave((|x| − x0) / (x1 − x0))` con x0 = |x| máximo del borde de la zona + 0,5 mm
(el borde no se mueve) y x1 = |x| máximo de la zona. Peso `w = f·g / máx`; desplazamiento = `ELF_LENGTH` (40 mm) × w ×
dirección: caída (1; 0,8; −0,35), alzada (0,6; 0,6; 1), normalizadas. Simétrica y con `unflip` (0 invertidos; con
alzada (0,35; 0,6; 1) `unflip` dejaba la punta en 16,6 mm).
Peso por posición, no por anillos: la cara de delante y la de detrás de la oreja se mueven igual (sin pliegues).

## 5. Prueba

- `probar_formas_propias.py`: `ear_elf_*` simétricas, solo en su zona, 0 invertidos (también en cuerpos extremos).
- `probar_carga` (412 formas, 74 filas), `probar_panel` (85 filas: 73 deslizadores, 12 con dos lados), `probar_edicion`,
  `probar_aleatorios` (10 cuerpos al azar con todas las filas → `.glb` igual que en memoria), `probar_deslizadores.py`,
  autoprueba.
- Comparación de datos: las 396 formas de antes y la malla neutra, idénticas al `.glb` de antes.
- Control negativo (visto): `elf_ear` sin la oreja derecha → «ear_elf_*: simetrica» falla (30,5 mm).

## 6. Coste

Estimado: 16 formas, +1,2 MB en `cuerpo.glb`, ~+21 MB de memoria. Real: 16 formas, `cuerpo.glb` 28,72 → 29,79 MB
(+1,07); al cargar la especie sin ventana, pico +6,9 MB (con ventana sin medir). Regenerar: 7 min 10 s, 2,75 GB.
`exportar_datos.py` borra del manifiesto `grosor.png`, `maquillaje.png` y `regiones.png` (los pone
`generar_zonas_piel.py`): se reponen sus sha256 (malla base y UV iguales, los archivos no cambian).

## 7. Juicio visual

Oreja de elfo larga y caída (Elfo a la derecha, con Forma puntiaguda, Tamaño y Despegadas), alzada, Altura e
Inclinación; pie ancho, estrecho, largo, corto y tobillo, descalzo y con zapatos. Lo juzga el responsable.
