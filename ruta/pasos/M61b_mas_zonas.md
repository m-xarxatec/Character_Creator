# M61b — Más de 8 zonas por pieza (estudio, sin código)

> Ficha del 2026-12-11 (nivel: fuerte). Solo estudio: no se ha cambiado nada. **Decide el usuario** (cambia malla o formato).
> Hecho cuando: el usuario elige una opción (§4) y, con ella, se parte en sub-tareas M61b1… con su ficha.
>
> **Decisión del usuario (2026-12-11):** opción **B directamente** (sin la A): mapa de zonas en **textura** (id de zona
> por píxel), coherente con M56b. Máximo **32 zonas** (`# PROVISIONAL`). Los packs de hoy siguen igual: sin mapa manda el
> color por vértice (r + 2g + 4b) y su `.glb` sale idéntico (sha256). En el `.glb` de una pieza con mapa, las zonas
> opacas van horneadas en texturas (como `PatternBake`) y las transparentes (cristal) siguen como superficie aparte
> (BLEND). Deja preparada M61c (pintar zonas), sin hacerla. Cambio de formato aprobado: **solo** un mapa opcional por
> pieza en el pack; cualquier otro (manifiesto, `.gmolde`, versión de pack) se propone antes.

## 1. Cómo funcionan hoy las zonas (leído el 2026-12-11)

- **Dónde viven:** en el color por vértice `COLOR_0`. Zona = `round(r) + 2·round(g) + 4·round(b)` (0 a 7, 3 bits; alfa = 1).
  Los generadores de `assets_3d_codex/` la pintan con bordes nítidos (zona por vértice, no por píxel).
- **`pack.json`:** `"zonas": [{"codigo": [r,g,b], "nombre", "material", "color"}]` (1 a 8, sin repetir; `PackLibrary._check_zones`,
  `zone_code`). 63 de los 67 `pack.json` las declaran; la mayor tiene 7 zonas (ninguna llega a 8). Reparto: 1 zona 27,
  2 → 12, 3 → 22, 4 → 15, 5 → 14, 6 → 5, 7 → 2.
- **Shader** (`godot/addons/creador/piece_shader.gd`): `ZONES := 8`; `zone_of(COLOR)`; 13 arrays `zone_*[8]` (color, brillo, metal,
  borde, alfa, emisión, suavidad, pelaje, textura…). El 8 está también en `pattern_bake.gd` y `material_editor.gd`
  (bucles `PieceShader.ZONES`).
- **Guardado:** `.gmolde` guarda por pieza `"zonas"` (material y color por código; `project_file.gd` `PIECE_FIELDS`).
- **Exportar `.glb`:** `ZoneExport.split` parte la malla horneada en **una superficie por zona** (la de su primer vértice) con un
  `StandardMaterial3D` por zona; el color por vértice no viaja. `PatternBake` hornea la trama de M27 en una textura con las UV
  (hay precedente de «pintar en textura para el `.glb`»).
- **UV:** M27c dejó las UV sin solapes en los `write_glb` de los packs `claude_*` (medido por `probar_uv_atlas.py`).
- **Otros usos del canal:** el cuerpo usa `COLOR` r/a para «prenda»; el peinado usa `UV2` (M22); M56b (Taller) ya pinta sus
  zonas en una textura, sin tocar la malla.
- **Archivos que dependen del límite de 8:** `piece_shader.gd`, `zone_export.gd` (`codes`), `pattern_bake.gd`, `pack_library.gd`
  (`_check_zones`), `body_view.gd` (~1214), `material_editor.gd`, `project_file.gd`, pruebas `probar_exportar_zonas`,
  `probar_materiales_piel`, `probar_texturas_ropa`, y los 57 generadores que escriben `COLOR_0`.

## 2. Opciones

| | A. Más bits en el vértice | B. Mapa de zonas en textura (id por píxel) | C. Partir la malla |
| --- | --- | --- | --- |
| Idea | Alfa del color por vértice = 4.º bit (16 zonas); o id en `CUSTOM0`/`UV2` (hasta 256) | Textura R8 en el espacio UV: cada texel = id de zona (muestreo `nearest`). Shader: `id = mapa ? texel : código del vértice` | Una malla/superficie por zona, desde el generador |
| Límite | 16 (alfa) o 256 (CUSTOM0, pero UV2 lo usa el peinado) | 256 (tamaños de arrays del shader: 32 o 64 bastan) | Sin límite, pero cada zona es otra pasada de dibujo y de contorno |
| Bordes | Por vértice (nítidos solo si la malla está cortada) | Por píxel: bordes limpios y libres de la malla | Nítidos |
| Formato | `pack.json` `codigo` de 3 a 4 bits; `.gmolde` igual (aditivo) | `pack.json` opcional `"mapa_zonas": "ruta.png"`; `.gmolde` guarda el mapa solo si lo editó el usuario (aditivo) | Cambia las mallas de todos los packs |
| Packs de hoy | Siguen igual (alfa 1 = bit 0 sin tocar si se codifica «alfa < 1 = +8», ojo con piezas transparentes) | Siguen igual: sin mapa, manda el vértice | Hay que regenerar los 57 generadores |
| `.glb` | `split` igual (más superficies); sin cambio de formato | Con mapa no se puede partir por triángulo: se **hornea** (albedo, rugosidad/metal, emisión) en texturas con las UV, como `PatternBake`; sin mapa, `split` como hoy | Más superficies y materiales (peor para motores) |
| Coste | Pequeño (1–2 días): `zone_of`, `codes`, validación | Medio-grande: shader, horneado de PBR por zona, mapa en pack y `.gmolde`, pruebas | Grande y rompe packs aprobados |
| Deja listo M61c | Poco: el usuario no puede pintar por vértice sin editar la malla | **Sí:** pintar = editar la textura (como M56b) | No |
| Riesgos | Sigue atado a la malla; alfa ya significa transparencia | Hace falta UV únicas sin solapes (M27c las dio en `claude_*`; las piezas importadas y las del cuerpo, por medir); espejos de UV; filtrado en bordes (`nearest`, sin mipmaps) | Bordes cortados duros, doble de vértices |

## 3. Recomendación

**Dos pasos, en este orden (objetivo PC gama alta: pintar zonas en textura, como los creadores de personajes; Android recortará):**

1. **M61b1 (barato, aditivo):** subir el límite de 8 a 16 con el 4.º bit **en un canal que no choque** (no el alfa de
   transparencia: medir si `CUSTOM0` o el propio alfa sirven en Godot 4.7 Forward+ y Mobile) y generalizar `ZONES` en shader,
   `pattern_bake` y editor. Sirve ya a los packs, no cambia ningún `.glb` actual.
2. **M61b2 (la buena):** **mapa de zonas en textura (B)**, de 32 zonas para empezar, con el vértice como respaldo y el
   horneado de PBR al exportar. Es lo que M61c necesita (pintar = editar el mapa) y coincide con M56b.

Descarta C (rompe lo aprobado). Si solo se quiere «más zonas» sin pintar, basta el paso 1.

## 4. Lo que debe decidir el usuario (una frase cada una)

- ¿Solo subir a 16 por vértice (rápido), o ir al mapa en textura (B) pensando en pintar zonas (M61c)?
- ¿Cuántas zonas como máximo? (propuesta: 32; PROVISIONAL)
- ¿Aceptas que, con mapa, el `.glb` lleve las zonas horneadas en texturas y no una superficie por zona?

## 5. Medidas (2026-12-11, antes de tocar código)

Solape de UV (como `probar_uv_atlas.overlap`: % de píxeles pintados por dos triángulos o más, UV módulo 1), en todas
las mallas de `godot/packs/` y en el cuerpo:

| Grupo | Primitivas | Solape | Notas |
| --- | --- | --- | --- |
| `claude_*` | 97 (9 sin UV) | media 0,01 %, máx. 0,11 % | sin UV: 3 escudos, 3 luces, 3 objetos (no podrán llevar mapa) |
| cuerpo (`humana/cuerpo.glb`) | 1 | 0 % | UV únicas |
| `base` (medias, pelo) | 2 | 0 % | |
| `makehuman` | 35 | media 44 %, 18 por encima del 10 % | sin color por vértice (sin zonas hoy) |
| `overscore` | 6 | 100 % | idem |
| `quaternius` | 5 | media 67 % | idem |

- **Canal:** el mapa usa `TEXCOORD_0` (UV). Medido con `GLTFDocument` en `vestido_mangas_4.glb`: 34 214 vértices y las
  mismas UV que el archivo (sin voltear). El color por vértice deja de hacer falta para las piezas con mapa.
- **Tamaño** (70 piezas `claude_*` con zonas, rasterizadas a 1024² con sus zonas de hoy, PNG zlib 9 sin filtro): mapa
  R8 media 8,5 KB (máx. 23 KB); albedo horneado media 13 KB (máx. 31 KB); ORM igual. Despreciable frente al `.glb`.
- **Shader con 32:** 13 arrays de 32 floats + 1 de 32 vec3 ≈ 2,1 KB de uniforms por material (el mínimo garantizado
  de un bloque es 16 KB); una lectura de textura más (`texelFetch`/`textureLod`, `nearest`) por píxel y por vértice.

**Conclusión:** la recomendación B se mantiene. Las piezas `claude_*` y el cuerpo tienen UV únicas; las de terceros no
(y hoy no tienen zonas): no llevarán mapa salvo que se les rehagan las UV (decisión de M61c, no ahora).

## 6. Sub-tareas

| Sub-tarea | Qué | Formato |
| --- | --- | --- |
| **M61b1** | Núcleo: el shader de pieza y el contorno leen la zona de un mapa (R8, id por píxel) si la pieza lo tiene; `ZONES` 8 → 32 | ninguno |
| M61b2 | Exportar con mapa: zonas opacas horneadas (albedo, ORM, emisión) en una superficie; cada zona transparente, su superficie BLEND (triángulos por la zona de su centro) | ninguno (`.glb` de hoy idéntico) |
| M61b3 | Pack: `"mapa_zonas": {"archivo", "sha256"}` opcional por pieza (aprobado) y zonas 8–31 en `pack.json`; editor de zonas con más de 8 | `.gmolde` (`zonas`: hasta 32 y códigos 8–31): aprobado el 2026-12-11 (aditivo) |

### M61b1 — diseño

- `piece_shader.gd`: `ZONES := 32` (`# PROVISIONAL`); arrays `[32]`; `uniform bool has_zone_map` y
  `uniform sampler2D zone_map` (`filter_nearest`, `repeat_disable`); `zone_of(COLOR, UV)`: con mapa, `round(r·255)`
  (máx. 31); sin él, como hoy. `set_zone_map(mesh, texture)` (null = sin mapa): material, pasadas extra y contorno.
  `copy_params` copia el mapa; `sync_glass` lo pasa al contorno.
- `outline.gdshader`: la misma cuenta para `glass_zones` (sin contorno en el cristal también con mapa).
- `body_material.gd`: `KEEP_ON_SWITCH` + `has_zone_map`, `zone_map` (el mapa no se pierde al cambiar de estilo).
- Prueba nueva `pruebas/godot/probar_mapa_zonas.gd` (con ventana): un cuadrado con zonas por vértice (0 y 5) y un mapa
  con 20, 9 y 31; colores exactos (unlit) por píxel con y sin mapa; el cristal (zona 9) transparente; el mapa sigue al
  cambiar de estilo y está en el contorno y el cristal.
- `.glb` de hoy idéntico: sha256 del `.glb` y del `.tres` exportados (casco con cristal, neón, metal, peluche y trama;
  falda con trama; pelo sin zonas) antes y después.
- `pruebas/bateria.sh`: la prueba nueva, en la lista de las que van con ventana.
- Hecho (2026-12-11): `.glb` idéntico (sha256 `07129169…` antes y después). El `.tres` cambia solo en el texto del
  contorno (uniform nuevo, apagado en el cuerpo), como pasó con `has_zones` en M19.
- No se toca: `zone_export.gd`, `pattern_bake.gd` (M61b2), `pack_library.gd`, `project_file.gd` (M61b3). Ninguna pieza
  de la app tiene mapa hasta M61b3, así que nada se ve distinto.

### M61b2 — diseño (2026-12-11, nivel: fuerte)

- Archivo nuevo `godot/addons/creador/zone_map_bake.gd` (`ZoneMapBake`), la exportación de una pieza con mapa:
  - `read(material, base)` (hilo principal): `{}` sin mapa; con mapa, `{"map": Image R8, "zones", "pattern", "base"}`.
  - `split(exported, entry)` (en `after_bake`, como `ZoneExport.split`): cada triángulo, por la zona del mapa en el
    centro de sus UV. Una superficie opaca `<pieza>_mapa` con todas las zonas opacas y una `<pieza>_zonaN` (BLEND,
    `ZoneExport.material`, con la textura de la pieza) por zona transparente. Sin color por vértice.
  - `bake(arrays, entry)` (hilo): tres imágenes del tamaño de la textura de la pieza (o del mapa si no tiene):
    albedo = color de la zona × textura × tono de la trama (M27, en lineal; en el archivo sRGB; alfa de la textura);
    ORM (G rugosidad, B metal, lineal, la misma cuenta que `ZoneExport.material`); emisión = color de la zona ×
    emisión / emisión máxima (el máximo, en `emission_energy_multiplier`: `KHR_materials_emissive_strength`, verificado).
  - `dress(exported, entry)` (en `finish`): pone las imágenes en el material opaco. Recorte (M60c): si la textura de
    la pieza tiene alfa, la superficie opaca va `ALPHA_SCISSOR` (MASK 0,5); el cristal, BLEND.
- `zone_export.gd`: `read` también con `has_zone_map`; `zone_at(map, uv)` (id del mapa, como el shader: `nearest`,
  borde fijo, máx. 31); `roughness(zone)` sacada de `material` (misma cuenta).
- `pattern_bake.gd`: `tones(arrays, pattern, w, h, map)`: con mapa, la zona de cada píxel sale del mapa, no del vértice.
- `glb_exporter.gd`: las piezas con mapa van a `job["zone_maps"]` (no a `zones` ni a `patterns`): `start` →
  `after_bake` (arrays y `split`) → `compute` (`bake`) → `finish` (`dress`, antes de M36 y M40).
- Prueba nueva `pruebas/godot/probar_exportar_mapa_zonas.gd` (sin ventana): el casco con un mapa hecho en la prueba
  (franjas de u: 20 neón con trama, 9 cristal, 31 metal); relee el `.glb`: superficies `_mapa` y `_zona9` (BLEND),
  mismos triángulos, cristal solo en su franja, colores/ORM/emisión del albedo horneado por franja, trama en la 20;
  con textura con alfa, `_mapa` MASK 0,5 y cristal BLEND.
- `.glb` sin mapa idéntico: sha256 antes y después (`07129169…` y, con textura con alfa, `4739f709…`).
- No se toca: `piece_shader.gd`, `pack_library.gd`, `project_file.gd` ni formatos (M61b3).
- Aproximaciones: el cristal va por triángulo (centro), no por píxel; el cristal no lleva la trama (M27); la emisión
  usa el color de la zona (como hoy). El tamaño de las imágenes sin textura propia es el del mapa (M61b3 lo fija).

### Decisiones del usuario para M61b3 (2026-12-11)

- El `.gmolde` admite hasta 32 zonas, con código entero 0–31 (aditivo: los proyectos antiguos se abren igual).
- El `"codigo"` de zona del `pack.json` admite 8–31.

### M61b3 — diseño (fecha 2026-12-12, nivel: fuerte)

Comprobado antes: nada de M61b3 está hecho (ni `mapa_zonas` en el código ni códigos > 7 en packs o proyecto). El editor
de zonas (`pieces_panel.gd` `show_zones`/`_zone_row`) y `main.gd` `edit_zone_material` no suponen 8: listan las claves de
`view.zones_of`. `material_editor.gd` solo pinta su bola de muestra (no lista zonas). La exportación ya recoge el mapa
del material (M61b2): basta con que la pieza puesta lo tenga. Dos subpasos de 2 archivos de código cada uno.

**Formato** (sin subir `VERSION` de pack ni de proyecto: todo es aditivo y opcional, aprobado el 2026-12-11).

- `pack.json`, por pieza: `"mapa_zonas": {"archivo": "casco_zonas.png", "sha256": "…"}` (opcional). `"codigo"` de zona:
  `[r, g, b]` de 0/1 como hoy (0–7) **o** un entero 0–31. Ejemplo:
  `"zonas": [{"codigo": [0,0,0], "nombre": "Carcasa"}, {"codigo": 12, "nombre": "Visera", "material": "cristal"}],`
  `"mapa_zonas": {"archivo": "casco_zonas.png", "sha256": "ab12…"}`.
- `.gmolde`, por pieza: `"zonas"` de 1 a 32; `"codigo"`, `[r, g, b]` (los de hoy) o entero 0–31. Al guardar, las zonas
  0–7 siguen saliendo `[r, g, b]` y solo las 8–31 como entero: el texto de los proyectos de hoy no cambia.
- Lectura de un código (los dos archivos, `PackLibrary.zone_code`): un array de 3 → `r + 2g + 4b`; un número entero
  (JSON lo da como float: `12.0`) → `int`. Un programa antiguo con un pack de códigos enteros lo rechaza con su motivo;
  con un `.gmolde` nuevo, quita las `zonas` de esa pieza con aviso (como cualquier `zonas` mal escrito).

**M61b3a — núcleo (formato).** Archivos: `godot/addons/creador/pack_library.gd`, `godot/addons/creador/project_file.gd`.

- `pack_library.gd`:
  - `static func zone_code(code: Variant) -> int` (antes `bits: Array`; mismo resultado con arrays).
  - `_check_zones`: de 1 a `PieceShader.ZONES` (32) zonas; código `[0/1 ×3]` o entero 0–31; repetidos como hoy
    (también entre las dos formas: `[0,0,1]` y `4`). Una zona 8–31 sin `mapa_zonas` → pack rechazado («la zona 12
    necesita «mapa_zonas»»).
  - `static func _check_zone_map(card, folder, id) -> String` (en `scan`, barato: no abre el PNG): objeto con
    `archivo` y `sha256` texto, el archivo existe, la pieza declara `zonas`; no vale con `corte`, `derivada` ni
    `generador` (no tienen malla propia o sus UV no son las del mapa).
  - `func zone_map(pack_id, piece_id) -> Dictionary` → `{"imagen": Image R8 o null, "error": ""}` (sin mapa: null y
    ""). Al ponerla (como `oculta` y `mapa`): sha256, PNG que se lee, lados de 1 a `ZONE_MAP_MAX := 2048`
    (`# PROVISIONAL`: también fija el tamaño del horneado sin textura de M61b2), `convert(FORMAT_R8)` (PNG gris L8/LA8
    o color: manda el rojo; antes de usarlo, script de 10 líneas que mida L8, LA8, RGB8 y RGBA8 → R8, señal §3.3), y
    cada id del mapa ≤ 31 y declarado en `zonas` (la 0 siempre vale: body_view la crea). Un fallo da el motivo.
- `project_file.gd`: `_is_zones` de 1 a 32 y `"codigo"` = 3 números (como hoy) o entero 0–31; nada más cambia.
- Prueba nueva `pruebas/godot/probar_pack_mapa_zonas.gd` (sin ventana, sin main.gd): packs hechos en
  `user://prueba_pack_mapa_zonas/` (copia de `casco_felino_v2.glb` + PNG pintados en la prueba). Mide: pack con 12
  zonas (códigos `[..]` y enteros) y mapa → aceptado y `zone_map` da R8 con los ids pintados; rechazados (uno por
  motivo): código 32, 3,5, 33 zonas, repetido entre formas, zona 12 sin mapa, mapa sin `zonas`, mapa con `corte`, falta
  el PNG. `zone_map` con error: sha256 que no coincide, 4096 px, id 40, id 7 no declarado; PNG gris y RGBA dan lo
  mismo. Proyecto: lee códigos enteros 0–31 y los `[r,g,b]`; quita con aviso 32, 33 zonas y 2,5;
  `pruebas/godot/datos/proyecto_v1.gmolde` sale con el mismo texto (`to_text(from_text)`) antes y después.
  MEDIDA: ms de `zone_map` con un mapa 1024² (sin límite). Control negativo: en `_check_zones`, dejar `> 8` → falla
  «pack con 12 zonas aceptado».
- No se toca: `body_view.gd`, `project_io.gd`, `pieces_panel.gd`, `piece_shader.gd`, exportación, `assets_3d_codex/`.

**M61b3b — programa (poner la pieza y guardarla).** Archivos: `godot/app/body_view.gd`, `godot/app/project_io.gd`.

- `body_view.gd`: en `_set_zones`, solo si la ficha trae `mapa_zonas` (las de hoy no pasan por aquí: material igual),
  `func _zone_map(key, card, meshes) -> Texture2D`: si alguna malla no tiene `TEXCOORD_0`
  (`surface_get_format & ARRAY_FORMAT_TEX_UV`) o `library.zone_map` da error → `push_warning` con el motivo y la
  pieza se pone **sin mapa** (sus zonas por vértice, como hoy); si no, `ImageTexture.create_from_image` y
  `PieceShader.set_zone_map(mesh, tex)` en cada malla (un accesorio con varias mallas: el mismo mapa en todas).
  Comentarios «código 0–7» → 0–31.
- `project_io.gd`: `worn_zones` escribe `[r,g,b]` para 0–7 y el entero para 8–31; `_wear_zones` ya usa `zone_code`
  (vale para los dos); el aviso «ya no tiene la zona» con el número.
- Editor de zonas: sin cambios de código. «Zonas ▾» abre, debajo de la pieza y dentro del panel con su barra de
  desplazamiento, una fila por zona (hasta 32), ordenadas por código; el visor 3D no pierde sitio. Agruparlas, si
  hiciera falta, va con la gran interfaz del usuario (no aquí).
- Piezas sin UV (9 `claude_*`: escudos, luces, objetos) e importadas (`propia_*`, cuyo `pack.json` no trae
  `mapa_zonas`): no llevan mapa; si un pack lo pone en una sin UV, aviso y sin mapa.
- Prueba nueva `pruebas/godot/probar_mapa_zonas_programa.gd` (sin ventana, con main.gd, como `probar_zonas_panel`):
  pack de prueba en `user://packs/prueba_mapa_zonas` (casco + mapa de franjas con 0, 3, 9 cristal, 12, 20, 31; se borra
  al acabar; con `-- --guardar` se queda para abrir el editor y verlo). Mide: la pieza puesta tiene `has_zone_map` y
  el mapa en el material; `zones_of` da las 6; «Zonas ▾» da 6 filas y cambiar el color de la 20 pone el color en el
  índice 20 del shader; el proyecto guarda `"codigo": 20` y `[1,1,0]` para la 3; al reabrirlo vuelve el color de la 20;
  con el PNG cambiado (sha256), aviso y `has_zone_map` falso; exportar da las superficies `_mapa` y `_zona9`.
  **Igual byte a byte** (medido antes de tocar código y escrito en la prueba): sha256 del `.glb` exportado con el casco
  de serie (sus 7 zonas, sin mapa) y el texto del `.gmolde` de ese mismo personaje. Control negativo: quitar la
  llamada a `_zone_map` → «mapa en el material»; en `worn_zones`, siempre `[r,g,b]` → «código 20 guardado».
- No se toca: `pieces_panel.gd`, `main.gd`, `pack_library.gd`, `project_file.gd` (M61b3a), el exportador.

**Pack de prueba:** dentro de cada prueba, en `user://` (como M61b2). Ninguna pieza `claude_*` recibe un mapa real
(tocaría `assets_3d_codex/` y su generador); eso será M61c o una tarea de asset aparte.

**Riesgos:** `GarmentLength` (largos) y `HairChains` rehacen la malla: si no conservan las UV, el mapa se descoloca
(mirarlo al probar a mano; no hay prenda con largos y mapa hasta que exista una). Leer los ids del mapa recorre sus
píxeles en GDScript: la MEDIDA de M61b3a dice si hace falta otra forma.

**Decidido por el usuario (2026-12-12):** un mapa que no vale → la pieza se pone sin mapa y con aviso; lado máximo
2048 px (`# PROVISIONAL`); el editor de zonas, lista de hasta 32 filas sin rediseñar la interfaz.

**Hecho (2026-12-12):**
- Medido antes: `Image.convert(FORMAT_R8)` desde PNG L8 y LA8 da el gris; desde RGB8 y RGBA8, el rojo. Referencias:
  `.glb` del casco de serie `b0c55f5f…`, su `.gmolde` `940d9c02…`, `proyecto_v1.gmolde` `70cb57a9…`: iguales después.
- Además del diseño: `zone_map` se apoya en `PackLibrary.read_zone_map(png, codes)` (estático, sin pack: valdrá para
  un mapa pintado en M61c); los ids se buscan ordenando los bytes (`sort` + `bsearch`), no píxel a píxel: **12 ms** con
  un mapa 1024²; sin la firma PNG no se intenta leer (sin errores del motor). `body_view._set_zones` leía el código
  como `Array` (`var bits: Array`): pasa a `zone_code(zone["codigo"])`. El aviso «ya no tiene la zona» se queda como
  estaba. Las dos pruebas cuentan sus comprobaciones (un error de script no puede dar «TODO BIEN»).
- `probar_pack_mapa_zonas.gd` (17 comprobaciones) y `probar_mapa_zonas_programa.gd` (12) TODO BIEN. Controles
  negativos: `_check_zones` con `> 8` → 2 FALLOS; sin `_zone_map` y `worn_zones` siempre `[r,g,b]` → 4 FALLOS. Pasan
  `probar_packs`, `probar_proyecto`, `probar_codigo_personaje`, `probar_zonas_panel`, `probar_deshacer_color_sitio`,
  `probar_piezas`, `probar_exportar_zonas`, `probar_exportar_mapa_zonas`, `probar_mapa_zonas` (ventana) y la autoprueba.
- Para probarlo a mano: pack `prueba_mapa_zonas` (pieza «Casco con mapa de zonas (prueba)», pestaña Accesorios) en
  `app_userdata/GameMolde/packs/` (`probar_mapa_zonas_programa.gd -- --guardar`).
