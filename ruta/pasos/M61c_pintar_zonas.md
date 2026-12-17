# M61c — Zonas pintadas por el usuario

> Ficha del 2026-12-17 (nivel: fuerte). Fila M61c del listado («De la ficha mz: que el usuario pinte sus propias zonas»).
> Escrita tras leer `M61b_mas_zonas.md` (todo), `zone_ray.gd`, `character_box.gd` (cabecera), `pieces_panel.gd`
> (`show_zones`), `body_view.gd` (`_set_zones`, `_zone_map`, `zones_of`), `pack_library.gd` (`zone_map`,
> `read_zone_map`) y `project_file.gd` (`PIECE_FIELDS`).
>
> **Decisión del usuario (2026-12-17):** P1-a, P2-a y P3-a (las recomendadas). Aprobado el campo opcional
> `"mapa_zonas"` por pieza en el `.gmolde` (aditivo, sin subir versión).

## 1. Objetivo y «Hecho cuando»

En el editor de zonas de una pieza puesta («Zonas ▾»), un modo «Pintar»: eliges una zona (o creas una nueva) y pintas
con el ratón sobre la pieza en la vista 3D; esa parte pasa a ser de esa zona, con su material y color.
**Hecho cuando:**
1. Un trazo sobre la pieza cambia la zona de los píxeles del mapa bajo el pincel (medido en el mapa: ids exactos).
2. «Zona nueva» añade la siguiente zona libre (8–31) con nombre y material; hasta 32.
3. Un trazo = un paso de Deshacer.
4. Se guarda en el `.gmolde`, se reabre igual, y el `.glb` exportado lleva las zonas pintadas (M61b2 ya lo hace).
5. Sin pintar, todo igual que hoy: mismo `.gmolde` (texto) y mismo `.glb` (sha256).

## 2. Qué ya está y qué no entra

- **Ya está (M61b):** el shader de pieza lee la zona de un mapa R8 (`PieceShader.set_zone_map`, hasta 32 zonas);
  la exportación hornea las piezas con mapa (`ZoneMapBake`); `PackLibrary.read_zone_map(png, codes)` comprueba un mapa
  sin pack (pensado para M61c); el editor de zonas lista hasta 32 filas.
- **Ya está (IU.7a/F13):** `ZoneRay`: rayo → triángulo tocado con la pose y las formas de ahora (CPU, `CharacterBox`).
  Hoy solo para el cuerpo; da el triángulo y el punto, no las UV.
- **Falta:** UV del punto tocado (baricéntricas), el rayo sobre las mallas de una pieza, crear el mapa de una pieza que
  no lo tiene (desde sus zonas por vértice), el pincel, Deshacer y guardarlo.
- **No entra:** pintar el cuerpo (no tiene zonas de pieza); simetría al pintar, cubo de relleno y borrar (ideas al
  listado si hacen falta); piezas sin UV (9 `claude_*`: escudos, luces, objetos) y de UV solapadas (§5, P3).

## 3. Diseño (opción recomendada en cada pregunta)

**Mapa de partida.** Al primer trazo, si la pieza no tiene mapa, se crea: `ZonePaint.from_vertices(arrays, size)`
rasteriza cada triángulo en UV con la zona de su color por vértice (`r + 2g + 4b`, la de su primer vértice, como
`ZoneExport.split`). Tamaño: el de la textura de la pieza o 1024² (máx. `ZONE_MAP_MAX` = 2048). Con mapa del pack,
se copia. El shader no cambia: la pieza pasa a llevar `has_zone_map`.

**Pincel (P1-a).** Redondo en el espacio UV: radio en píxeles del mapa (deslizador «Tamaño», 2–64 px, `# PROVISIONAL`),
borde duro (ids enteros, sin mezclas). Un trazo = los puntos tocados mientras el botón está pulsado, unidos con
círculos cada medio radio. No cruza las costuras de UV (a cada lado se pinta lo que toque el rayo).

**Archivos y subpasos** (cada uno con su prueba; ninguno cambia lo de hoy si no se pinta):

| Subpaso | Archivos | Qué |
| --- | --- | --- |
| M61c1 núcleo | nuevo `godot/addons/creador/zone_paint.gd` (`ZonePaint`) | `from_vertices`, `uv_at(a, b, c, uv_a, uv_b, uv_c, punto)` (baricéntricas), `stamp(image, uv, radio, code)`, `stroke(image, uvs, radio, code)`. Sin interfaz |
| M61c2 rayo | `godot/app/zone_ray.gd` | `ZoneRay` acepta cualquier malla con piel (también las de una pieza); `hit_uv` además de `hit_world` (UV del triángulo tocado) |
| M61c3 programa | `godot/app/body_view.gd`, `godot/app/pieces_panel.gd` | Botón «Pintar» y «Zona nueva» en «Zonas ▾», zona elegida, «Tamaño»; con el modo encendido el clic pinta (no rota la cámara ni salta de pestaña, como D1c); Esc lo apaga. Deshacer: el mapa entra en `undo_state` (copia por trazo) |
| M61c4 guardado | `godot/addons/creador/project_file.gd`, `godot/app/project_io.gd` | `.gmolde`: campo opcional por pieza `"mapa_zonas"` (P2-a). Al abrir: `read_zone_map`; si no vale, aviso y sin mapa (como M61b3) |

**Pruebas** (nuevas, en `pruebas/godot/`):
- `probar_pintar_zonas.gd` (sin ventana, M61c1–2): un cuadrado con UV conocidas → `from_vertices` da sus zonas; `uv_at`
  error ≤ 0,5 px; `stamp` en (0,5, 0,5) radio 10 → píxeles a ≤ 10 px son la zona, a ≥ 11 px no cambian; el rayo sobre
  el casco `casco_felino_v2` da las UV del triángulo tocado (≤ 1 px del valor calculado a mano).
- `probar_pintar_zonas_programa.gd` (sin ventana, con main.gd, como `probar_mapa_zonas_programa`): poner el casco,
  «Zona nueva» → código 8; trazo simulado → píxeles con 8 en el mapa del material; Deshacer → mapa como antes; guardar
  y reabrir → mismo mapa (bytes iguales); exportar → superficie `_mapa`. **Igual byte a byte** sin pintar: sha256 del
  `.glb` y texto del `.gmolde` del casco de serie (`b0c55f5f…`, `940d9c02…`).
- Control negativo en cada una (romper `stamp` y el guardado del mapa, ver que fallan, deshacer).
- MEDIDA: ms de un clic sobre la pieza más grande (`vestido_mangas_4`, 34 214 vértices) y de `from_vertices` a 1024².

## 4. Lo que decide el usuario (una frase cada una)

- **P1. Pincel.** a) redondo, del tamaño que elijas (recomendada); b) rellena triángulos enteros de la malla (bordes
  en zigzag, más simple).
- **P2. Dónde se guarda lo pintado.** a) dentro del `.gmolde` (la imagen en texto, un solo archivo; recomendada);
  b) un `.png` junto al `.gmolde` (dos archivos que no se pueden separar).
- **P3. Qué piezas se pueden pintar.** a) solo las que tienen zonas y UV sin solapar (las `claude_*` y `base`;
  recomendada); b) todas, con aviso si sus UV se solapan (pintar una parte pinta también otra).

## 5. Riesgos y señales de alarma

- **Velocidad del rayo:** `nearest_vertex` recorre todos los triángulos en GDScript; con 34 214 vértices puede pasar de
  100 ms por punto. Si la MEDIDA da más de 50 ms (`# PROVISIONAL`), para y dilo (§3 de `GUIA_MODELOS.md`): opciones,
  calcular la pose una vez por trazo y no por punto, o recortar por caja.
- **Piezas que rehacen la malla** (`GarmentLength`, `HairChains`): si no conservan las UV, el mapa se descoloca
  (ya visto en M61b3). Probar a mano con una falda con largo.
- **Tamaño del `.gmolde`:** un mapa 1024² en PNG pesa de 8 a 23 KB (medido en M61b): ~30 KB en base64 por pieza
  pintada.
- **Memoria de Deshacer:** una copia de 1 MB por trazo (1024² R8); si hiciera falta, guardar solo el rectángulo tocado.

## 6. Hecho (2026-12-17)

- **M61c1** `godot/addons/creador/zone_paint.gd`: `from_vertices` (con relleno de 2 px en los bordes, como
  `PatternBake._pad`), `uv_at`, `stamp` (filas con `fill_rect`) y `stroke`.
- **M61c2** en un archivo nuevo, `godot/app/piece_ray.gd` (`PieceRay`), y no en `zone_ray.gd`: `ZoneRay` es solo del
  cuerpo (zonas por hueso). La pieza que sigue al cuerpo, con `MeshBaker.bake`; el accesorio rígido, sus vértices.
  MEDIDA: un punto del trazo 3,2 ms en `vestido_mangas_4` (límite 50, `# PROVISIONAL`); leer la pose, 197 ms (una vez
  por trazo); el mapa de partida 1024², ~300 ms (una vez, al primer trazo o «Zona nueva»).
- **M61c3** `body_view.gd`: `can_paint_zones`, `add_zone`, `remove_own_zone`, `painted_map`, `set_painted_map`,
  `begin/continue/end_zone_stroke`, `zone_brush` y la señal `zone_stroke`. Las zonas propias llevan `"propia": true` y se
  llaman «Zona N» (el nombre no se guarda). Un trazo une un punto con el anterior solo si están a ≤ 4 radios en el mapa
  (más lejos es otra isla de UV). `pieces_panel.gd`: fila «Pintar» en «Zonas ▾».
- **M61c4** `.gmolde`: `"mapa_zonas"` por pieza (PNG gris en base64); también va en `undo_state` (Deshacer compara el
  texto). MEDIDA: guardar las piezas con un mapa pintado 1024², 24 ms. Al abrir, `_wear_painted` antes que las zonas
  (las propias se crean si hay mapa y se quitan si no están en la lista).
- `pruebas/bateria.sh`: `probar_pintar_zonas_programa` con ventana (sin ella no se lee la textura del material).
