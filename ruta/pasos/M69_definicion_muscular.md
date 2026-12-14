# M69 — Definición muscular y surcos en la piel

> Ficha del 2026-12-14 (nivel: fuerte; mapa nuevo, shader del núcleo y `.glb`). Partida en M69a–M69d.
> Pedido del usuario (2026-12-08 y 2026-12-14): que la piel no se vea plana; músculos y **surcos** (bajo el pecho,
> nalgas, axilas…) con sombras naturales, no músculos rojos; un deslizador de cuánto se ven y **por zonas**.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** sombras de relieve (músculos y surcos naturales) sobre la piel, que reaccionan a la luz, con un
deslizador general y uno por zona, guardadas en el preset y pintadas en el `.glb`.
**Hecho cuando:**
- Con todo a 0 (el defecto) el personaje se ve **igual que hoy** (diferencia de píxeles 0 en las capturas de prueba).
- Con «Definición» a 1, el abdomen, el pecho, los brazos y las piernas muestran sus surcos y la zona puesta a 0 no.
- Con «Surcos» a 1 se ven el pliegue bajo el pecho, el de las nalgas, las axilas, las ingles, el ombligo y las clavículas.
- Guardar y abrir un preset conserva los valores; un preset viejo (sin las claves) se abre sin relieve.
- El `.glb` lleva el relieve pintado en el color de la piel (fijo, sin luz: D66).

## 2. Qué pasa hoy (leído el 2026-12-14)

- **Volumen sí, relieve no.** Los deslizadores de forma (`muscle`, `arm_muscle_l/r`, `shoulder_muscle_l/r`,
  `torso_vshape`, `thigh`, `calf`) cambian el volumen; la piel sigue lisa.
- **Sin mapa de normales ni tangentes:** `mesh_baker.gd:13` no las calcula y `glb_exporter.gd:277,370,389` las borra
  («sin mapas de normales no hacen falta»). SH.4c (oclusión fija) se descartó el 2026-11-28 (PLAN.md:283).
- **Ya hay mapas de piel generados desde la geometría** con `blender/generar_zonas_piel.py` (numpy, CC0, sin pintar a
  mano): `piel.png`, `regiones.png` (R = región; **G y B libres**), `maquillaje.png`, `grosor.png`. Se cargan en
  `species_data.gd:17–65` y van al shader con `BodyMaterial.set_skin_maps`.
- **El patrón «por zona» ya existe:** las pecas (`freckle_face`… 0–2, `BodyMaterial.FRECKLE_REGIONS`,
  `finish_panel.gd:73,122`) y su horneado al `.glb` (`skin_paint.gd`, `_region`).
- `cuerpo.glb` lleva la forma `muscle` (y `weight`, `breast_volume`, `buttocks_volume`…) como blend shapes: el generador
  puede leerlas.

## 3. Contexto mínimo

`blender/generar_zonas_piel.py` (cabecera 1–30, `landmarks`, `gauss`, `polyline_distance`, `regions` 173,
`write_regions` 366, `rasterize`, `pad`); `godot/datos/humana/FORMATO.md` (si existe; si no, la cabecera del generador);
`toon_soft.gdshader` 37–63 (mapas y pecas) y donde calcula el umbral de la sombra; `toon.gdshader` (clásico, 51 líneas);
`body_material.gd` 52, 88, 106–159 (`SKIN`, defectos, `FRECKLE_REGIONS`, `set_skin_maps`); `species_data.gd` 17–65;
`finish_panel.gd` 11, 45, 73, 109, 122; `skin_paint.gd` 1–40, 132–145, 175; `preset.gd` 26–50.

## 4. Decisiones del usuario (tomadas el 2026-12-14: A, b y las 14 zonas)

| # | Pregunta | Opciones | Recomendación |
| --- | --- | --- | --- |
| 1 | **Método** | A) Mapa de relieve + **mover el borde de la sombra** en el shader · B) Mapa de normales · C) Oscurecer fijo (pintado) | **A**: reacciona a la luz como un dibujo anime, sin tangentes y barato; el `.glb` lleva la versión C pintada |
| 2 | ¿El cuerpo influye solo? | a) Solo los deslizadores · b) Deslizadores × cuerpo (más Músculo, más se ve; más Grasa, menos) | **b**: un cuerpo delgado y musculado se marca solo; con la general a 0 no hay nada igual |
| 3 | Zonas | Las de §5.1 | Las de §5.1 (14 deslizadores, como las 9 de pecas) |

Por qué no las otras (una frase cada una):
- **B (normales):** el aspecto más realista, pero hay que calcular tangentes en la malla viva (más lento al arrastrar),
  y con 2 tonos sale una sombra con dientes; se puede añadir después para el estilo semirrealista (idea aparte).
- **C solo:** la piel parece sucia porque la sombra no se mueve con la luz.
- **Geometría (más vértices o formas):** la malla de MakeHuman no tiene vértices para unos abdominales; no.

## 5. Diseño (con A y b)

### 5.1 Zonas

- **Músculos (8):** `def_chest` pecho (pectorales), `def_abs` abdomen (recto y oblicuos, la «V»), `def_back` espalda
  (trapecio, dorsales, omóplatos), `def_shoulders` hombros (deltoides), `def_arms` brazos y antebrazos,
  `def_glutes` glúteos, `def_thighs` muslos, `def_calves` gemelos.
- **Surcos (6):** `fold_breast` bajo el pecho y entre los pechos, `fold_buttocks` pliegue de las nalgas y su hendidura,
  `fold_armpit` axilas, `fold_groin` ingles, `fold_navel` ombligo y línea del vientre, `fold_collar` clavículas,
  hueco del cuello y columna.
- **Generales (2):** `muscle_definition` (0–1, defecto 0) y `fold_amount` (0–1, defecto 0). Por zona, 0–2 con defecto 1
  (como las pecas: 1 = lo de la general, 0 = nada, 2 = el doble).

### 5.2 M69a — Mapa `relieve.png` (★ rebanada: primero abdomen y nalgas, medir, luego el resto)

Archivos: `blender/generar_relieve.py` (nuevo: el relieve no cabía en `generar_zonas_piel.py`, que solo gana
`face_marks` y G/B en `write_regions`), `godot/datos/humana/relieve.png` (+ `.import` `keep`) y `regiones.png`
(+ `manifiesto.json`, sha), prueba `pruebas/fase_3/probar_relieve.py`; `FORMATO.md` y `CREDITOS.md` (+ su copia
`godot/CREDITOS.txt`).

1. `relieve.png` 1024², RGBA8 lineal: **R = surco muscular** (0 liso … 1 hondo), **G = surco natural**, B = 0, A = 255.
   Filtro lineal; islas de UV extendidas con `pad` como los otros mapas.
2. `regiones.png` gana **G = zona de músculo** (id × `REGION_STEP`, 0 = ninguna) y **B = tipo de surco** (igual). Lectura
   sin filtro, como R. Lo que ya lee R no cambia.
3. **Fuente de los músculos, a medir primero (★, en abdomen y nalgas) y elegir la mejor o sumarlas:**
   - **a) MakeHuman:** concavidad de la forma `muscle` al máximo menos la neutra (curvatura media del desplazamiento,
     por vértice, suavizada). Mismas UV: sin transferencia. Targets CC0.
   - **b) Quaternius Superhero (CC0, ya bajado en `recursos_externos/QU01_quaternius_ubc/`, ver su `LICENCIA.txt`):**
     `T_Superhero_Male_Normal.png` y `…_Female_…` (2048², carpeta `Normals Unity - Godot`), horneados de una
     escultura sobre una malla de 7281 vértices. Medido el 2026-12-14: hombre, inclinación p50 7,2°, p90 17,6°,
     p99 34,2° (hay relieve de verdad); mujer, p50 0°, p90 12,5° (18 % plano: menos). Cómo: concavidad = −divergencia
     de la normal (x, y) en sus UV, sin integrar (evita las costuras); luego, para cada texel de nuestro cuerpo, el
     punto de Superhero que le corresponde, alineando por huesos (coordenadas relativas al hueso dominante, los dos
     esqueletos son humanoides) y el punto más cercano. Riesgo: proporciones de superhéroe ≠ cuerpo neutro; si la
     alineación por huesos no basta, se descarta. El `.glb` de Quaternius no viaja en el programa: solo nuestro mapa.
     Crédito en `CREDITOS.md` (no lo exige CC0, pero se apunta como los demás).
   - **c) Plan B** si a y b salen ruidosos o pobres: líneas anatómicas entre puntos de referencia
     (`polyline_distance` + `gauss`, como el rubor): línea alba y 3 cortes del abdomen, borde bajo del pectoral,
     bordes del deltoides, bíceps y tríceps, cuádriceps y lágrima, gemelos.
   - **Descartadas (2026-12-14):** «Skins Vol.0» de SMOKEWORKS (para MakeHuman, con normales, pero CC BY 4.0 y «no
     revender»: no entra en la regla 5); «Human Materials 1» de Sketchfab (CC0, pero son poros, no músculos);
     pieles de OpenGameArt y de la comunidad de MakeHuman (páginas no accesibles: 403 y 404, licencia sin comprobar).
4. **Surcos:** líneas desde puntos de referencia (`landmarks`, `articulaciones.json`), con banda gaussiana de ancho
   propio por surco; el pliegue bajo el pecho se mide en la forma `breast_volume` al máximo (dónde se dobla).
5. Zona de cada triángulo: hueso dominante (como `regions`) y cortes por altura (abdomen/pecho, glúteos/muslos).

### 5.3 M69b — Shader y material

Archivos: `toon_soft.gdshader`, `toon.gdshader`, `body_material.gd`, `species_data.gd` (4: previsto, refactor pequeño
en cada uno; GUIA §3.1).

```glsl
uniform sampler2D skin_relief : hint_default_black, filter_linear_mipmap, repeat_disable;  // relieve.png
uniform float muscle_definition : hint_range(0.0, 1.0) = 0.0;
uniform float fold_amount : hint_range(0.0, 1.0) = 0.0;
uniform float def_chest : hint_range(0.0, 2.0) = 1.0;  // … y las otras 13 zonas
uniform float body_muscle = 0.5;  // los pone la vista desde «muscle» y «weight» (decisión 2b)
uniform float body_weight = 0.5;
uniform float relief_shift : hint_range(0.0, 1.0) = 0.35;  // cuánto mueve el borde de la sombra un surco hondo
uniform float relief_tint : hint_range(0.0, 1.0) = 0.15;   // oscurecido fijo mínimo (que se note también a plena luz)
```

1. `depth = R × muscle_definition × zona_músculo(G de regiones) × cuerpo + G × fold_amount × zona_surco(B)`, con
   `cuerpo = clamp(0.5 + (body_muscle − 0.5) − 0.8 × (body_weight − 0.5), 0, 1.5)` (decisión 2b; constante a medir).
2. **Mover el borde:** el umbral de la sombra (`threshold`) sube `depth × relief_shift`: el surco entra en sombra antes
   que la piel de al lado y la sombra se mueve con la luz. Además, `relief_tint × depth` hacia `shade_color`.
3. Sin `relieve.png` (otra especie) o con las generales a 0: `depth = 0` y el shader da lo mismo que hoy.
4. `BodyMaterial`: claves en `SKIN` (rangos), defectos, `RELIEF_ZONES` (las 14) y `set_skin_maps(…, relief)`;
   `SpeciesData`: `RELIEF_FILE := "relieve.png"`, opcional.
5. Clásico (`toon.gdshader`): solo el paso 2 (mueve su borde de 3 tonos); sin tinte.

### 5.4 M69c — Deslizadores y preset

Archivos: `finish_panel.gd`, `godot/app/body_view.gd` (pasa `body_muscle`/`body_weight` al soltar un deslizador de forma).
- Sección **«Relieve»** en Acabado > Piel: «Definición muscular», «Surcos» y dos plegables «Músculos por zona» y «Surcos
  por zona» (como «Pecas por zona»). Mínima: la interfaz grande la hará el usuario.
- Preset: las claves van en `"piel"` y faltan en los viejos → defecto: **sin subir VERSION** (como PO.2 y D78).

### 5.5 M69d — `.glb`

Archivo: `skin_paint.gd` (+ `probar_pintar_piel.gd`).
- `_paint_relief`: misma fórmula que el shader con la luz de frente (solo `relief_tint` + la mitad de `relief_shift`
  como oscurecido), antes del rubor. Constantes iguales al shader (la prueba lo vigila, como hoy).

### 5.6 M69e — Oscuridad natural en la raja de las nalgas (pedido del usuario, 2026-12-14)

Revisión visual de M69a–d: **aprobada**. Pide que la raja (hendidura entre las nalgas) se marque más, como en el cuerpo
real, donde hay zonas siempre más oscuras. Hoy la raja ya está a 1 en G (banda de 6 mm): subirla ahí no oscurece más.
Diseño: **B de `relieve.png` = oscuridad natural** (0–1), oscurecido **fijo**, que no depende de la luz (como la
oclusión), solo con «Surcos» y su zona (`fold_buttocks`).
1. `generar_relieve.py`: B = 1 en el centro de la raja, banda más ancha que la de G (≈ 12 mm, gaussiana) y que se
   desvanece hacia arriba (cóccix) y hacia el pliegue de abajo. Las demás zonas, B = 0 (axilas e ingles, solo si el
   usuario lo pide luego).
2. Shader (`toon_soft` y `toon`): `dark = relief.b × fold_amount × fold_zone × skin`; el color va hacia la misma sombra
   que el relieve con `relief_dark × dark` (constante nueva en el estilo, `relief_dark` 0,6 `# a ajustar con el
   usuario`). Clásico: el mismo oscurecido.
3. `body_material.gd`: `relief_dark` en las claves del estilo y el `.tres` lleva el relieve en RGB8 (hoy RG8).
4. `skin_paint.gd`: el mismo oscurecido (fijo: es color, D66); con «Surcos» a 0, imagen idéntica.
5. Pruebas: `probar_relieve.py` (B > 0,8 en el centro de la raja, 0 fuera de las nalgas), `probar_relieve_shader`
   (con `fold_buttocks` 0 la raja no se oscurece; con Surcos 1 sí, y más que solo con G), `probar_pintar_piel`
   (horneada más oscura en la raja; a 0 idéntica). Control negativo: quitar `× fold_zone` del oscurecido.

## 6. Prueba

- **M69a** `probar_relieve.py`: el mapa existe, 1024², y cada zona tiene píxeles (> 0); en el abdomen hay al menos 3
  bandas horizontales (cortes), medidas en una línea vertical de UV; fuera de la piel R = G = 0.
  Límites `# PROVISIONAL` hasta medirlos.
- **M69b** `probar_relieve_shader.gd`: captura sin ventana con todo a 0 = captura de hoy (diferencia 0); con
  `muscle_definition` 1 el abdomen es más oscuro que con 0 y con `def_abs` 0 no; con la luz del otro lado el surco
  cambia (no es fijo). Control negativo: quitar el `× zona` → falla «zona a 0 sin relieve».
- **M69c**: guardar y abrir el preset con valores ≠ defecto; preset viejo → 0. Relanzar `probar_presets`.
- **M69d** `probar_pintar_piel.gd` ampliada: la piel horneada con relieve es más oscura en el abdomen y no cambia
  con las generales a 0. Autoprueba (`relieve.png` en el `.pck`).

## 7. Trampas

- **Costuras de UV:** un surco que cruza una costura (la línea alba, la columna) se corta; `pad` lo tapa en parte.
  Medirlo en las capturas antes de dar M69a por buena.
- **El mapa es del cuerpo neutro:** al estirar con las formas el surco se estira con la piel (bien), pero el pliegue
  bajo el pecho con pecho pequeño puede quedar donde no hay pliegue: por eso `fold_breast` va por zona.
- **Prenda base:** el relieve no se aplica donde `garment` = 1 (la prenda no lleva abdominales).
- **Piel tapada borrada (D74)** y tatuajes: el relieve va antes del tatuaje (el tatuaje no se hunde).
- **Contorno:** `outline.gdshader` no lo lee: no se toca.
- **Peso del `.pck`:** `relieve.png` ~ 1–2 MB; al `.tres` va reducido a 256², como el mapa de zonas (D53).

## 8. Juicio visual (lo juzga el usuario abriendo el editor)

Por subpaso: cuerpo musculado y neutro, hombre y mujer, de frente y de espaldas, luz de lado. Preguntas: ¿se ven
naturales o pintados?, ¿el ancho de los surcos?, ¿`relief_shift`/`relief_tint` por defecto?, ¿la decisión 2b sobra?

## 9. Si te atascas

- La curvatura sale ruidosa → plan B de §5.2.3 (líneas).
- Mover el borde no se nota en el estilo con 3 tonos → subir solo `relief_tint` y avisar.
- Los 14 deslizadores no caben en Acabado → solo las 2 generales y apuntar «por zona» para la interfaz grande.

## Estado

Ficha escrita y aprobada el 2026-12-14 en la rama `trabajo-b` (decisiones §4: A, b, 14 zonas). El usuario pidió
apoyarse también en material libre de la red: fuente b de §5.2.3.

**M69a hecho el 2026-12-14** (falta revisión visual). Rebanada medida en abdomen y nalgas:
- **a) MakeHuman (`muscle_incr` − neutra):** la malla tiene una fila de vértices cada ~2 cm (arista media 10,8 mm); en
  el perfil vertical del abdomen no salen los 3 cortes; línea alba 2,4 vs lado −0,8 1/m; ruido (cambio de signo entre
  vecinos) 0,33–0,55 (la neutra sola, 0,24); contraste p90−p10 3–7 1/m. Nalgas: contraste 2–6, sin pliegue claro.
- **b) Superhero (hombre, en sus UV, σ 3 px):** 3 cortes a 7 cm (y 1,15 / 1,22 / 1,29) y línea alba 30 vs −3 1/m;
  ruido 0,03; contraste 68. Mujer: más débil (alba 12 vs 0,4; contraste 33). **Llevada a nuestro cuerpo**
  (mapa por huesos con el ombligo alineado, punto más cercano a p50 9 mm, p90 26 mm): cortes en y 1,02 / 1,10 / 1,175,
  línea alba 44 vs −2 1/m, ruido 0,044, contraste 71; nalgas: pliegue en y ≈ 0,80, ruido 0,07, contraste 29.
- **Elegida: b (solo el hombre).** a no suma (contraste ~20 veces menor y ruido de malla); c no hace falta.
  `GROOVE_FULL` 90 1/m (p99 del abdomen). Costuras de Superhero: 4116 de 26 756 triángulos (sobre todo cabeza y manos,
  que van a 0), con valor por vértice. Nuestras UV no tienen costura delante (línea alba entera); la espalda sí (columna
  y hendidura de las nalgas: lo tapa `pad`).
- Surcos: bajo el pecho medido en `breast_volume` (y 1,095–1,204), nalgas en `buttocks_volume` (y 0,706–0,775),
  ombligo en y 1,016. Corte pecho/abdomen en `UpperChest` + 0,10 (punta del esternón): con `Chest` + 0,10 el corte de
  arriba caía en el pecho (es el control negativo de la prueba).
- Medidas de la prueba: zonas de músculo 30 371–72 982 px con R > 0,1 en 14–37 %; surcos 216–6063 px con G > 0,5;
  abdomen, mediana de 3 bandas por línea vertical a cada lado.
- Dudas para la revisión: el pliegue de las nalgas de R (Superhero, y ≈ 0,80) y el de G (forma, ≈ 0,71–0,78) no
  coinciden; el relieve es de hombre musculado también en el pecho de la mujer (se baja con `def_chest`).

**M69b hecho el 2026-12-14** (falta revisión visual; el usuario pidió la prueba sin ventana ni capturas):
- `toon_soft`: `relief_depth` según §5.3 (zona por id de G/B de `regiones.png`, sin filtro; fuera de toda zona, 1, como las
  pecas; × piel, así que 0 en la prenda), antes del maquillaje y del tatuaje. Sube `edge_from` (el varying del umbral: el
  bloque común no cambia) y tiñe hacia la **sombra de esta piel** (`shade_of`; con `shade_pick`, la elegida), no hacia
  `shade_color` a secas: el color de serie de `shade_color` aclararía la piel oscura. Clásico: baja `ndl` (los dos bordes).
- `BodyMaterial`: claves en `SKIN`/`SKIN_START`, `SOFT_DEFAULTS` y `DEFAULTS` (el clásico tiene los uniform), `RELIEF_ZONES`,
  `set_skin_maps(…, relief)`, `set_build(mesh, músculo, grasa)` (para M69c), `skin_relief`, `body_muscle` y `body_weight`
  en `KEEP_ON_SWITCH`. `.tres`: relieve a 256² RG8 y regiones en RGB8 solo si Definición o Surcos > 0 (si no, como antes);
  el clásico no exporta mapas (como hoy). `relief_shift`/`relief_tint` van en `estilos/anime.json` y `clasico.json`
  (los pide `probar_estilos`). `body_view.gd` aún no pasa el relieve ni el cuerpo: hasta M69c no se ve en el editor.
- `probar_relieve_shader.gd` (sin ventana): claves, uniform y rangos (los dos shaders compilan), carga con y sin
  `relieve.png`, material y `.tres`; las expresiones de `relief_depth` de cada shader, evaluadas con `Expression` en 1 de
  cada 4² píxeles: abdomen (772 px con R > 0,1) 0,179 con el cuerpo neutro, 0,358 con Músculo 1, 0,036 con Grasa 1, 0 con
  `def_abs` 0 o sin músculo; ombligo 0,278 y 0 con `fold_navel` 0; generales a 0 y prenda, 0. Control negativo: sin
  `× muscle_zone` → «def_abs 0, el abdomen a 0» falla (media 0,179).
- Una medida con ventana hecha antes de la orden de no renderizar (borrada): con todo a 0 la imagen era idéntica a la de
  sin mapa (0 px), la prenda no cambiaba (0 de 60 131 px) y el clásico movía su borde (5 927 px); con Definición 1 y el
  cuerpo neutro el abdomen bajaba solo 0,0024 de brillo medio con luz de lado (sutil: ¿`relief_shift`/`relief_tint` más
  altos?) y con `def_abs` 0 aún cambiaban 1 655 de 63 292 px del abdomen, sin explicar (la fórmula en CPU da 0): mirarlo
  en la revisión visual.
- `probar_acabado`: 3 FALLOS hasta M69c (pide una barra por cada clave de `SKIN`). Sin relanzar las pruebas con ventana.

**M69c (2026-12-14, hecho por el coordinador):** sección «Relieve» en Acabado (16 barras, `finish_panel.gd`) y en la
interfaz B tres secciones de Piel: `relieve`, `relieve_musculos`, `relieve_surcos` (`herramientas.gd`: tercer archivo,
no previsto en §5.4; solo la lista y sus títulos). `body_view.gd`: pasa `relieve.png` en `set_skin_maps` y
`set_build(muscle, weight)` en cada `set_values`. Preset sin cambios (el relieve ya viaja en `"piel"`; uno viejo parte
de `SKIN_START`). Prueba `probar_relieve_panel.gd`: TODO BIEN; control negativo (sin `set_build`) → 1 FALLO.
`probar_acabado` vuelve a TODO BIEN; también `probar_relieve_shader`, `probar_presets`, `probar_panel`,
`probar_panel_herramienta` y `probar_barra_herramientas`.

**M69d hecho el 2026-12-14** (falta revisión visual; sin ventana ni capturas):
- `skin_paint.gd`: `_paint_relief` (por texel de `relieve.png`, como el rubor), `shade_of`, `floor_dark` y las constantes
  de `toon_soft` (`RELIEF_FAT`, `SHADE_*`, `DARK_FLOOR`, `RELIEF_ZONES`); oscurece `relief_tint` + ½ `relief_shift` hacia la
  sombra de esta piel (con `shade_pick`, la elegida). Antes del rubor: `_paint_blush` parte ahora del píxel ya pintado
  (si no hay relieve, del color de siempre). La prenda la tapa `GarmentTexture` (como hoy las pecas).
- `glb_exporter.gd` (archivo extra, cambio mínimo): pasa `skin_relief`, `shade_color`, `shade_strength`, `relief_shift`,
  `relief_tint`, `body_muscle` y `body_weight`.
- Medido: con las generales a 0 (o sin mapa) la imagen a 2048 tiene la misma huella md5 que antes del cambio; con
  relieve, +0,2 s a 2048 (0,7 s a 1024). Definición 1, cuerpo neutro: abdomen (56 509 px) 0,9608 → 0,9580 de brillo medio
  (V), igual en el `.glb`; el surco más hondo baja de (245,204,179) a (237,196,171), = la fórmula; `def_abs` 0: 0 px
  cambian; bajo la prenda hay 74 438 px con relieve y ninguno de prenda cambia. Límite `ABS_DARKER` 0,0015 PROVISIONAL.
- Control negativo: `muscle[0]` en vez de la zona → «def_abs 0: el abdomen igual» falla (20 772 px).
- Para la revisión: el oscurecido pintado es sutil (como en el shader, §M69b): ¿subir `relief_tint`?

**M69e hecho el 2026-12-14** (falta revisión visual; sin ventana ni capturas):
- `generar_relieve.py`: `cleft_dark` (banda gaussiana `DARK_SIGMA` 12 mm sobre la línea de la raja, × sin(π t) a lo largo:
  1 a media raja, 0 en el cóccix y en el pliegue de abajo; solo de espaldas) → B de `relieve.png` (6600 px > 0, 522 > 0,8).
  R y G idénticos byte a byte. **Cambio no previsto:** con 12 mm la banda salía de la zona de surco de las nalgas
  (1956 px en zona 0, B hasta 0,55: con `fold_buttocks` 0 seguían oscuros); `fold_zones` cuenta ahora B como ese surco
  y la zona crece 1052 px en B de `regiones.png` (fuera queda B ≤ 0,086). Todo B cae en la zona de músculo glúteos.
- Shaders: `relief_darkness` (B × Surcos × zona × piel) × `relief_dark` hacia la misma sombra del relieve (`toon_soft`;
  se suma al tinte); clásico, hacia `shadow_shade`. `relief_dark` 0,6 en `SOFT_DEFAULTS`, `DEFAULTS` y los dos estilos;
  `.tres` con el relieve en RGB8. `SkinPaint`: `+ relief_dark × B × fold[zona]` (constante `RELIEF_DARK` 0,6).
- Medido (horneado a 1024, Surcos 1, cuerpo neutro): raja (1642 px, B > 0,5 en su zona) brillo medio 0,9608 sin relieve,
  0,9252 antes de M69e (solo G), **0,8362** ahora; el centro (230,187,163) → (197,149,128), = la fórmula. Shader (1 de
  16 px): oscuridad media 0,719 (× 0,6 = 0,431) frente al tinte de G 0,070. Surcos 0: horneado idéntico byte a byte.
  Límites PROVISIONAL: `MIN_DARK` 200 px (522), `DARK_OUT` 0,1 (0,086), `CLEFT_DARKER` 0,03 (0,089).
- Control negativo: sin `× fold_zone` en `relief_darkness` (shader) o `fold[0]` en `_paint_relief` → «fold_buttocks 0,
  la raja sin oscurecer / igual» falla.
- Pendiente: `glb_exporter.gd` no pasa `relief_dark` (el horneado usa 0,6, el de los estilos); si se cambia en un estilo,
  añadirlo a su lista (línea 149).

**Coordinador, tras M69e:** `glb_exporter.gd` pasa también `relief_dark` al horneado (si un estilo lo cambia, el `.glb` lo sigue). `probar_exportar` TODO BIEN (en este worktree necesitó copiar `pruebas/fase_2/salida/referencia_reajuste.json`, ignorado por git, desde `main`).
