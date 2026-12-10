# M27c — UV sin solapes en los generadores

> Ficha del 2026-12-10 (nivel: fuerte). Fila M27c del listado; sigue a M27b (`ruta/pasos/M27b_textura_ropa_glb.md`).
> Escrita tras leer los 9 `write_glb` que escriben `TEXCOORD_0`, `herramientas/mapa.py`, `body_fit.gd` (el mapa
> exige el mismo número de vértices que la pieza), `pattern_bake.gd` y `probar_packs.gd` (`CLAUDE_MAX_BYTES`).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** los generadores escriben UV en islas sin solapes, para que el dibujo horneado (M27b) no salga del otro lado.
**Hecho cuando:**
1. Con las UV nuevas, en cada pieza con UV de los packs `claude_*`: solape ≤ `MAX_OVERLAP` (medido en píxeles, sin
   contar triángulos repetidos en el mismo sitio) y ningún triángulo de costura (el criterio `STRETCH` de `PatternBake`).
2. Cada uno de los 9 `write_glb` escribe esas UV: los triángulos siguen en el mismo sitio y cada vértice repetido lleva
   los mismos huesos, pesos, color y formas.
3. Con mapa (`own`), el `.mapa` tiene los mismos vértices que el `.glb`.

## 2. Qué no entra (PARADA)

- **Regenerar los packs:** no. `CLAUDE_MAX_BYTES` es el tamaño exacto de cada pack y los vértices repetidos lo suben;
  regenerar = cambiar esos límites (lo decide el responsable). Afecta a los **61 packs `claude_*` con UV** (todos
  menos `claude_escudos`, `claude_luces` y `claude_objetos`).
- Godot (`pattern_bake.gd`, `SIZE`, `STRETCH`), presets, manifiesto, formato de packs o de proyecto, malla base, huesos.

## 3. Archivos

- Nuevo: `assets_3d_codex/claude_gorra/uv_atlas.py` (junto a `glb.py`, que ya importan todos los generadores).
- Tocados (2-3 líneas cada uno): `write_glb` de `generar_orejas`, `generar_tentaculos`, `generar_sudadera`,
  `generar_gorra`, `generar_falda`, `generar_casco`, `generar_traje`, `generar_vestido` y `generar_coraza`;
  `herramientas/mapa.py` (repite en el mapa los mismos vértices).
- Prueba nueva: `assets_3d_codex/herramientas/probar_uv_atlas.py`. Se repasa `herramientas/probar_own.py`.
- Documentos: listado, `PLAN.md`, `revision-visual.md`.

## 4. Diseño

- **Causa:** u = ángulo alrededor de un eje vertical, v = altura. Todo lo que está en el mismo ángulo y altura cae en el
  mismo sitio: forro y cara de fuera, el lado de dentro y el de fuera de un zapato, manga y costado. Y los triángulos
  que cruzan el ángulo 0/360° van de un borde de la imagen al otro (costura).
- **Islas (proyección de caja):** semilla = el triángulo más alineado con uno de los 6 ejes (±X, ±Y, ±Z); la isla
  crece por aristas (vértices soldados por posición) con los triángulos cuya normal · eje > `TAU` (0,4). Todos los
  triángulos de una isla miran a su eje: proyectados en el plano, no se dan la vuelta. Forro y cara de fuera miran a
  lados contrarios: islas distintas. Una isla que da la vuelta a un hueco (de la cara de fuera al forro por la sisa)
  se pisaría: al crecer, no entra un triángulo que caiga en una celda que ya tiene la isla (rejilla de `CELL` ×
  √área de la pieza, ~1 píxel horneado).
- **Vértices repetidos:** uno por (vértice, isla). Los bordes de las islas se repiten (+43 % de vértices de media, medido);
  ningún triángulo cruza de una isla a otra.
- **Atlas:** cada isla en su caja, por estantes (de más alta a más baja) en un cuadrado; misma escala para todas (en
  metros); `GUTTER_PX` = 10 píxeles de 1024 entre cajas (`PatternBake.PADDING` = 4 a cada lado, más 2). UV en [0, 1].
- **En los `write_glb`:** al principio, `src, tris, uv = uv_atlas.atlas(pos, tris)` y todo lo de cada vértice (posición,
  normal, huesos, pesos, color, formas) se toma con `[src]`.
- **Mapa:** `atlas` apunta `src` con la huella de las posiciones (float32); `mapa.write_map` lo busca con las mismas
  posiciones y repite igual vértices, anclas, pesos, alturas y mínimos. Sin huella apuntada, como antes.
- **Límite sabido:** resolución ~1,1-1,5 mm por píxel (antes ~1 mm, pero compartido); los triángulos repetidos en el
  mismo sitio siguen pisándose (mismo dibujo); quedan solapes de menos de una celda (medido: máx. 0,09 %).

## 5. Prueba (`probar_uv_atlas.py`)

- Cada pieza con UV de los packs: MEDIDA antes (las UV del pack, módulo 1) y después (`atlas` con su malla): solape,
  costuras y vértices. Después: solape ≤ `MAX_OVERLAP` (PROVISIONAL), 0 costuras, UV en [0, 1], triángulos en su sitio.
- Cada `write_glb` con un tubo de dos paredes doble (forro y fuera; dos tubos, como dos zapatos) en una carpeta temporal:
  sin solapes ni costuras; huesos, pesos, color y formas de cada vértice = los de su posición.
- `generar_bikini.write` con `own=()` (`tr.write_glb` + mapa): el `.mapa` tiene los vértices del `.glb`.
- Control negativo: la isla sin mirar si se pisa → falla el solape; sin repetir en `mapa.py` → falla el mapa.

## 6. Juicio visual

Lo juzga el responsable cuando se regeneren los packs (`revision-visual.md`, sección M27c).

## 7. Regenerar packs (aprobado por el responsable el 2026-12-10)

- **Qué:** los 61 packs `godot/packs/claude_*` con UV (todos menos `claude_escudos`, `claude_luces` y `claude_objetos`),
  con sus generadores de `assets_3d_codex/`: `~/.venvs/gamemolde_assets/bin/python generar_<x>.py` desde su carpeta,
  cada uno con `(ulimit -v 4000000; timeout 120 …)` (más tiempo si hace falta, nunca sin límite). Sin `--ref`.
- **Orden en los packs de varios generadores** (el de las fichas del `pack.json`): `armadura_modular` body → chaqueta →
  acero; `bomber` bomber → top → shorts; `mono` corto → largo; `gorra` holgada → `ajustada`. `generar_capucha.py` y
  `claude_traje/generar_chaqueta.py` no se ejecutan solos.
- **Antes:** copia de `godot/packs/claude_*` y sus tamaños en el scratchpad. Si un generador falla, se apunta y se sigue.
- **Después:** `CLAUDE_MAX_BYTES` (`pruebas/godot/probar_packs.gd`) = tamaño nuevo medido de cada pack regenerado; si
  uno crece más del 60 %, se para y se pregunta. Pruebas: `probar_uv_atlas.py`, `probar_own.py`, `probar_packs` y las
  de Godot que cargan packs `claude_*`; control negativo: un límite más bajo → `probar_packs` falla.
