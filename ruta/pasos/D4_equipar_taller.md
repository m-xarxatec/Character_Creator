# TA.6 — Equipar las piezas del Taller (D4)

> Ficha del 2026-12-13 (nivel: medio). Fila D4 del listado. Escrita tras leer `ta.5_biblioteca_local.md`,
> `taller_assets/asset_store.gd` (`_pack_data`: `"especies": []` a propósito hasta TA.6), `sword_generator.gd`
> (M57c: el origen es el centro del mango), `piece_import.gd` (M78: `anclaje` en `socket_hand_r`), `rigid_piece.gd`,
> `pack_library.gd` (`pieces`, `OWN_PREFIX`), `project_bundle.gd` (M59) y `app/pieces_panel.gd`.
> **Aprobada el 2026-12-13 (D79):** A, A y A (§8). Hecho el 2026-12-13.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la espada y las demás piezas guardadas en el Taller se pongan en la mano del personaje desde
Accesorios y salgan con él en el `.glb`.
**Hecho cuando:**
1. En Accesorios hay un apartado **«Taller»** con las piezas guardadas en el Taller, cada una con el nombre que le puso
   el usuario. Se sabe que son del Taller por su carpeta (`user://packs/taller_*`), no por su nombre.
2. Un clic la pone en la mano derecha (`socket_hand_r`), cogida por el centro del mango y con los dedos cerrados
   (M38b). «Colocar» la lleva a otra mano, a la espalda o a la cadera, como cualquier accesorio rígido.
3. Sale en el `.glb` con el personaje (como las piezas rígidas de hoy: malla al 100 % de su hueso, con sus colores).
4. Guardar en el Taller (nueva o cambiada) actualiza el apartado sin reiniciar; si está puesta, se ve el cambio.
5. Las piezas guardadas antes de TA.6 también se pueden poner (§8, P1).
6. Se guarda en el `.gmolde` como cualquier accesorio (pieza, hueso, sitio).

## 2. Qué ya está y qué no entra

- **Ya está:** accesorios rígidos con archivo (`RigidPiece.is_rigid`, 13.3d), «Colocar» y agarres (13.1b, F72, M38b),
  exportarlos (`CharacterBaker`, `rigid`), el origen de la espada en el mango (M57c), releer los packs (M78).
- **No entra:** meter las piezas del Taller dentro del `.gmolde` para abrirlo en otro equipo (hoy M59 solo mete las
  importadas `propia_*`; idea al listado, D4b); la camiseta del Taller (D5); un apartado «Importadas» (idea).

## 3. Pasos

Un solo paso (medio).

## 4. Archivos

- Tocados (núcleo): `taller_assets/asset_store.gd` (la ficha escribe `anclaje`; pone al día las de antes, §5.3);
  `pack_library.gd` solo si hace falta una función `is_workshop(card)` (la carpeta empieza por `AssetStore.PREFIX`).
- Tocados (app): `pieces_panel.gd` (el apartado «Taller»), `taller_assets/workshop_page.gd` o `main.gd` (al guardar
  en el Taller, releer los packs y rehacer las filas de Accesorios).
- Prueba nueva: `pruebas/godot/probar_equipar_taller.gd` (sin ventana). Se relanzan `probar_biblioteca_asset.gd`,
  `probar_importar_pieza*.gd` (si existe), `probar_exportar.gd` y la autoprueba.
- Documentos: listado, `PLAN.md`, `revision-visual.md`, la ficha TA.5 (una línea: `especies` ya no es `[]`, ver TA.6).
- No se tocan: generadores, receta, `RigidPiece`, el exportador, presets de serie.

## 5. Diseño

1. **Ficha de la pieza** (`AssetStore._pack_data`): además de lo de hoy, `"anclaje": {"hueso": "socket_hand_r",
   "transform": <identidad>}`, como `PieceImport`. `especies` según §8, P2.
2. **Apartado «Taller»** en Accesorios (`pieces_panel.gd`): al final de la lista, un título «Taller» (como los
   títulos de sección de la interfaz) y debajo las filas de las piezas del Taller, ordenadas por nombre, con lo mismo
   que las demás (poner/quitar, «Colocar», color). Las piezas del Taller **no** salen en la lista general. Si no hay
   ninguna, según §8, P3.
3. **Piezas de antes** (sin `anclaje`): según §8, P1.
4. **Al guardar en el Taller:** se relee la biblioteca de packs y se rehacen las filas de Accesorios (como M78). Si
   la pieza está puesta, se vuelve a poner con la malla nueva y conserva su hueso y sitio.
5. **Borrar en el Taller** una pieza puesta: se quita del personaje (sin error) y sale del apartado.

## 6. Prueba (`probar_equipar_taller.gd`)

- Guardar una espada con `AssetStore` en una carpeta temporal: su `pack.json` lleva `anclaje` en `socket_hand_r`; la
  biblioteca la ve como accesorio rígido de la especie.
- El panel de Accesorios: la pieza sale bajo el título «Taller» con el nombre dado, y no en la lista general; con un
  nombre igual al de una pieza de serie, sigue en «Taller».
- Ponerla: cuelga de `socket_hand_r`; el centro del mango cae en el origen del agarre (< 1 mm, PROVISIONAL).
- Exportar: el `.glb` lleva su malla con piel al 100 % de la mano.
- Una pieza de antes (ficha sin `anclaje`, `especies: []`) se puede poner (§8, P1).
- Guardar de nuevo con otro largo de hoja: la puesta cambia de malla y conserva el sitio. Borrarla: sale y se quita.
- Control negativo: sin el apartado (filtro por carpeta) o sin `anclaje` → FALLO.

## 7. Trampas

- El nombre lo elige el usuario: puede coincidir con el de otra pieza o tener acentos; se distingue por la carpeta.
- Android: sin Taller ni packs del usuario (`Platform.can("packs_usuario")`): el apartado no sale.
- `RigidPiece.build` lee `card["anclaje"]["hueso"]` sin comprobar: una ficha sin `anclaje` rompería.
- Las rutas, en minúsculas y con `/`.

## 8. Decisiones tomadas (D79, 2026-12-13, usuario: A, A y A)

- **P1 — Piezas guardadas antes de TA.6** (sin anclaje). **A)** El programa las pone al día solo, una vez, al listar
  la biblioteca (añade el anclaje a la mano en su `pack.json`, con el guardado seguro de TA.5). **B)** No se pueden
  poner hasta volver a guardarlas en el Taller. Recomendado: A.
- **P2 — Especies.** **A)** Valen para cualquier especie que tenga el hueso de la mano (son objetos, no dependen del
  cuerpo). **B)** Solo para la especie con la que estaba el editor al guardarla. Recomendado: A.
- **P3 — Apartado vacío.** **A)** El título «Taller» sale siempre; sin piezas, con la pista «Guarda una pieza en el
  Taller para verla aquí». **B)** Solo sale si hay alguna. Recomendado: A.
