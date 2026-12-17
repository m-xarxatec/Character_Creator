# M47 — Piezas rígidas más ligeras

Nivel: fuerte. Ficha del 2026-12-10, escrita tras medir todos los `.glb` de `godot/packs/claude_*` y leer
`addons/creador/body_piece.gd`, `body_fit.gd`, `pack_library.gd`, `assets_3d_codex/herramientas/mapa.py` y los
`write` de `generar_colas.py`, `generar_cola_tiburon.py` y `generar_piezas_crecen.py`. Relacionada con M21 (memoria),
sin aplicarla. **Decidido el 2026-12-17 (usuario): opción B = la 2 (M47a, memoria) y después la 3 (M47b, disco).**

## 1. Cómo se guarda hoy
Las piezas «sigue_al_cuerpo» sin mapa llevan en su `.glb` una forma glTF por forma del cuerpo con el desplazamiento
**de cada vértice** (POSITION, float32). Al ponerla, Godot sube todas a la tarjeta y `BodyPiece.follow` copia los
pesos del cuerpo por nombre. No hay `.mapa`.

## 2. Medida (2026-12-10; scripts en el scratchpad de la sesión: `medir.py`, `afin.py`, `huesos.py`, `medir_mem.gd`)
Todas las de abajo van al 100 % de un hueso (Hips, Spine o Head) y tienen una sola primitiva.

| Clase | Piezas | Datos de formas en disco | Búfer de vídeo puesta (con formas) |
| --- | --- | --- | --- |
| **Traslación pura** (mismo vector en todos los vértices, desviación 0 mm) | colas_kitsune, cola_tiburon, las 4 de piezas_crecen | 12,54 + 1,60 + 0,31 = **14,5 MB** | colas 25,0 MB; tiburón 3,2 |
| **Caja** (traslación + escala por ejes; residuo afín 0,0000 mm, fuera de la diagonal < 1e-8) | casco_felino_v2, casco_cornudo, casco_medieval, sombrero_bruja (+ cinta y hebilla) | 11,85 + 17,93 + 13,77 + 9,43 + 0,40 = **53,4 MB** | felino 22,2; cornudo 33,8; medieval 26,0; sombrero 17,4 |
| **No cumplen** (se quedan) | gorras (4), casco_astronauta (4), orejas de gato y de conejo (4), tentáculos | — | residuo afín 1,1 a 28,7 mm |

- Las formas en la tarjeta cuestan ~20 B por vértice y forma (colas: 55 k vértices × 19 formas ≈ 22 MB de los 25).
- La lista de 61 MB (de `IDEAS.md`) era estimada: tentáculos, gorras, casco de astronauta y orejas no son rígidas; sí
  lo son los cascos cornudo y medieval, que llegaron después. Total convertible: **~68 MB de disco**.

## 3. Opciones (elige el responsable)
1. **Mapa actual (`.mapa` v1), sin cambiar el formato**, solo para la traslación pura: colas y tiburón son la media de
   8 vértices del cuerpo (k = 8, pesos 1/8, sin alturas, `minimos` = 0,008 = su `ROOT_MIN_MOVE`); piezas_crecen, 1
   vértice (k = 1). Exacto. Ahorro en disco ~10 MB (colas 12,5 → mapa ~3,7 MB). **En memoria, 0** (`BodyFit` vuelve a
   crear todas las formas) y suma tiempo de ajuste. Contradice lo decidido en MP.3.3 (`PLAN.md`: «colas y cola de
   tiburón: sin mapa, decidido»). Las cajas no caben en el mapa (pesos ≥ 0 y comunes a los 3 ejes).
2. **Solo en memoria, sin cambiar el formato:** al cargar la pieza se mira en el `ImporterMesh` (CPU, sin leer la
   tarjeta) si cada forma es traslación o caja (≤ 0,01 mm); si lo es, la malla se crea sin formas y la pieza guarda
   por forma su vector y su escala. `BodyPiece.follow` compone `bind × X(pesos)` (X = escala por ejes + traslación),
   y `CharacterBaker` aplica la misma X al exportar. Ahorro: el búfer de formas de cada pieza puesta (~22 MB colas,
   ~32 cornudo…); en disco, 0.
3. **Formato nuevo** (sube la versión del pack): la ficha de la pieza (o el `.glb`, en `extras`) trae un vector o una
   caja por forma y el generador escribe el `.glb` sin formas. Ahorro: ~68 MB de disco + lo de la opción 2.

## 4. Diseño (opciones 2 y 3)
- Detección / lectura: una función nueva del núcleo `rigid_shapes(mesh) -> {nombre: [t, s]}` o vacío.
- `body_piece.gd`: en `follow`, X = Σ peso·(t, s) del cuerpo por nombre; `skin.set_bind_pose(i, bind_refit × X)`.
- `character_baker.gd`: al hornear la pieza, posiciones = X(p) antes de la piel; sin formas que exportar (las del
  cuerpo se hornean). El `.glb` del personaje debe salir igual (posiciones ≤ 0,01 mm).
- Riesgo: con escala por ejes (cajas) la piel transforma las normales con la misma matriz, no con su inversa
  traspuesta: las posiciones son idénticas, las normales pueden cambiar algo (se mide antes de aprobar). En traslación
  pura todo es idéntico.

## 5. Archivos (opción 2; la 3 suma `pack.json`, los generadores y la versión del formato)
`godot/addons/creador/body_piece.gd`, `character_baker.gd`, el cargador de piezas (`pack_library.gd` o
`piece_import.gd`, por confirmar) y una prueba nueva `pruebas/godot/probar_piezas_rigidas.gd`. Más de 3 archivos
del núcleo (señal 1): necesita aprobación. No se tocan: presets, manifiesto, malla base, huesos, límites.

## 6. Prueba
`probar_piezas_rigidas.gd`: para cada pieza convertida, la posición final de sus vértices (piel + formas) con 4
cuerpos (deslizadores al mínimo, al máximo, mezcla y Altura ×0,65), antes y después: diferencia ≤ 0,01 mm
(PROVISIONAL); mide el búfer ahorrado. Más `probar_packs`, `probar_piezas` y las de exportación que carguen esas
piezas. Control negativo: falsear un vector de una forma y ver que salta.

## 7. Decisiones (2026-12-17, usuario)

- **B:** primero **M47a** (opción 2: solo en memoria, sin cambiar el formato) y después **M47b** (opción 3: los
  generadores escriben el `.glb` sin formas y el vector o la caja por forma va en la ficha de `pack.json`; sube la
  versión del formato; M47a sigue leyendo los packs viejos).
- **Rigidez (pedido del usuario, hecho el 2026-12-17):** las piezas con física son más rígidas que el pelo:
  `fisica_pack.RIGIDEZ` 3,0 y `RIGIDEZ_PUNTA` 1,5 (el pelo, 1,0 y 0,4); las orejas de conejo, como antes (1,0 y 0,4,
  decisión del usuario: con 3,0 su punta se movía 14–17 mm al andar, por debajo de `SWING_MM`). Solo cambia `pack.json`.

## 8. M47a — diseño

- **Detección** (núcleo nuevo `godot/addons/creador/rigid_shapes.gd`): `detect(mesh) -> {forma: [t, s]}` (vacío si alguna
  forma no es traslación ni caja con ≤ 0,01 mm de residuo, o si la malla no tiene formas). `strip(mesh_instance, shapes)`:
  la misma malla sin formas (mismas superficies, material y piel), guarda `shapes` en meta `rigid_shapes`. Se llama en
  `BodyPiece.attach` (las piezas sin mapa ni «corte»/«derivada»; la detección decide sola: las que no cumplen, igual).
- **Seguir al cuerpo:** `BodyPiece.follow`: X = escala por ejes `1 + Σ w·(s − 1)` y traslación `Σ w·t` (las formas son
  lineales: exacto); cada bind pose = la del cuerpo (o el reposo del hueso de cadena) **× X**.
- **Lo que lee las formas de la pieza** (con X ya en la piel, hornear y exportar con la piel de la pieza sale igual sin
  tocarlo). Revisar uno a uno: `MeshBaker`, `CharacterBaker`/exportación, `PieceChains._shaped_points` (D6a: coloca las
  articulaciones con las formas: con X), `PieceAdjust` (M17) y `HairChains`. Lo que no use la piel, con X.
- **Trampa (D6a):** colas y tiburón tienen cadenas: sus binds `x_*` también llevan × X; sus pesos no son ya 100 % de un
  hueso (da igual: X es la misma para todos los vértices).
- **Prueba** `pruebas/godot/probar_piezas_rigidas.gd` (§6): las 10 piezas, 4 cuerpos, posición final antes/después
  ≤ 0,01 mm (PROVISIONAL); con cadenas (colas, tiburón) también en reposo y en el `.glb` exportado; mide la memoria de
  formas ahorrada; control negativo (falsear el vector de una forma).

## 9. M47a — lo que cambió (2026-12-17)

- **Núcleo:** `rigid_shapes.gd` (nuevo), `body_piece.gd` (`attach` quita las formas; `follow` pone X en las binds),
  `piece_chains.gd` (`_shaped_points` y `_add_bones` con X). Lo que va por la piel (hornear, exportar), sin tocar.
- **Expresiones (decisión del usuario):** las `expr_*` de una pieza rígida se quitan: los cascos y el sombrero no se
  mueven al abrir la boca, ni en el editor ni en el `.glb` (antes `expr_aa` bajaba el casco hasta 38 mm).
- **Filtro (aprobado):** solo se miran las piezas que cuelgan enteras de un hueso (no se leen las formas de las prendas
  grandes: traje EVA, 0,36 s).
- **Normales de las cajas (aprobado, revisión visual):** con la inversa traspuesta cambian hasta 9° con el cuerpo al
  máximo (cinta del sombrero); en traslación pura, igual.
- **12 piezas**, ~108 MB de memoria de vídeo menos puestas (cornudo 28,5; medieval 21,9; colas 19,9; felino 18,8;
  sombrero 15,0…); posiciones ≤ 0,01 mm de antes con 4 cuerpos, con cadenas y en el `.glb`.
- **Huella del `.glb` del casco** (`probar_mapa_zonas_programa`, `probar_pintar_zonas_programa`): rota desde D11
  (`31b2611`, formas `corr_*`, por bisección) y otra vez por M47a; puesta al día con OK del usuario.

## 10. M47b — diseño (2026-12-17)

- **Formato:** `PackLibrary.VERSION` 1 → 2 (lee 1 y 2). Campo opcional de la ficha de una pieza, `"rigida"`:
  `{forma: [[tx, ty, tz], [sx, sy, sz]]}` (metros; s = [1, 1, 1] en traslación pura), sin las expresiones (M47a). Solo
  en piezas «sigue_al_cuerpo» sin «mapa», «corte», «derivada» ni «generador»; se valida en `scan`. Los packs que lo
  llevan escriben `"version": 2`.
- **Carga:** `load_piece` pone `"rigida"` en el meta `rigid_shapes` de la malla; `BodyPiece.attach` no detecta si ya lo
  trae (el `.glb` no tiene formas). Sin el campo, M47a como hoy (packs viejos y del usuario).
- **Generadores** (`claude_colas`, `claude_cola_tiburon`, `claude_piezas_crecen`, `claude_casco_cornudo`,
  `claude_casco_medieval`, `claude_casco_felino_v2`, `claude_sombrero`): herramienta nueva
  `assets_3d_codex/herramientas/rigida_pack.py` (`separar(v, targets)`: [t, s] por forma, ajuste como
  `RigidShapes.fit_shape`, residuo ≤ 0,01 mm o error; quita las `expr_*`); el `.glb` sale sin formas y la ficha con
  `"rigida"`. Las demás piezas de esos packs, igual.
- **Prueba** (`probar_piezas_rigidas.gd`): «antes» = la misma malla con las formas rehechas desde `"rigida"`; las 12
  piezas traen el campo; un `"rigida"` mal escrito no vale en `scan`. Antes de regenerar, las posiciones de las 12 con
  los 4 cuerpos se guardan (scratchpad) y después se comparan: ≤ 0,01 mm.

## 11. M47b — lo que cambió (2026-12-17)

- **Hecho como §10.** 12 `.glb` sin formas y «rigida» en 7 `pack.json` (version 2): **67,9 MB menos de disco**
  (cornudo 17,9; medieval 13,8; colas 12,5; felino 11,9; sombrero 9,4…). A ≤ 0,0006 mm de los packs v1.
- **De más (una línea cada uno):** `claude_orejas/generar_orejas.py` (`write_glb` sin `"targets": []`, que no es glTF
  válido; lo usa el sombrero) y `probar_packs.gd` (versión «más nueva» = `VERSION + 1`).
- **Verdad independiente:** `pruebas/godot/datos/piezas_rigidas_ref.json` (16 vértices × 4 cuerpos × 12 piezas, medidos
  con los packs v1): un `t` falseado da FALLO.
- **Huellas del casco** (`probar_mapa_zonas_programa`, `probar_pintar_zonas_programa`): al día con OK del usuario
  (redondeo de t y s: ≤ 0,00012 mm; el `.gmolde` guarda el sha256 de la pieza).
