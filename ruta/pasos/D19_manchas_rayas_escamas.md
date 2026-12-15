# D19 — Manchas, rayas y escamas en la piel

> Ficha del 2026-12-15 (nivel: fuerte, Opus 5.5 high). Fila D19 del listado. Se apoya en los tatuajes (PO.3, D1,
> `ruta/pasos/PO3_tatuajes.md`) y en las marcas (M23). Escrita tras leer `tattoo_paint.gd` (`layer`, `blend`,
> `footprint`), `tattoo_library.gd`, `body_material.gd` (`set_tattoos`, `FRECKLE_REGIONS`), `skin_paint.gd`,
> `glb_exporter.gd` y `preset.gd` (`tatuajes`, opcional). Rama `trabajo-b`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** cubrir la piel con un dibujo de animal (manchas de leopardo, jirafa o vaca; rayas de tigre o cebra;
escamas de serpiente o de dragón) que sigue al cuerpo al posar y al cambiar las formas.
**Hecho cuando:**
1. Se elige un dibujo de una lista y se ajusta: color (o tono desde la piel, como M23), tamaño, irregularidad,
   opacidad, semilla y en qué zonas sale.
2. Sigue a la piel y no se corta en las costuras de UV.
3. Se ve en el editor, sale pintado en el `.glb` y viaja en el `.tres`.
4. Se guarda y se abre con el preset y el `.gmolde`; sin dibujo, todo sale **idéntico** a antes.
5. Los tatuajes y las marcas van encima del dibujo.

## 2. Qué ya está y qué no entra

- **Ya está:** la capa de tatuajes (`tattoo_layer`): shader, `.glb` (`SkinPaint`), `.tres` (512²), Deshacer,
  regiones de la piel (`regiones.png`, 9 zonas: cara, mejillas, cuello, hombros, pecho, espalda, brazos, manos, piernas).
- **No entra:** pieles especiales (D20), dibujos en piezas o en ropa,
  pintar el dibujo a mano, varios dibujos a la vez (uno solo; se apunta si hace falta).

## 3. Pasos

| Subpaso | Qué deja hecho | Nivel |
| --- | --- | --- |
| **D19a** | Núcleo (`skin_pattern.gd`: los 7 dibujos y su capa), mezcla bajo los tatuajes, `.glb`, `.tres`, guardado | Fuerte |
| **D19b** | Relieve de escamas y rayas en el semirrealista (decisión 3b) | Fuerte |
| **D19c** | Interfaz (sección «Manchas y rayas» en Acabado, tras «Tatuajes») y Deshacer | Medio |

## 4. Decisiones del usuario

| # | Pregunta | Opciones | Recomendación |
| --- | --- | --- | --- |
| 1 | Cómo se dibuja | a) Por código, en 3D sobre la malla base en reposo y escrito en la UV (como los tatuajes) · b) Una imagen que se repite en la UV (rápido, pero se corta en las costuras y se estira) · c) Diseños grandes en la biblioteca de tatuajes (sin código nuevo, pero a parches y con el tope de 12) | **a**: es lo único que cubre todo el cuerpo sin cortes |
| 2 | Dónde sale | a) Casillas por zona (las 9 de `regiones.png`) y «Solo por encima» (se apaga en vientre, pecho y cara interna de brazos y piernas, como en los animales) · b) Todo el cuerpo, sin elegir | **a**: un tigre con la tripa clara se ve mejor y cuesta poco |
| 3 | Las escamas | a) Solo color (dibujo plano, como el resto de la piel decorada) · b) También relieve en el estilo semirrealista (D17) | **a**: b se apunta como idea en el listado |

**Elegido el 2026-12-15: 1a, 2a, 3b.** El usuario contó que «la sombra de color se coloca sobre el tatuaje y lo hace
desaparecer»; no se reproduce por números (anime, sin sombra elegida) y él lo corregirá en la revisión visual: fuera
de D19. En 3b: buscar recursos en internet solo si hace
falta; el relieve sale del propio dibujo (por código), así que no hace falta (ni licencias nuevas).

## 5. Diseño (con 1a, 2a, 3b)

Archivos: nuevo `godot/addons/creador/skin_pattern.gd`; tocados `toon_soft.gdshader` y `skin_paint.gd` (D19b), `body_material.gd` (`set_pattern`, `get_pattern`;
compone el dibujo en `tattoo_layer` debajo de los tatuajes), `preset.gd` (campo opcional), `godot/app/preset_file.gd`
(aplicar al abrir); D19c: nuevo `godot/app/pattern_panel.gd`, tocado `finish_panel.gd`. Prueba nueva
`pruebas/godot/probar_dibujo_piel.gd` (D19c: `probar_dibujo_piel_panel.gd`). Documentos: listado, `PLAN.md`,
`revision-visual.md`.

1. **Dibujos** (por código, sin PNG ni licencias nuevas): `leopardo` (rosetas: anillo de Worley con centro claro),
   `jirafa` (celdas de Worley con borde ancho de piel), `vaca` (manchas grandes de ruido suave con umbral), `tigre` y
   `cebra` (rayas: ruido 3D a lo largo del eje del hueso más cercano, con umbral; la cebra más regular), `serpiente` y
   `dragon` (escamas: celdas en rejilla hexagonal sobre la piel, borde oscuro y centro con tono; el dragón, más grandes).
   Todos con ruido 3D sembrado (`semilla`) en la posición de la malla base en pose T: la misma cuenta en el editor y
   en el `.glb`.
2. **Lo que se guarda:** campo opcional `"dibujo_piel"` en el preset, sin subir VERSION (como `"tatuajes"`, P1 de
   PO.3): `{"tipo": "tigre", "color": [r, g, b], "tono": -0.6, "usar_tono": true, "tamano": 1.0, "irregular": 0.5,
   "opacidad": 1.0, "semilla": 0, "zonas": [9 × 0/1], "solo_encima": true}`. Sin dibujo, el campo no se escribe.
   `SkinPattern.clean(value)` recorta rangos; un `tipo` desconocido se conserva, no se pinta y avisa.
3. **Capa:** `SkinPattern.layer(mesh, pattern, skin) -> Image` RGBA8 2048² (la de los tatuajes): rasteriza cada
   triángulo de la piel en UV (reusa `TattooPaint._raster` o lo que haga falta compartir), saca su punto 3D, evalúa el
   dibujo y lo multiplica por la máscara de zonas y por «Solo por encima» (normal de la malla base: se apaga de cara
   al vientre o hacia dentro, con borde suave). Repartido por triángulos en `WorkerThreadPool`. Cacheada: color,
   tono y opacidad solo recomponen; tipo, tamaño, irregularidad, semilla y zonas recalculan.
   Objetivo: recalcular ≤ 2 s (PROVISIONAL, se mide en D19a; si no llega, a 1024² y se dice).
4. **Mezcla:** `BodyMaterial` compone `dibujo` y después los tatuajes en la misma imagen de `tattoo_layer`; así el
   shader, `SkinPaint`, el `.glb` y el `.tres` no cambian. Sin dibujo, la capa es exactamente la de hoy.
5. **Relieve (D19b, solo semirrealista):** `SkinPattern` saca también una altura (R8, 1 = centro de la escama o de la
   mancha, 0 = surco) en `pattern_relief`; `toon_soft` la suma a `height` del bloque `relief_bump` (D17c), así que solo
   se ve donde el estilo tiene `relief_bump` > 0 y anime y clásico quedan igual. Barra «Relieve» (0–1). En el `.glb`,
   como el relieve de M69d: pintado como oscuro en los surcos con la luz de frente; en el `.tres`, la textura (512²,
   solo si hay relieve).
6. **Interfaz (D19c):** sección «Manchas y rayas» en Acabado, tras «Tatuajes»: Dibujo (desplegable con «Ninguno»),
   Color y casilla «Desde la piel» (con barra Tono), barras Tamaño, Irregularidad y Opacidad, Semilla (botón «Otro»),
   casillas de zonas y «Solo por encima». Recalcula al soltar la barra. Deshacer: `editor.watch("dibujo_piel", …)`.

## 6. Prueba (`probar_dibujo_piel.gd`, sin ventana)

- Cada tipo pinta píxeles en la piel y ninguno con todas las zonas apagadas; con solo «piernas», nada fuera de la
  región de piernas (`regiones.png`).
- Sin costuras: dos texels a ambos lados de una costura de UV que son el mismo punto 3D tienen el mismo color
  (tolerancia PROVISIONAL).
- Sigue a la piel: la capa es idéntica con formas cambiadas y con otra pose.
- La misma semilla da la misma capa; otra semilla, otra.
- Tatuaje encima: con dibujo y tatuaje, el texel del tatuaje lleva el color del tatuaje.
- Guardar y abrir (preset y `.gmolde`): vuelve igual; sin dibujo, el texto del preset es idéntico al de antes.
  Exportar: el `.glb` y el `.tres` lo llevan.
- Control negativo: quitar la máscara de zonas o usar la posición deformada en vez de la de reposo → FALLO.
- Se relanzan: `probar_tatuajes`, `probar_marcas`, `probar_tatuajes_panel` y la autoprueba.

## 7. Trampas

- GDScript es lento por texel: la piel ocupa millones de texels en 2048². Medir antes de seguir; hilos y caché.
- Las rayas dependen del hueso más cercano: en las articulaciones pueden girar de golpe; mezclar los dos huesos.
- En la cara, el dibujo puede tapar ojos y boca: la región «cara» viene apagada de serie.
- `probar_acabado` exige una barra por clave de `SKIN`: el dibujo **no** es clave de `SKIN`.
- GPU en float y CPU en double: comparar con tolerancia.

## 8. Juicio visual

En `revision-visual.md`: el usuario abre el editor, prueba los 7 dibujos en piel clara y oscura, mira las costuras
(hombros, ingles, cuello) y exporta uno.

## 9. Si te atascas

- Muy lento incluso con hilos → capa a 1024² y se dice.
- Las escamas hexagonales se deforman mucho en zonas curvas → celdas de Worley en 3D (sin rejilla) y se dice.

## Estado

Ficha escrita el 2026-12-15. Elegido 1a, 2a, 3b. El usuario pidió el 2026-12-15 hacer D19 entero (a, b y c).

D19a hecho el 2026-12-15. Medido a 2048² (12 hilos): recalcular leopardo 0,93 s, jirafa 0,80, vaca 0,36, tigre 0,45,
cebra 0,45, serpiente 1,61, dragón 1,03 (objetivo ≤ 2 s cumplido: sin bajar a 1024²); recomponer (color, tono,
opacidad) 11–57 ms; exportar el `.glb` 1,2 s sin dibujo y 1,8 s con. Escamas con celdas de Worley en 3D (sin rejilla
hexagonal, §9). Costuras: 1133 vértices partidos; tigre y serpiente 0 distintos, leopardo 3. `SkinPattern.relief`
ya da la altura (R8) de la misma cuenta para D19b.

D19b hecho el 2026-12-15. Clave nueva `"relieve"` en `"dibujo_piel"` (0–1, de serie 0,5: en el semirrealista se ve sin
tocar nada; en anime y clásico no cambia nada). `toon_soft`: `pattern_relief` + `pattern_bump`, `pattern_height` (1 mm
de escama con «Relieve» 1, `PATTERN_HEIGHT` 0,25 × `RELIEF_HEIGHT`) restada a la hondura dentro de `relief_bump`; el
clásico no la lee. La altura se multiplica por el desvanecido de zonas («Solo por encima») para no hacer escalón.
`.glb`: surcos (cobertura × (1 − altura)) oscurecidos al final, después de los tatuajes, × (relief_tint + ½ relief_shift)
× «Relieve»: medido 14/255 en un surco del dragón con «Relieve» 1; en anime, el `.glb` idéntico byte a byte. `.tres`:
altura a 512² solo con relieve en un estilo con `relief_bump`.

D19c hecho el 2026-12-15 (D19 completo). `pattern_panel.gd`: sección «Manchas y rayas» (Cuerpo › Piel, tras
«Tatuajes»; también en `herramientas.gd` y en `PARTS` de `finish_panel.gd`). Dibujo con «Ninguno», Color o «Desde la
piel» (se ve uno u otro), Tono, Tamaño, Irregularidad, Opacidad, Relieve (ayuda: solo en el semirrealista), Semilla
(«Otro»), 9 zonas y «Solo por encima». Todo pinta al soltar (también color, tono y opacidad: más simple, y recomponer
ya es rápido). Deshacer con `editor.watch("dibujo_piel", …)`. Medido: elegir leopardo 0,97 s; soltar Tamaño (tigre) 0,45 s.

2026-12-16: el usuario acepta los límites PROVISIONAL de D19a y D19b hasta la revisión visual (la marca se queda). Las demás decisiones (escamas en celdas irregulares, «Relieve» 0,5 de serie y 1 mm al máximo, surcos del `.glb` encima de los tatuajes, Color/Tono/Opacidad al soltar, Color o Tono según «Desde la piel», sección solo en anime y semirrealista) se quedan como están hasta la revisión visual.
