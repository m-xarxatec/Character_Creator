# M20a — Objetos de pack en los puntos de agarre

> Ficha del 2026-12-08 (nivel: medio). Fila M20a del listado (M20 partida en M20a–M20e). Escrita tras leer
> `blender/anclajes.py`, `rigid_piece.gd`, `piece_import.gd`, `body_view.gd` (`_set_accessory`, `_imported_parts`,
> `_set_zones`), `character_baker.gd` (accesorios), `app/bone_labels.gd`, `app/test_sword.gd`,
> `herramientas/zonas_pack.py`, `herramientas/probar_zonas_packs.py` y `probar_packs.gd` (`_check_claude`).
> **Diseño elegido: A** (coordinador, 2026-12-08, por delegación del usuario). Al comprobarlo: `GlbInspect` (D59)
> también quita `COLOR_0` (lista blanca), así que A toca `glb_inspect.gd` además de `piece_import.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que un objeto (escudo, hacha, maza, bastón) de un pack `claude_*` se ponga colgado de un punto de agarre
(`socket_hand_r`, `socket_hand_l`, `socket_back`, `socket_hip`) con sus zonas (madera, metal, cuero…), en el editor y
en el `.glb`, para que M20b–M20e solo tengan que modelar.
**Hecho cuando:**
1. Una pieza de pack `tipo: accesorio`, `sigue_al_cuerpo: false`, con `archivo` y `anclaje.hueso` = un anclaje, se pone
   colgada de él y «Colocar» la lleva a los otros tres.
2. Sus zonas se ven y se pueden pintar, y salen en el `.glb` exportado.
3. `probar_packs` y `probar_zonas_packs.py` en verde con el pack de prueba; sin campos nuevos en `pack.json`, sin formato
   ni versión nuevos; presets, malla base y huesos sin cambios.

## 2. Qué existe ya (reutilizar)

- **Anclajes:** los 4 huesos `socket_*` (`blender/anclajes.py`), con los ejes del mundo (Y arriba, Z delante); la mano,
  en el centro de la palma. En el `.glb`, nodos vacíos (`sockets.gd`).
- **Accesorios rígidos:** `RigidPiece` (AB.11, 13.3d) cuelga una pieza de un hueso con `BoneAttachment3D`;
  `RigidPiece.is_rigid` ya acepta `tipo: accesorio` + `sigue_al_cuerpo: false` + `archivo` (lo lee `PieceImport.read`).
- **Elegir el agarre:** «Colocar» (13.1a–13.1c, `place_row.gd`, `bone_labels.SOCKETS`): hueso, posición, giro y escala;
  se guarda en el `.gmolde` (13.1c) y se deshace (M72). No hace falta ningún campo nuevo para mano, espalda o cadera.
- **Exportar:** `CharacterBaker` pasa los accesorios a mallas al 100 % de su hueso (13.3e lo prueba con `socket_hand_r`).
- **Lo que falta:** `PieceImport._append`/`_mesh` solo copian posición, normal y UV: **se pierde `COLOR_0`**, así que
  las zonas declaradas no pueden funcionar en un objeto rígido. Y `probar_zonas_packs.py` exige `zonas` (con los
  códigos del `COLOR_0`) en toda pieza `claude_*`. Hoy ningún pack `claude_*` trae un accesorio rígido.

## 3. Archivos

- Núcleo: `godot/addons/creador/glb_inspect.gd` (con `keep_colors`, valida y conserva `COLOR_0`; sin él, igual que
  antes) y `piece_import.gd` (`read(path, keep_colors)`: copia `ARRAY_COLOR` a las partes). `character_baker.gd`
  (`RigidPiece.to_skinned` ya conserva los arrays) y `zone_export.gd` no cambian.
- Interfaz: una línea en `godot/app/body_view.gd` (`_imported_parts` pide los colores solo si la ficha trae «zonas»).
- Pack de prueba: `assets_3d_codex/claude_objetos/generar_objetos.py` → `godot/packs/claude_objetos/` (un bastón
  sencillo de cilindros, genérico, sin plano: no hay referencias de objetos en `planos/`), su fila en `plan_assets.md`,
  `CREDITOS.md` y `CLAUDE_MAX_BYTES`.
- Prueba nueva: `pruebas/godot/probar_objetos_agarre.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: el resto de `app/`, formato, presets, malla, huesos, `anclajes.py`, renderizador, límites existentes.

## 4. Diseño

1. **Geometría:** cada objeto con el agarre en el origen y el largo a lo largo de +Y (como `test_sword.gd`), en metros;
   hueso de serie: `socket_hand_r` (escudo: `socket_hand_l`); el usuario lo cambia con «Colocar».
2. **Zonas (a elegir):**
   - **A) (elegida)** `PieceImport` conserva `COLOR_0` al aplanar (una línea en `_append` y otra en `_mesh`): el
     objeto lleva zonas como cualquier prenda y `probar_zonas_packs` no cambia. Toca el núcleo; vale también para piezas
     importadas solo si su ficha trae «zonas»: las del usuario (sin «zonas») siguen sin `COLOR_0`, como antes
     (si no, glTF multiplicaría su color al exportar). Cuernos y halo son de generador: no pasan por aquí.
   - **B)** Sin zonas: una parte por material glTF (cada una con su color, como 13.3d) y `probar_zonas_packs` salta los
     accesorios rígidos. No toca el núcleo, pero cambia lo que comprueba una prueba (señal de alarma 2) y los objetos no
     tienen material (metal, cuero) por zona.
3. **Pack:** un pack por familia (`claude_escudos`, `claude_hachas`, `claude_mazas`, `claude_bastones`) en M20b–M20e;
   aquí, solo el de prueba.

## 5. Prueba (`probar_objetos_agarre.gd`, sin ventana)

- El bastón de prueba se pone colgado de `socket_hand_r`; «Colocar» lo lleva a `socket_back`, `socket_hip` y
  `socket_hand_l`, y sigue al hueso al mover la mano.
- Con A: sus mallas llevan `COLOR_0` y los códigos de zona del `.glb`; en el `.glb` exportado, las zonas siguen ahí.
- Control negativo: sin la copia de `ARRAY_COLOR` falla «zonas del objeto».

## 6. Riesgos

- En el maniquí vivo el anclaje de la mano lleva la escala de Proporción (5.6): el objeto crece con la mano en el
  editor; en el `.glb`, escala 1.
- Con pose A, un objeto vertical en la mano no queda «empuñado»: se ajusta con «Colocar» o en el juego.
