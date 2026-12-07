# M5 — Rehacer expresiones y visemas

> Ficha del 2026-12-08 (nivel: fuerte). Fila M5 del listado; cierra también F57 (`expresiones.json` vacío). Pedido del
> usuario (aprobado): expresiones de lo normal a lo extremo, que funcionen con todo el recorrido de los ojos de M7 (D68)
> y con la mandíbula con pesos de M6 (D67), pensando en VRM y en los juegos. Escrita tras leer `expresiones.py`,
> `cara_anime.py` (EyeFit, `blink_delta`, `_lid_cover`, `face_delta`), `exportar_datos.export_species`, las fichas 9.7,
> 9.8, M6 y M7, `probar_expresiones.py`/`.gd`, `recetas_expresiones.gd`, `character_baker._read_expressions`,
> `shape_weights.gd`, `body_view.gd` y `body_actions.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** volver a llenar `blender/expresiones.json` con 11 expresiones VRM (`happy`, `angry`, `sad`, `surprised`,
`blinkLeft`, `blinkRight`, `aa`, `ih`, `ou`, `ee`, `oh`) que no se rompan, y poder probar su intensidad en el editor.
**Hecho cuando:**
1. `cuerpo.glb` lleva las 11 `expr_*` y sus correcciones; las demás formas, la malla, `ojos.json` y
   `articulaciones.json`, idénticos.
2. Cada expresión a 1 en la cara anime: mueve algo (no está vacía, MEDIDA de cuánto), 0 cruces y 0 invertidos nuevos en
   la piel de la cabeza (la bolsa del ojo cerrado, aparte: MEDIDA). El parpadeo cierra (hueco ≤ 0,3 mm).
3. Combinadas (cada emoción + cada visema; parpadeo + cada emoción salvo `happy`; parpadeo + cada visema) y en los 10
   extremos de Ojos de M7 (con sus correcciones): 0 cruces nuevos en la piel, o lo que se mida, `# PROVISIONAL`.
4. Las piezas que siguen a la cara (capas y líneas del ojo, cejas, pestañas, pelo con mapa) las copian solas (ya lo hacen
   por nombre); salen en el `.glb` y la `.tscn` como formas VRM a 0.
5. En el editor, lista «Expresión» y un deslizador «Intensidad» (0–100 %): de lo normal a lo extremo.

## 2. Medido antes de diseñar (neutro anime, Blender)

- Por qué se veían mal (PLAN 2026-11-25, 9.7.1): el parpadeo propio invertía 236 triángulos por ojo; `happy` 34 en la
  boca; `surprised`, 4 cruces. Hoy (M7) el parpadeo sigue igual: a 1, 63 invertidos y 73 cruces en piel visible, sobre
  todo en las esquinas (la piel de al lado del ojo baja más que la esquina) y la bolsa aplastada contra la corona.
- Las unidades ARKit del ojo (`eyeBlink`, `eyeSquint`, `eyeWide`, `cheekSquint`) están hechas para el ojo humano:
  sobre el lazo anime cruzan (`eyeBlink`: 200 cruces) o mueven el lazo y estropean el parpadeo (con `browDown`, 322 cruces
  al sumarle el parpadeo).
- Mandíbula (pesos de M6, giro rígido): 0 cruces hasta 24°; a 25°, 5 invertidos. Las visemas de visemes02 cruzan la bolsa
  con el labio (I: 8, O: 12, U: 2); hacer que la bolsa siga a los labios (operador armónico) lo empeora (U: 52).
- Cejas (banda de AC.6c): `browDownLeft` la baja 4,4 mm por dentro; `browInnerUp` la sube 3,8; `browOuterUp` 2,7 por fuera.
- Boca anime: 23,5 mm de ancho. `mouthSmile` a 1 sube la comisura 12,4 mm (media boca: demasiado).

## 3. Archivos

- Tocados: `blender/expresiones.py` (operadores propios y correcciones), `blender/expresiones.json` (recetas, versión 2),
  `blender/cara_anime.py` (`EyeFit.lid_delta`; `blink_delta` pasa a usarlo), `godot/app/body_view.gd` y
  `godot/app/body_actions.gd` (intensidad), `pruebas/godot/recetas_expresiones.gd` (las correcciones nuevas).
- Regenerados: `godot/datos/humana/` con `exportar_datos.py` (`cuerpo.glb`, manifiesto).
- Prueba nueva: `pruebas/fase_3/probar_expresiones_m5.py`. Adaptadas (lista de formas esperadas, sin tocar límites):
  `pruebas/fase_3/probar_expresiones.py` y `pruebas/godot/probar_expresiones.gd`.
- Documentos: listado, `PLAN.md`, `revision-visual.md`, `ruta/DECISIONES.md` (D69), `godot/datos/FORMATO.md`.
- No se tocan: presets, `deslizadores.csv`, huesos, pesos, otros deslizadores, formato del proyecto, límites existentes,
  `CLAUDE.md` (el texto nuevo se propone).

## 4. Diseño

1. **Párpados propios** (`EyeFit.lid_delta(state, side, arriba, abajo, dentro)`), en el marco del ojo (u de esquina a
   esquina, como M7): en cada columna u, el arco de arriba baja `arriba` (más `dentro` hacia la esquina interior) de la
   distancia hasta el de abajo, y el de abajo sube `abajo`. La piel de encima y de debajo sigue a su párpado con una
   caída suave (`LID_REACH`), repartida hacia los lados (`LID_WIDTH`) y sin pasar nunca al párpado (`LID_KAPPA`): en cada
   columna es monótona, así no se dobla. La bolsa: la franja central no se mueve y el resto se aprieta contra su párpado
   (como `_lid_cover`, D68: el párpado **tapa** el iris); al cerrarse del todo se hunde `LID_PUSH` (queda detrás de la piel).
   Parpadeo = `arriba` 0,65 y `abajo` 0,35 (`LID_BETA`): los párpados se juntan algo por debajo del centro.
2. **Las unidades ARKit no mueven el lazo ni la bolsa** (los párpados son solo del punto 1): se quita su movimiento del
   lazo antes de `face_delta`. Así el parpadeo + cualquier emoción sin párpados no cruza.
3. **Boca:** abrir = **giro de `Jaw` horneado en la forma** (pesos de M6, como el skinning de Godot) — D69. Ancho y
   morro y comisuras: deformación suave del espacio alrededor de la boca (labios y bolsa juntos): no cruza.
   `mouthFrown` (ARKit) para la boca triste o enfadada.
4. **Recetas** (`expresiones.json`, versión 2): unidades con su peso, más `"mandibula"` (grados), `"parpados"`
   (`arriba`, `abajo`, `dentro`, fracción de la abertura) y `"boca"` (`ancho`, fracción; `adelante` y `comisuras`, metros). Los
   parpadeos, `"propio"`. Simétricas, como antes.
5. **Correcciones** (regla del producto, como las del 9.7): cada expresión con párpados lleva
   `expr_<nombre>*<forma de ojo>` para las 10 formas de Ojos: así cierra o se entorna igual con el ojo achinado, grande,
   inclinado o movido. Todas al final de las `expr_*` (50 con las recetas de hoy).
6. **Editor:** `body_view.set_expression(nombre, intensidad := 1.0)`; en la barra, junto a la lista, un deslizador
   «Intensidad» (0–100 %, oculto sin expresión). No se guarda.
7. **VRM y juegos (D69):** las formas valen solas (VRM no mueve huesos desde una expresión). `happy` entorna los ojos
   desde abajo: con el parpadeo encima cruza; en VRM, `happy` debe llevar `overrideBlink` (se apunta para la Fase 17).

## 5. Prueba (`probar_expresiones_m5.py`, Blender, sobre el `.glb` regenerado)

- Cada expresión: MEDIDA de cuánto mueve (mm) y que mueva al menos `MIN_MOVE_MM` (`# PROVISIONAL`); visemas: la boca
  abre (MEDIDA, mm entre labios) y `aa` es la que más.
- 0 cruces e invertidos nuevos en la piel de la cabeza: cada una sola, combinaciones del §1.3, con `nariz_anime`, y en los
  10 extremos de Ojos (con correcciones). Bolsa del ojo y residuos del parpadeo: MEDIDA, con límite `# PROVISIONAL`.
- Parpadeo: hueco ≤ 0,3 mm en reposo y en los extremos (con sus correcciones).
- Cejas siguen (la banda se mueve con `angry`, `sad`, `surprised`: MEDIDA).
- 5 cuerpos del editor + cara anime: MEDIDA.
- Control negativo: sin quitar el lazo de las unidades (falla parpadeo + `angry`), parpadeo de M7 (fallan los invertidos),
  sin correcciones (falla el hueco con Alto bajado).
- Además: `probar_expresiones.py` y `.gd`, `probar_ojos_extremos.py`, `probar_glb.gd --ojos`, `probar_carga`.

## 6. Trampas

- `exportar_datos.py` tarda unos 13 min: `timeout 1800`.
- `probar_ojos_extremos.py` usa `fit.blink_delta`: cambia con el parpadeo nuevo (debe seguir cerrando).
- `probar_forma_ojo.py` guarda sha256 fijos de `cuerpo.glb`: fallará al regenerar (como en M6 y M7).
- Muchas formas nuevas (correcciones): vigilar la memoria al arrancar (tope de 4 GB).

## 7. Juicio visual

En el editor, barra de abajo: lista «Expresión» y «Intensidad», con la cara anime y con los extremos de Ojos. Exportar el
`.glb` y poner cada forma a 1. Lo juzga el responsable; las recetas se retocan en `blender/expresiones.json` y se
regenera.

## 8. Si te atascas

Si una expresión cruza a 1, bajar su peso al mayor sin cruces (se mide) antes que inventar. Si el parpadeo no llega a
0 en la piel, medir el resto y decirlo (no se relaja ningún límite).

## 9. Lo que cambió al trabajar (2026-12-08)

- `mouthSmile` cruzaba la bolsa con el labio de abajo con cualquier peso (desde 0,2): la sonrisa es la boca propia
  (`comisuras`), que no cruza. `LID_BETA` 0,35 y `LID_WIDTH` 2 mm: medido, el parpadeo deja 3 invertidos de esquina por
  ojo (con 0,25: 6 cruces y 6; con el de M7: 73 y 63). Hacer que la bolsa de la boca siga a los labios (operador
  armónico) empeoraba las visemas: no se usa.
- Correcciones para las 10 formas de Ojos (no solo Alto y Tamaño): sin las de Posición y Separación el hueco del
  parpadeo pasaba de 0,3 mm y el ojo movido cruzaba.
