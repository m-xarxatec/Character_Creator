# M47 — Piezas rígidas más ligeras

Nivel: fuerte. Ficha del 2026-12-10, escrita tras medir todos los `.glb` de `godot/packs/claude_*` y leer
`addons/creador/body_piece.gd`, `body_fit.gd`, `pack_library.gd`, `assets_3d_codex/herramientas/mapa.py` y los
`write` de `generar_colas.py`, `generar_cola_tiburon.py` y `generar_piezas_crecen.py`. Relacionada con M21 (memoria),
sin aplicarla. **Parada al final del paso 2: el ahorro grande exige cambiar el formato de los packs (decide el responsable).**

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
