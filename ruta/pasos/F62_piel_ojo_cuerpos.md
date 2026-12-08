# F62 — Piel cruzada alrededor del ojo en cuerpos no neutros

> Ficha del 2026-12-08 (nivel: fuerte). Fila F62 del listado. Escrita tras leer `cara_anime.py` (EyeFit, EyeSide,
> `_extend`, `fix_eye_shapes`), `exportar_datos.export_species`, `probar_mandibula.py`, `probar_ojos_extremos.py`,
> `probar_exportar_datos.py` y `probar_formas.gd`. §5 aprobado por el responsable el 2026-12-08 (también «baja» en 4 pares).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la cara anime (calculada sobre el neutro) no cruce la piel ni la bolsa del ojo en otros cuerpos.
**Hecho cuando:** en reposo, 0 cruces del ojo con la cara anime en los cuerpos del editor (Complexión, Músculo,
Grasa) y en los 5 de `probar_mandibula.py` (salvo lo dicho de «baja», §2); los cruces de cuerpos × posiciones de ojo
(MEDIDA de `probar_ojos_extremos.py`) bajan claramente; M5, M7 y F61 no empeoran.

## 2. Medido antes de diseñar (diagnóstico en el scratchpad, `f62/`)

- Causa: las formas de cuerpo de MakeHuman mueven la bolsa del ojo (`inner`) y su corona (anillos 1-5) a su manera,
  pensada para la cuenca honda de MakeHuman. Sobre la bolsa anime (una membrana plana a 0,3 mm de los párpados) ese
  movimiento descuadrado (hasta 1 mm con Complexión) la pliega o la saca por el párpado.
- Reposo, cruces de la cabeza con la cara anime: mayor 4, fuerte 0, baja 28, alto 24, delgada 0; del editor:
  Complexión 1 (masculino, fuerte, flaco) **30 cada uno**, Complexión 0 (delgada, gruesa) 0.
- Una forma sola, en el neutro anime: `gender_incr` 38 cruces, `head_width_decr` 180, `head_height_decr` 24.
- Arreglo probado: en la forma de cuerpo, la bolsa y la corona siguen al lazo (`EyeFit._extend`, lo mismo que ya
  reciben las formas de ojo). Resultado (en reposo): mayor 0, fuerte 0, **baja 4**, alto 0, delgada 0, los 5 del
  editor 0; `gender_incr` 0, `head_width_decr` 16, `head_height_decr` 8. MEDIDA de M7 (5 cuerpos × 50): 7860 → 888.
- «baja» (Altura de MakeHuman, que el editor no usa: allí la altura es escala de Root) deja 4 en la esquina interior.
  Con 8 a 10 anillos en vez de 5 da 0, pero borra hasta 3,9 mm del efecto de Nariz y Orejas junto al ojo: no.
- Cambio de lo que se ve: piel alrededor del ojo, hasta 0,7 mm (Complexión) y 1,0 mm (Ancho de cabeza); bolsa,
  hasta 1,0 mm (Complexión) y 6,2 mm (Ancho de cabeza).

## 3. Diseño

1. `EyeFit.socket_fixes(shapes)`: para cada forma de MakeHuman (no de ojo) que mueve la bolsa distinto que su lazo
   (`SOCKET_FIX_MIN` = 0,05 mm; medido: 9 formas de 0,095 a 6,2 mm, las demás < 0,005 mm), una corrección
   `cuenca_plana*<forma>` = `_extend(d) − d`, huesos quietos. Son 9: `gender_*`,
   `head_width_*`, `head_height_*` y 3 de `muscle_decr*weight_decr`. Motivo: solo actúa con la cuenca anime (peso =
   cuenca × forma, la regla de las correcciones de FORMATO.md); con `cuenca_plana` a 0 el cuerpo sigue siendo MPFB.
2. `exportar_datos.export_species` las añade tras las formas propias (las `expr_*` siguen al final).
3. Tamaño medido: `cuerpo.glb` 28,07 → 28,72 MB (+0,65 MB).

## 4. Archivos

- `blender/cara_anime.py` (método nuevo), `blender/exportar_datos.py` (1 línea), `godot/datos/humana/` regenerado,
  `godot/datos/FORMATO.md` (una línea: la corrección nueva).
- Pruebas: `probar_mandibula.py` (comprobación nueva), `probar_ojos_extremos.py` y `probar_expresiones_m5.py` (sus
  cuerpos con la corrección, como en el programa), y **§5**.
- No se tocan: presets, huesos, pesos, deslizadores, formato del proyecto, malla base, el núcleo de Godot.

## 5. Pruebas existentes que cambian (aprobado)

- `probar_exportar_datos.py`: «correcciones hechas de formas de macro» y «nombres _decr/_incr» fallarían con
  `cuenca_plana*…`; habría que tratarlas como categoría propia (como `alisado*`), comprobando sus partes.
- `pruebas/godot/probar_formas.gd`: `CORRECTIONS := 196` pasaría a 205; y regenerar `referencia_reajuste.json`.

## 6. Prueba

- `probar_mandibula.py`: «ojo: cruces en reposo» con la cara anime en los 5 cuerpos, con la corrección: como mucho
  `EYE_REST_MAX` = 6 triángulos (PROVISIONAL; medido 0, salvo baja 6 = 4 pares).
- `probar_ojos_extremos.py`: «cuerpos del editor + anime: 0 cruces en reposo»; su MEDIDA de cuerpos, con corrección.
- Control negativo (hecho): `socket_fixes` vacío → fallan baja (38), alto (24) y los 3 de Complexión 1 (30).
- Además: `probar_forma_ojo.py`, `probar_expresiones_m5.py`, autoprueba.

## 7. Juicio visual

Complexión al máximo y Cabeza › Ancho al mínimo, con la cara anime: el ojo sin piel que asome ni pliegues.
