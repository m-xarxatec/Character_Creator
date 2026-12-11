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
| M61b3 | Pack: `"mapa_zonas": {"archivo", "sha256"}` opcional por pieza (aprobado) y zonas 8–31 en `pack.json`; editor de zonas con más de 8 | **`.gmolde` (`zonas`: hasta 32 y códigos 8–31): falta aprobación** |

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
