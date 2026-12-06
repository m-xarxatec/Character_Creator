# MP — Mapa del cuerpo: las formas de las prendas, calculadas al ponerlas

> Ficha del 2026-11-28 (nivel: fuerte). Escrita tras leer `main` (`7d0b73a`) y `assets_extra` (`beeaa68`).
> **Visto bueno del responsable y D60 decidida el 2026-11-28** (§10). Límites marcados PROVISIONAL hasta medirlos.
> Cada subpaso dice en qué rama se hace.

## 0. Por qué

Los 50 `.glb` de `assets_3d_codex/` pesan 328,9 MB (el jersey rosa, 12,7 MB). Cada prenda lleva de 100 a 270 copias
de las formas del cuerpo. El generador las saca con una cuenta sencilla: cada vértice de la tela cuelga de unos puntos
de la piel (`sud.nearest_skin`) y se mueve como la mezcla de esos puntos. Si la prenda guarda solo **de qué puntos
cuelga y con qué peso** (el mapa), el núcleo puede rehacer esas formas al ponerla.

Es lo que hacen Daz Studio (proyecta las formas de la figura sobre la ropa y no las guarda), MakeHuman (`.mhclo`: cada
vértice atado a 3 del cuerpo) y Los Sims 4 (un segundo juego de UV que lee mapas de deformación). Y es lo que el núcleo
**ya hace** con las líneas del ojo y la ceja (`EyeMesh._strip_mesh`, AC.6a). El editor no cambia: las formas
calculadas son formas normales y `BodyPiece.follow` les copia los pesos por su nombre, como hoy.

## 1. Objetivo y «Hecho cuando»

Que una prenda que sigue al cuerpo pueda traer, en vez de sus formas, un archivo `.mapa`, y que el núcleo calcule con
él las formas al ponerla, **con el mismo resultado que hoy**.

1. Tamaño (decidido en MP.3.1, para MP.2 y MP.3): se da siempre como MEDIDA (MB antes → después y %), y solo falla si el
   `.glb` nuevo más el `.mapa` pesan lo mismo o más que el `.glb` de hoy. Dato del jersey: 3,01 de 12,66 MB (23,8 %;
   el 25 % de la ficha primera queda solo como dato suyo).
2. Mismo resultado: cada forma calculada queda a ≤ `FORMA_MAX_MM` = 0,1 mm (PROVISIONAL) de la del `.glb` de hoy. Las
   que no se pueden calcular se quedan en el `.glb` como formas propias (§5.3). Horneada con los presets Femenino,
   Masculino y Neutro y con dos cuerpos extremos, la prenda queda a ≤ 0,1 mm de la de hoy.
3. Ponerse el jersey tarda como mucho `FIT_MAX_S` = 1,0 s más que hoy, en el PC con 4 hilos (PROVISIONAL). También la
   primera prenda de la sesión, que incluye la preparación de la caché (§5.5b: 0,64 + 0,21 = 0,85 s).
4. El personaje exportado con el jersey sale igual (≤ 0,1 mm) y pasa `probar_glb --piezas=1`.
5. Un mapa que no casa con el cuerpo o con la pieza (otro número de vértices, otro orden, pesos rotos, archivo cortado)
   se rechaza con un aviso claro: la pieza no se pone y el programa no se cae.
6. Las piezas sin mapa funcionan igual que hoy: pasan todas las pruebas sin ventana.

## 2. Nivel y reparto

| Subpaso | Rama | Qué deja hecho | Nivel | Modelo sugerido |
| --- | --- | --- | --- | --- |
| **MP.0** | `assets_extra` | Medir con el jersey, sin tocar el programa: orden de vértices, normales y si la cuenta da lo mismo | Fuerte | Opus 5.5 high |
| **MP.1a** | `main` | `BodyFit` en el núcleo y su prueba, sin interfaz | Fuerte | Opus 5.5 high |
| **MP.1b** | `main` | Campo `mapa` en `pack.json` y la pieza con mapa en el editor | Medio | Opus 5.5 o Sonnet 5.5 |
| **MP.2** | `assets_extra` (tras integrar `main`) | El generador del jersey escribe el mapa y quita las formas calculables | Medio | Codex u Opus 5.5 |
| **MP.3** | `assets_extra` | El resto de los assets, uno por subpaso (MP.3.1, MP.3.2…) | Simple | El barato |

Fuerte: formato de pack nuevo, mallas con formas, hilos y dos comportamientos de Godot sin comprobar (`GUIA_MODELOS.md` §2).

## 3. Contexto mínimo

- `godot/addons/creador/eye_mesh.gd:160-230` (`_strip_mesh`, `_mixed`, `_mixed_weights`): la misma cuenta con 3 anclas.
  Las formas van en posiciones absolutas.
- `body_derived.gd:133-158` (`_shapes`): solo se crean las formas que mueven la pieza (`MIN_DELTA`).
- `hair_chains.gd:349-365` (`_replace_mesh`): cambiar la malla de una pieza conservando formas, material y 8 pesos.
- `mesh_baker.gd:21-35` (`shape_arrays`: unos 200 ms y 100 MB la primera vez en cada fotograma).
- `glb_exporter.gd:155-200` (`compute`, `_bake_eye`): una tarea de `WorkerThreadPool` por elemento; cada tarea escribe
  en su propio `Dictionary`.
- `pack_library.gd` (`piece_file`, `hide_image`, `_check_piece`): el campo `oculta` es el modelo del campo `mapa`.
- `app/body_view.gd:557-627` (`set_piece`): attach → (aquí, el mapa) → material → `follow` → cadenas.
- `godot/datos/FORMATO.md`: índices del `.glb` (14.517 vértices). El `vertex_count` 13.380 del manifiesto es la malla de
  MakeHuman sin costuras: **no** sirve aquí.
- En `assets_extra`: `claude_sudadera/generar_sudadera.py` (líneas 36-48: lectura y **soldadura** de la piel;
  `nearest_skin`; bucle de `targets`), `claude_bikini/generar_bikini.py` (`write`: altura sobre la normal y `min_move`)
  y `claude_bodysuits/cortes.py` (`build`: el jersey pasa por `bk.write`).

## 4. Archivos

- **MP.0** (`assets_extra`): crear `assets_3d_codex/herramientas/mapa.py` y `assets_3d_codex/herramientas/comparar_mapa.gd`.
  Cambiar `claude_bikini/generar_bikini.py` (`write`, con la opción nueva `--mapa <carpeta>`). Lo que escribe `--mapa`
  va a una carpeta fuera del repo. El `.glb` del pack no cambia.
- **MP.1a** (`main`): crear `godot/addons/creador/body_fit.gd`, `pruebas/godot/probar_mapa_cuerpo.gd` y
  `pruebas/godot/mapa_fixtures.gd`, con sus UID. Cambiar `PLAN.md`.
- **MP.1b** (`main`): cambiar `pack_library.gd`, `app/body_view.gd`, `pruebas/godot/probar_packs.gd` y
  `pruebas/godot/probar_piezas.gd` (4 archivos, previstos). Cambiar `PLAN.md`.
- **MP.2** (`assets_extra`): `generar_bikini.py` (`write`), `cortes.py` (`build`) y la función que escribe la ficha
  de la pieza (`tr.card`). Regenerar `packs/claude_jersey_rosa/`. `comparar_mapa.gd` pasa a usar `BodyFit`.
- **MP.3** (`assets_extra`): el generador de cada asset y su pack.
- **No se tocan:** `GlbExporter`, `MeshBaker`, `CharacterUpdater`, `BodyPiece`, `HairChains`, `StudioView`,
  `ProjectFile`, `blender/`, `godot/datos/`, los packs de `godot/packs/` (siguen con sus formas) y `ruta/` (los cambios
  de documentos del §12 los aplica el responsable).

## 5. Diseño

### 5.1 El archivo `.mapa` (versión 1)

Binario, little-endian. Cabecera de 36 bytes y después los arrays, uno detrás de otro:

| Campo | Tipo | Qué es |
| --- | --- | --- |
| `magic` | 4 bytes | `GMMP` |
| `version` | u16 | 1 |
| `k` | u16 | anclas por vértice, de 1 a 8 (las que sobran: peso 0) |
| `n` | u32 | vértices de la pieza (su superficie 0) |
| `nb` | u32 | vértices del cuerpo (los del `.glb`: hoy 14.517) |
| `flags` | u32 | bit 0: trae `alturas` · bit 1: trae `minimos` |
| `umbral_previo` | f32 | m: la forma no se crea si la mezcla mueve menos (sudadera y maillots: 0,0005) |
| `umbral_final` | f32 | m: ni si, tras altura y mínimos, mueve menos (maillots: 0,0002; sin `minimos`: 0) |
| `huella_media`, `huella_max` | f32, f32 | m: media y máximo de `|p_i − Σ_j w_ij · B[id_ij]|` (§5.2) |
| `ids` | i32 × n·k | fila i: anclas del vértice i, **índices del `.glb` del cuerpo** |
| `pesos` | f32 × n·k | cada fila ≥ 0 y suma 1 |
| `alturas` | f32 × n | m sobre la normal de la piel (solo con el bit 0) |
| `minimos` | f32 × n | m: el vértice no se mueve en una forma que lo mueve menos (solo con el bit 1) |

El tamaño del archivo es exactamente `36 + 8·n·k (+ 4·n por cada bit)`. Si no, el archivo está roto.

### 5.2 La cuenta (la misma que `generar_bikini.write` y `generar_sudadera.main`)

`B` y `S_s`: posiciones del cuerpo en reposo y con la forma `s` (las de `MeshBaker.shape_arrays`). `N_0` y `N_s`: sus
normales (§5.4). `n̂(N) = normalize(Σ_j w_ij · N[id_ij])`. Para cada forma `s` del cuerpo y cada vértice `i` de la pieza:

1. `a_i = Σ_j w_ij · (S_s[id_ij] − B[id_ij])`. Si `max |a_i| < umbral_previo`, la forma no se crea.
2. `Δ_i = a_i + alturas_i · (n̂(N_s) − n̂(N_0))`, si trae alturas.
3. Si `|Δ_i| < minimos_i`, entonces `Δ_i = 0`, si trae mínimos.
4. Si `max |Δ_i| < umbral_final`, la forma no se crea.
5. Forma = `p_i + Δ_i` (posiciones absolutas, como `EyeMesh`), con el nombre de la forma del cuerpo.

**Huella:** `d_i = |p_i − Σ_j w_ij · B[id_ij]|`, con `p_i` la posición de la pieza en reposo. Si el orden de los
vértices de la pieza o del cuerpo cambia, o cambia el cuerpo, la huella no casa. Así se detecta sin comparar hashes
de números con coma entre Python y Godot.

### 5.3 Formas propias y regla de prioridad

Si el `.glb` trae formas, se conservan. Si una se llama como una forma del cuerpo, **manda la del `.glb`** (es una
corrección hecha a mano: la regla de Daz). Así se quedan en el `.glb` las que la cuenta no reproduce: la envolvente
de la coraza, el `hang` del qipao o las afines del casco. `comparar_mapa.gd` dice cuáles son.

### 5.4 Lo que decide MP.0 (dos comportamientos de Godot sin comprobar)

- **A. Normales de las formas generadas.** Hoy los `.glb` de los generadores no traen `NORMAL` en sus formas. Hay que
  medir qué hace Godot con ellas (¿copia las normales de reposo?). `BodyFit` hará lo mismo, para que se vea igual.
- **B. Normales de la piel para la altura (`N_0`, `N_s`).** Los generadores las recalculan sobre la piel **soldada**
  (`sud.vertex_normals`: suma de los productos vectoriales de las caras). Godot trae las de Blender. Se miden las dos
  opciones: (a) las de Godot y (b) recalcularlas como el generador (soldando por posición a 1e-6 m y solo en las caras
  que tocan las anclas). Se elige la más simple que deje 0 formas por encima de `FORMA_MAX_MM`.

### 5.5 MP.0 — medir con el jersey (`assets_extra`)

1. `herramientas/mapa.py`, función `write_map(path, piece_pos, skin_ids, w, alturas=None, minimos=None,
   umbral_previo=0.0, umbral_final=0.0) -> str` (devuelve el sha256). Calcula la huella con `P0` sin soldar.
   **Recibe los índices de la piel soldada** (los `si` de los generadores, `generar_sudadera.py:44-48`) y los pasa al
   `.glb` con `_first` dentro, para que no se pueda olvidar. `nb` es el número de vértices sin soldar.
2. `generar_bikini.write` con `--mapa <carpeta>`: escribe allí `<id>.mapa` (con `si`, `sw`, `hgt`, `min_move` y los
   umbrales 0,0005 y 0,0002) y `<id>_sin_formas.glb`. No cambia nada más.
3. `comparar_mapa.gd -- <pieza.glb> <pieza.mapa>`: carga el cuerpo (`SpeciesData`) y la pieza (`GLTFDocument`), lee el
   mapa, calcula las formas con bucles simples (sin hilos) y las compara con las del `.glb`.
   - Escribe `MEDIDA huella_dif_mm`, `superficies`, `modo_formas` del cuerpo y de la pieza, `normales_forma_grados`
     (A), `formas_mal` con cada opción de B, la lista de formas por encima de `FORMA_MAX_MM`, `solo_glb` y `solo_mapa`
     (con su máximo), `tiempo_s` y los tamaños del `.glb`, del `.glb` sin formas y del `.mapa`.
4. **Hecho cuando:** el informe está escrito. Se sigue a MP.1a si `huella_dif_mm ≤ 0,01` y alguna opción de B deja
   `formas_mal` = 0. Si no, se para (§9). Un vértice cuenta como igual si su movimiento está a ≤ 1 µm de su umbral
   (`minimos` o el corte de 0,2 mm de `write_glb`); el informe dice cuántos (`vertices_filo`).

### 5.5b Resultados de MP.0 y de la prueba de velocidad (2026-11-29)

- **B-b elegida.** Huella 0,000 mm: Godot no cambia el orden de los vértices ni las superficies. Con B-a (normales de
  Godot), 214 formas mal: las normales de las formas del cuerpo no sirven para la altura (hasta 179,8° de la de reposo).
- **Orden de los triángulos:** Godot lo invierte al cargar el glTF, y las normales recalculadas salen al revés. El signo
  se saca comparando con la normal de reposo de Godot (suma de productos escalares < 0 → ×−1).
- **Normales de la forma (A):** a las formas de la pieza sin `NORMAL`, Godot les pone las de reposo. `BodyFit` hace igual.
- **Formas dispersas:** `write_glb` anula el vértice entero (por su componente mayor) si se mueve ≤ 0,2 mm. Comparando
  así, 0 formas mal en el jersey (262) y en el bikini (237); en el filo del umbral, 3 y 4 vértices.
- **`write_map` recibe los índices soldados** y los pasa con `_first`. Sin `_first`, la huella no lo ve y fallan
  260 formas.
- **Tamaños:** jersey 1,72 + 1,29 = 3,01 MB frente a 12,66 (23,8 %); bikini 1,11 + 0,78 = 1,89 frente a 11,30 (16,7 %).
- **Velocidad** (prototipo fuera del repo, `~/gamemolde_mp0/velocidad.gd`; jersey real, 17.871 vértices, 262 formas
  calculadas de 326; mediana de 3 vueltas, idénticas entre sí; 0 formas mal frente a la referencia):

  | | 12 hilos | 4 hilos | Prioridad normal (3 hilos) |
  | --- | --- | --- | --- |
  | `fit_s` | 0,453 | **0,637** | 0,758 |
  | Preparar la pieza | 0,046 | 0,046 | 0,046 |
  | Cálculo (tiempo real) | 0,281 | 0,460 | 0,584 |
  | Montar la malla | 0,125 | 0,130 | 0,127 |
  | CPU sumada: normales / mezcla | 0,87 / 2,53 | 0,47 / 1,32 | 0,47 / 1,28 |

  Caché de sesión: 0,211 s, una vez por malla del cuerpo. Con bucles simples y sin hilos, 27 s. Los 4 hilos son de una
  máquina de 12 núcleos, no de un portátil de 4 (sin medir).
- **Memoria** (`Performance.MEMORY_STATIC`): la malla con 262 formas ocupa 140,2 MB calculada y 140,6 MB cargada del
  `.glb` de hoy. Pico: 196,6 MB con el mapa (los 56,4 MB temporales se liberan al terminar) frente a 270,5 MB al cargar
  el `.glb`. VRAM sin medir.

### 5.6 MP.1a — `BodyFit` (`main`)

```gdscript
class_name BodyFit
extends RefCounted
## Paso MP.1a: las formas de una pieza, calculadas al ponerla desde su mapa (ruta/pasos/mp_mapa_cuerpo.md §5.1).
const MAGIC := "GMMP"
const VERSION := 1
const HEADER_BYTES := 36
const MAX_ANCHORS := 8
const SUM_TOL := 0.0001       # suma de los pesos de cada vértice
const PRINT_TOL := 0.00001    # m: huella leída frente a la medida  PROVISIONAL
const WELD := 0.000001        # m: la soldadura de los generadores (B-b, §5.5b)
static var max_threads := -1  # hilos de fit (-1: todos); la prueba de tiempo usa 4

## {"error": "", "k", "ids", "pesos", "alturas", "minimos" (vacíos si no los trae), "vertices", "vertices_cuerpo",
##  "umbral_previo", "umbral_final", "huella": Vector2(media, máx)}, o {"error": "motivo"}.
static func read(path: String) -> Dictionary
## "" o el motivo: vértices de la pieza y del cuerpo, una sola superficie, ids en rango, pesos ≥ 0 que suman 1,
## números finitos y huella (PRINT_TOL).
static func check(map: Dictionary, piece: ArrayMesh, body: ArrayMesh) -> String
## "" o el motivo. Cambia piece.mesh por una con las formas propias y las calculadas. Si falla, la pieza no cambia.
static func fit(piece: MeshInstance3D, body: MeshInstance3D, map: Dictionary) -> String
static func fit_file(piece: MeshInstance3D, body: MeshInstance3D, path: String) -> String   # read + fit
```

**Algoritmo de `fit`:**

1. `check`. Además, `piece.transform` debe ser la identidad (como en `HairChains` §5.1). Si no, error.
2. Arrays, formas propias (nombres y arrays), `blend_shape_mode` y material de la pieza.
3. **Caché de sesión, ligada a la malla del cuerpo** (`body.mesh`): otra especie u otro cuerpo, otra caché (la humana
   no es la única especie). Se hace una vez por malla: formas del cuerpo (`MeshBaker.shape_arrays`), soldadura
   (`WELD`), caras soldadas y sus listas por vértice, normales de reposo soldadas con el signo de Godot (§5.5b) y, por
   forma, qué vértices soldados mueve. **Por pieza:** anclas con peso > 0 en listas compactas, la lista inversa (ancla
   → vértices de la pieza), los vértices de las caras de cada ancla y `n̂(N_0)` de cada vértice.
4. Por cada forma del cuerpo, una tarea de `WorkerThreadPool.add_group_task(…, max_threads, true)`. Alta prioridad,
   porque con la normal Godot usa como mucho el 30 % de los hilos (3 de 12; §5.5b). Cada tarea escribe en su propio
   `Dictionary` (como `_bake_eye`), nunca en un `Array` compartido.
   - Se salta la forma si no mueve ningún vértice de las caras de las anclas.
   - Si no, recalcula la normal (B-b) solo en las anclas con alguna cara que se mueve, y aplica §5.2 solo a los vértices
     de la pieza que cuelgan de ellas. El resto queda en reposo.
   - Normales de la forma: las de reposo de la pieza (A, §5.5b).
5. Formas propias primero (en su orden), luego las calculadas en el orden del cuerpo, sin las que ya están entre las
   propias (§5.3).
6. Malla nueva como `HairChains._replace_mesh`: mismo modo, mismos arrays, material, nombre y flag de 8 pesos.

Cada decisión, en una frase:

- **Archivo aparte y no dentro del `.glb`:** se lee igual en GDScript y en Python, y no depende de cómo trate Godot un
  atributo desconocido (sin comprobar; D60).
- **`i32` y `f32`:** `PackedByteArray.to_int32_array()` y `to_float32_array()` los leen sin bucles.
- **Sin caché en disco:** en memoria, Godot guarda las formas enteras (no dispersas). Guardarlas en `user://`
  ocuparía decenas de MB por prenda. Primero se mide el tiempo. Plan B en §9.
- **Los pesos de hueso siguen en el `.glb`:** los decide el generador (rígidos, entrepierna…). El mapa solo da formas.

### 5.7 MP.1b — en el pack y en el editor (`main`)

- `pack.json`: campo opcional `"mapa": {"archivo": "<pieza>.mapa", "sha256": "…"}`, comprobado en `_check_piece`
  como `oculta`. Se rechaza el pack si la pieza tiene `mapa` y no `sigue_al_cuerpo`, o si tiene `mapa` y `corte`.
- `PackLibrary.map_file(pack_id, piece_id) -> String`: la ruta, o "" si no tiene mapa, si falta o si el sha256 no
  coincide (como `piece_file`).
- `body_view.set_piece`, en la rama de `BodyPiece.attach`:

```gdscript
		mesh = BodyPiece.attach(library.load_piece(pack_id, piece_id), species.skeleton)
		if mesh != null and card.has("mapa"):  # paso MP.1b: formas calculadas desde el mapa
			var error := BodyFit.fit_file(mesh, species.mesh, library.map_file(pack_id, piece_id))
			if error != "":
				push_warning("pieza %s: %s" % [key, error])
				BodyPiece.detach(mesh)
				mesh = null
```

### 5.8 MP.2 y MP.3 — los generadores (`assets_extra`)

- `write` escribe `<id>.mapa` en el pack y deja en el `.glb` solo las formas propias. Son las que `comparar_mapa.gd`
  marcó por encima de `FORMA_MAX_MM`; cada generador las lista en una constante `FORMAS_PROPIAS`.
- La ficha de la pieza lleva `mapa` con su sha256.
- Antes de regenerar, se guarda una copia del `.glb` viejo fuera del repo.
  `comparar_mapa.gd -- <viejo.glb> <nuevo.glb> <nuevo.mapa>` compara, con `BodyFit`, cada forma vieja con la calculada
  y hornea los 5 cuerpos del criterio 2.
- MP.3: un asset por subpaso, empezando por los que más pesan. Si una familia usa otra cuenta (`kigurumi.write`, la del
  EVA, la coraza…), se expresa con `k`, `alturas` y `minimos`. Si no se puede, sus formas se quedan como propias.
  Al terminar, se actualizan la receta (pasos 2 y 4) y la tabla de peso de `plan_assets.md`.

## 6. Prueba

**MP.1a: `pruebas/godot/probar_mapa_cuerpo.gd`.**
Uso: `(ulimit -v 4000000; timeout 300 godot --headless --path godot -s ../pruebas/godot/probar_mapa_cuerpo.gd)`
(lee `datos/`: A6; en Windows, sin `ulimit`). `mapa_fixtures.gd` crea piezas sintéticas desde el cuerpo (deterministas,
con semilla) y escribe sus mapas:

- **Parche:** vértices del torso a 2,5 mm por la normal, `k` = 1, con alturas.
- **Tela:** 3.000 puntos en triángulos del torso con mezcla baricéntrica (`k` = 3, rellenado hasta 8 con peso 0),
  separados de 0 a 5 cm, sin alturas, `umbral_previo` 0,0005.
- **Tela con mínimos:** la tela con `minimos` = 0,001 en la mitad de los vértices.

Comprobaciones:

1. **Referencia:** la prueba calcula §5.2 con bucles simples sobre **todas** las formas (sin hilos, sin saltos). Si
   `BodyFit` creó una forma, está a ≤ `EXACTA_MAX_M` = 1e-6 (PROVISIONAL) de la referencia. Si no la creó, la
   referencia queda bajo su umbral. Escribe `MEDIDA formas_creadas`.
2. **Prioridad:** una forma propia con el nombre de una del cuerpo sale tal cual.
3. **Rechazos:** `nb` distinto, `n` distinto, dos vértices intercambiados (huella), pesos que suman 0,9, un id fuera de
   rango, un NaN, archivo cortado, versión 2, `k` = 0 y `k` = 9. Cada uno da error y la pieza no cambia.
4. **Determinista:** dos `fit` seguidos dan lo mismo.
5. **Tiempo**, con `BodyFit.max_threads` = 4: tela de 20.000 vértices con `k` = 8. Escribe siempre `MEDIDA fit_s` y la
   primera, con la caché de sesión (`MEDIDA fit_primera_s`), y falla solo por encima de 2 × `FIT_MAX_S` (PROVISIONAL;
   decidido en MP.1b: la tela sintética, más pesada que el jersey, midió 0,86–0,88 y 0,92–0,97 s). `FIT_MAX_S` = 1 s
   sigue siendo el criterio con prendas reales (el jersey con 4 hilos), que se mide en MP.2. `MEDIDA memoria_mb`: los temporales se liberan
   al terminar.
6. **Seguir al cuerpo:** con `follow` y el preset Femenino, la pieza horneada (`MeshBaker.bake`) está a ≤ 0,1 mm de la
   referencia horneada.

Que detecta el fallo: (a) usar solo la primera ancla, y falla la 1 con la tela; (b) quitar la prioridad, y falla la 2;
(c) no llamar a `check` en `fit`, y falla la 3; (d) cambiar el signo de la altura, y falla la 1 con el parche; (e) quitar
la corrección del orden de los triángulos, y falla la 1 con el parche (en el jersey real, 236 formas mal).

**MP.1b:** `probar_packs` (campo válido, sha256 malo, `mapa` sin `sigue_al_cuerpo`, `mapa` con `corte`) y
`probar_piezas` (poner una pieza con mapa; sigue a Género y a Peso; exportar y `probar_glb --piezas=1`). El pack de
prueba lo escribe la prueba en `user://`. El `.glb` se escribe con `GLTFDocument`, se vuelve a leer y el mapa se calcula
sobre lo leído. Así no depende del orden al escribir (el de Python lo comprueba MP.0). Que detecta el fallo: quitar la
llamada a `fit_file`, y la pieza no sigue a Género.

**MP.2 y MP.3:** `comparar_mapa.gd` en `RESULTADO: TODO BIEN`: 0 formas por encima de `FORMA_MAX_MM` salvo las
propias, 5 cuerpos horneados a ≤ 0,1 mm (decidido en MP.3.1: la pieza se hornea con las formas calculadas guardadas como
`write_glb`, que anula el vértice entero si su componente mayor es ≤ 0,2 mm; la diferencia exacta, con las formas de
`BodyFit`, se da siempre como MEDIDA y solo falla por encima de 1 mm, PROVISIONAL: el `.glb` viejo es el menos exacto,
y en el arnés, sin `min_move`, sus cortes sumaban 0,38 mm con Femenino). **Filo** (regla del responsable para todo MP.3): un vértice
está en el filo si, en alguna forma, su movimiento (o su componente mayor, para el corte de `write_glb`) está a ≤ 1 µm
de un umbral (`minimos` o el corte de 0,2 mm). Esos vértices quedan fuera del ≤ 0,1 mm, en las formas y en los 5
cuerpos; su diferencia se da como MEDIDA aparte y solo falla por encima de 1 mm (PROVISIONAL). Con más del 0,5 % de los
vértices de la pieza en el filo (PROVISIONAL; decidido en MP.3.3, antes 20 vértices), se para y se avisa al responsable. El corte es el del `write_glb` de cada asset (`comparar_mapa --corte=`; 0,2 mm en `generar_traje`, 0,01 mm en `generar_sudadera`, MP.3.4) y el tamaño de §1.1 (MEDIDA siempre; falla solo si el `.glb` nuevo más el `.mapa` no pesan menos que el viejo). Que detecta el fallo: quitar
`_first` en `write_map`, y fallan las formas (MP.0: 260). La huella no lo ve: se calcula con los mismos índices.

## 7. Trampas conocidas

- **Índices soldados:** `sud` suelda la piel por posición (`np.unique` a 1e-6 m). Los `si` de los generadores no son
  índices del `.glb`. En el mapa van `_first[si]`: lo hace `write_map`, que recibe los `si`. Un mapa mal hecho no lo
  detecta la huella (se calcula con los mismos índices), sino `comparar_mapa`, porque fallan las formas.
- **Qué detecta la huella:** lo que cambie **después** de crear el mapa: el orden de los vértices, el cuerpo en reposo
  o la pieza.
- **Tareas de baja prioridad:** `add_group_task` sin `high_priority` usa como mucho el 30 % de los hilos
  (`low_priority_thread_ratio`).
- **Caché de sesión:** va ligada a la malla del cuerpo. Con otra especie u otro cuerpo, se rehace.
- **14.517 y no 13.380:** `nb` es el número de vértices del `.glb` del cuerpo, no el `vertex_count` del manifiesto.
- **Si cambia el cuerpo** (otra topología o el reposo regenerado), todos los mapas quedan viejos: la huella lo detecta
  y la pieza se rechaza. Se regeneran con los generadores (segundos). Si solo cambian las formas, el mapa sigue
  valiendo, y las prendas las recogen solas.
- **Memoria:** el mapa adelgaza el archivo, no la RAM ni la VRAM. Godot guarda cada forma entera. Los umbrales cuentan:
  una forma de menos es memoria de menos. Medido (§5.5b): el jersey ocupa 140,2 MB de RAM calculado y 140,6 MB cargado
  del `.glb`; los 56,4 MB temporales del cálculo se liberan al terminar.
- **Hilos:** nada de escribir en un `Array` compartido desde las tareas (un `Dictionary` por tarea, como `_bake_eye`).
- **Orden en `set_piece`:** `attach` → `fit` → material → `follow` → `HairChains.build`. Las cadenas rehacen la malla
  y necesitan las formas ya puestas.
- **Una pieza con mapa y sin formas propias, abierta por una versión vieja del programa,** carga sin formas (no sigue
  a los deslizadores). Hoy programa y packs viajan juntos. Para packs de la comunidad, más adelante, subir la versión
  del formato.
- **Mapa sin superficie 0 única:** si el generador escribe varias primitivas, se rechaza. Una pieza = una superficie.

## 8. Juicio visual (solo MP.2)

Dar al responsable los dos packs del jersey (el viejo con id `claude_jersey_rosa_viejo` y el nuevo) para instalarlos en
`user://packs` (en Windows, `%APPDATA%/Godot/app_userdata/GameMolde/packs/`) y el comando para abrir el editor. Pregunta,
sin describir nada: **«¿Ves alguna diferencia entre el jersey viejo y el nuevo al mover Género, Peso, Músculo, Pecho,
Cintura y Altura, y con Caminar y Atacar?»**

## 9. Si te atascas

- **La huella falla en MP.0:** mirar `piece.transform`, el número de superficies y las 10 primeras posiciones (Python
  frente a Godot). Si Godot cambia el orden, plan B: emparejar por posición al cargar (rejilla de 0,01 mm, solo en
  memoria) y anotarlo en el registro.
- **Muchas formas mal por la altura:** probar B-b (§5.4). Si tampoco, las de esa familia se quedan como propias y se
  avisa al responsable.
- **`fit_s` por encima del límite:** (1) más hilos o menos trabajo por forma; (2) medir el tamaño en disco de la malla
  calculada (`ResourceSaver`, `.res`) y, si es razonable, caché en `user://cache/mapa/` con clave = sha256 del `.glb` +
  sha256 del `.mapa` + sha256 de `cuerpo.glb` del manifiesto + `BodyFit.VERSION`. Proponerlo antes de hacerlo.

## 10. Decisión para el responsable (D60, antes de MP.0)

- **P1 — Dónde va el mapa:** a) archivo aparte `<pieza>.mapa`, con su sha256 en `pack.json` (recomendado) · b) dentro
  del `.glb`.
- **P2 — `*.mapa` en Git LFS** (una línea en `.gitattributes`, como `*.glb`). Recomendado: sí. Si no, cada mapa
  regenerado (de 1 a 2 MB) se queda para siempre en el historial normal de git.

## 11. Lo que abre (a `GameMolde listado de tareas.md`; no se hace aquí)

- **Ajuste automático de ropa importada** (13.3) y la camiseta del Taller: que el núcleo calcule el mapa solo (piel
  más cercana, con máscaras por hueso). Así cualquier prenda seguiría al cuerpo, como el ajuste automático de VRoid 2.0.
- **Pelo y ropa de MakeHuman y OverScore** (`godot/packs/`, unos 45 MB) con mapa, sacado de sus `.mhclo` en Blender.
- **Holgura por vértice:** la ropa suelta no debe copiar cada bulto de la piel (Los Sims 4 guardan una deformación
  para lo ceñido y otra para lo holgado).
- **Android:** calcular solo las formas de los deslizadores que se muestran (ligado a 9.2c).

## 12. Cambios de documentos (los aplica el responsable)

- `PLAN.md`, fase nueva:
  - [ ] MP.0 (fuerte, `assets_extra`) Medir con el jersey: orden de vértices, normales y la cuenta.
  - [ ] MP.1a (fuerte, `main`) `BodyFit` en el núcleo, sin interfaz.
  - [ ] MP.1b (medio, `main`) Campo `mapa` en `pack.json` y en el editor.
  - [ ] MP.2 (medio, `assets_extra`) El jersey con mapa.
  - [ ] MP.3 (simple, `assets_extra`) El resto de los assets, uno a uno.
- `ruta/ARQUITECTURA.md` §6, punto «Ropa»: «el `.glb` trae formas con los nombres del cuerpo **o** un mapa (`mapa` en la
  ficha, paso MP) con el que el núcleo las calcula al ponerla. Si trae las dos, la del `.glb` manda por nombre.»
- `ruta/DECISIONES.md`: fila D60 con lo que se decida en el §10.
