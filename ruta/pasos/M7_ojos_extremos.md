# M7 — Ojos más extremos

> Ficha del 2026-12-07 (nivel: fuerte). Fila M7 del listado. Pedido del usuario: ojo e iris más grandes; ojos más
> separados y más inclinados; más cerrados (efecto achinado); de lo normal a lo extremo (anime, como VRoid). Las
> expresiones (M5) se rehacen después y deben funcionar con todo este recorrido. Escrita tras leer `cara_anime.py`
> (EyeFit, OWN_EYE, EYE_CLIP, blink_delta), `exportar_datos.py` (alcance `@`), `probar_forma_ojo.py`, `eye_style.gd`,
> `eye_layers.gdshader`, `eye_texture.gd`, `eye_mesh.gd` y `probar_cejas.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** más recorrido en los deslizadores de Ojos que ya existen (sin deslizadores nuevos: presets y formato no
cambian) y en el tamaño del iris.
**Hecho cuando:**
1. Ojos › Tamaño al máximo: el ojo ×1,35 (antes ×1,16). Ojos › Alto al mínimo: la abertura ×0,50 (antes ×0,80), con
   los párpados **tapando** el ojo (el centro del iris no se aplasta). Ojos › Inclinación: ±22° (antes ±15°).
   Ojos › Separación al máximo: el 100 % del target de MakeHuman (antes el 70 %). Cara y ojos › Iris › Tamaño hasta
   ×1,6 (antes ×1,3).
2. En cada extremo, con la cara anime (y con `nariz_anime`): 0 cruces y 0 invertidos nuevos en la cabeza; la bolsa
   del ojo dentro de los párpados. En parejas de extremos: 0 cruces (los invertidos, MEDIDA, como en `probar_forma_ojo`). Con 5 cuerpos del editor: MEDIDA, no peor que antes de M7.
3. El parpadeo propio (`blink_delta`, el que usará M5) cierra en cada extremo (MEDIDA del hueco).
4. `cuerpo.glb` regenerado lo lleva (y por tanto el `.glb` exportado, que hornea las formas y el iris).

## 2. Medido antes de diseñar (neutro anime, Blender, escalando las formas del `.glb` de hoy)

- Tamaño: 0 cruces hasta ×1,48 (ojo de 38,6 mm). Alto bajado: 0 cruces hasta ×0,40 (6,4 mm).
- Inclinación: 0 cruces hasta ±25°; a +30°, 4 invertidos.
- Separación: 0 cruces hasta el 105 % del target; al 112 %, 4 invertidos (esquina de fuera). `EYE_CLIP` = 0,70 hacía
  que la piel se moviera menos que el hueso `LeftEye` (que va al 100 %); al 100 %, piel y hueso van juntos.
- Cuerpos del editor (Complexión, Músculo, Grasa) + cara anime: con las formas de ojo de antes ya salen cruces nuevos
  (las formas se miden sobre el neutro): en esos cuerpos, solo MEDIDA, comparando antes y después.
- Alto bajado «aplastando» (como hoy): el iris pintado se achata a la mitad. «Tapando» (diseño 4.2): 0 cruces, 0 mm
  de bolsa fuera del lazo nuevo.
- Parejas (con los extremos solos limpios): con ×1,40, ±25° y `LID_CORE` 0,7, 10 de 40 parejas con defectos (Tamaño
  bajado + Alto bajado: 176 cruces en la bolsa; Tamaño + Inclinación: 8 cruces en los anillos 5–6). Con ×1,35, ±22° y
  `LID_CORE` 0,4: 4 de 40, solo 1 triángulo invertido por ojo junto a la esquina de fuera y 0 cruces.

## 3. Archivos

- Tocados: `blender/cara_anime.py` (OWN_EYE, EYE_CLIP, `_lid_cover`, `blink_delta`), `godot/addons/creador/eye_style.gd` (rango
  de `iris_size`).
- Regenerados: `godot/datos/humana/` con `exportar_datos.py` (`cuerpo.glb` y manifiesto; `ojos.json` y
  `articulaciones.json` deben salir idénticos).
- Prueba nueva: `pruebas/fase_3/probar_ojos_extremos.py`.
- Documentos: listado, `PLAN.md`, `revision-visual.md`, `ruta/DECISIONES.md`, `godot/datos/FORMATO.md` (una línea).
- No se tocan: `deslizadores.csv`, presets, huesos, formato del proyecto, otros deslizadores, límites de pruebas.

## 4. Diseño

1. `OWN_EYE`: `eye_size_incr` 0,16 → 0,35; `eye_tall_decr` −0,20 → −0,50; `eye_corner_*` ±15° → ±22°.
   `EYE_CLIP` sin `eye_spacing_incr` (al 100 %). Motivo: los mayores valores sin cruces, solos y de dos en dos (§2).
2. `_lid_cover` (solo `eye_tall_decr`): la bolsa no se encoge entera; en cada columna x del ojo, la franja central
   (`LID_CORE` = 40 % de la abertura nueva) se queda quieta y lo que queda entre ella y el párpado viejo se aprieta
   contra el párpado nuevo (lineal, monótono). Motivo: así los párpados tapan el iris como en un ojo achinado, en vez
   de achatarlo. Con el deslizador a medias, la mezcla sigue siendo monótona y dentro de los párpados.
3. Iris: su UV va pegada a la bolsa, así que crece con Tamaño sin tocar nada; `iris_size` de `eye_style.gd` sube a
   1,6. El horneado (`eye_texture.gd`) pinta toda la caja de la bolsa: no cambia.
4. Para M5: `blink_delta` trabaja sobre cualquier estado y las correcciones del parpadeo (regla del producto) se
   miden en los extremos de Alto y Tamaño. Medido: con Inclinación el arco de arriba no llegaba al de abajo (1,9 mm de
   hueco a 15°), porque bajaba en horizontal. Arreglo: baja por el eje de esquina a esquina, y el punto que cae más
   allá del arco de abajo va a su extremo. Hoy no cambia ningún dato (`expresiones.json` está vacío).

## 5. Prueba (`probar_ojos_extremos.py`, Blender)

- Medidas de los extremos leídas del `.glb` (MEDIDA y mínimos `# PROVISIONAL`): ancho del ojo con Tamaño, alto con
  Alto bajado, ángulo entre esquinas con Inclinación, cuánto sale la esquina interior con Separación.
- Alto bajado: el centro de la bolsa no se mueve en vertical; ningún vértice de la bolsa queda fuera de los párpados.
- 0 cruces/invertidos nuevos en cada extremo y en cada pareja, con la cara anime (también con `nariz_anime`); con
  5 cuerpos del editor + cara anime, MEDIDA (la edad y la altura son la escala de `Root`: no cambian la cara).
- Parpadeo en cada extremo: hueco máximo (MEDIDA y límite `# PROVISIONAL`).
- `eye_style.gd`: el iris llega a ×1,6.
- Control negativo: los datos de antes de M7 (fallan los recorridos y «el centro no se aplasta»), `blink_delta` en
  horizontal (falla el parpadeo), `iris_size` hasta 1,3 (falla el iris).
- Además: `probar_forma_ojo.py`, `probar_cejas.gd` (ceja–lazo ≥ 2 mm con los extremos), `probar_ojo_exportado.gd`,
  `probar_glb.gd --ojos`, `probar_formas_rasgos`.

## 6. Trampas

- `probar_forma_ojo.py` y `probar_boca.py` comparan con datos de referencia: separar lo de M6 de lo de M7 midiendo
  antes del cambio.
- `exportar_datos.py` tarda unos 13 min: `timeout 1800`.
- El ojo derecho es el reflejo del izquierdo: `_lid_cover` escribe los dos con `mirror`.

## 7. Juicio visual

En el editor: zona Ojos, cada deslizador a sus extremos (con la cara anime); Cara y ojos › Iris › Tamaño al
máximo. Exportar el `.glb` y abrirlo. Lo juzga el responsable.

## 8. Si te atascas

Si un extremo cruza con algún cuerpo, bajar ese extremo al mayor valor sin cruces (se mide), antes que inventar.
