# M22 — Pelo de varios colores

> Ficha del 2026-12-08 (nivel: fuerte: shader, exportador y datos de la malla a la vez). Fila M22 del listado. Escrita
> tras leer `piece_shader.gd` (zonas, `PICK`), `zone_export.gd`, `glb_exporter.gd` (`start`, `after_bake`,
> `_color_pieces`), `hair_chains.gd` (`_head_frame`, `_replace_mesh`), `body_material.gd` (`KEEP_ON_SWITCH`),
> `app/body_view.gd` (`set_piece`, `set_piece_adjust`), `app/project_io.gd` y `app/pieces_panel.gd` («Ajustar ▸»).
> Nada en `ruta/DECISIONES.md` sobre colores del pelo; SH.6b (banda) usa el centro de la cabeza (7,5 cm por el hueso Head).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** un segundo color en el pelo, en cuatro modos (Liso, Puntas, Degradado, Mechas), igual en el editor y en el `.glb`.
**Hecho cuando:**
1. Un peinado puesto tiene en la pestaña Pelo «Colores ▸»: segundo color, modo y dos deslizadores (Dónde, Suavidad).
2. Puntas y Degradado: la raíz conserva el color de la pieza y la punta lleva el segundo; Mechas: franjas alrededor de
   la cabeza; Liso: igual que hoy.
3. Cada cambio entra en Deshacer (un arrastre o un selector abierto = un paso); se guarda en el `.gmolde` y vuelve al abrir.
4. El `.glb` lleva el resultado pintado en el color por vértice (`COLOR_0`, lineal) de la zona 0 del pelo, con su
   material en blanco: otro programa lo ve igual (glTF multiplica). En Liso, el `.glb` sale como hoy.
5. Sin formato nuevo, sin tocar packs, presets, malla base, huesos ni renderizador.

## 2. Nivel

Fuerte: un canal nuevo en la malla del pelo, una función repetida en el shader y en GDScript que tiene que dar lo
mismo, y el exportador.

## 3. Archivos

- **Nuevo (núcleo):** `godot/addons/creador/hair_colors.gd`.
- **Tocados (núcleo):** `piece_shader.gd` (uniforms, `hair2_amount` y la mezcla en `PICK`), `body_material.gd`
  (`KEEP_ON_SWITCH`: no perderlo al cambiar de estilo), `glb_exporter.gd` (leer en `start`, pintar en `after_bake`).
- **Tocados (interfaz):** `app/body_view.gd` (coordenadas al poner un peinado; `hair_colors_of`, `set_hair_colors`),
  `app/project_io.gd` (`parametros.pelo_colores`: guardar, abrir, Deshacer), `app/pieces_panel.gd` («Colores ▸»).
- **Pruebas nuevas:** `pruebas/godot/probar_pelo_colores.gd` (sin ventana: datos, proyecto, Deshacer, `.glb`) y
  `pruebas/godot/probar_pelo_colores_shader.gd` (con ventana: el shader pinta lo que dice `amount`).
- **Documentos:** listado, `PLAN.md`, `revision-visual.md`.
- **No se tocan:** packs y generadores, `hair_chains.gd`, `zone_export.gd`, presets, malla base, huesos, renderizador,
  formato del proyecto (`project_file.gd`), límites de otras pruebas.

Son 7 archivos de código: se hace en dos subpasos, cada uno con su prueba.
- **M22a (núcleo):** `hair_colors.gd`, `piece_shader.gd`, `body_material.gd`, `glb_exporter.gd`.
- **M22b (interfaz):** `body_view.gd`, `project_io.gd`, `pieces_panel.gd`.

## 4. Diseño (una frase cada decisión)

1. **Coordenadas en UV2:** al poner un peinado, `HairColors.add_coords` rehace su malla (como `HairChains._replace_mesh`:
   mismas formas, material y pesos) con `UV2 = (raíz→punta, franja)`. Motivo: se calculan una vez en reposo, siguen a la
   animación y a la física sin coste por fotograma y el exportador lee las mismas.
2. **Raíz → punta genérica:** distancia al centro de la cabeza (hueso Head, 7,5 cm a lo largo del hueso, como SH.6b),
   normalizada en la pieza: `t = (d − d_min) / (d_max − d_min)`. Motivo: vale para cualquier peinado (melena, coleta que
   sale de lado) sin tocar los packs; los peinados no traen coordenada propia.
3. **Franja (mechas):** onda triangular del azimut en el marco de la cabeza (Z delante, como `HairChains._head_frame`):
   `s = |fract(az·16) − 0,5| · 2` (0 en el centro de la mecha). Motivo: es continua en la costura de atrás (el azimut
   no lo es) y la UV2 se interpola bien.
4. **Ajustes en el material** (uniforms de la pieza: `hair2_color`, `hair2_mode` 0–3, `hair2_at`, `hair2_soft`), leídos
   y escritos con `HairColors.get_settings` / `set_settings` (y copiados a las pasadas extra). Motivo: como las zonas,
   el estado vive en el material y el núcleo no conoce la interfaz.
5. **Cuánto segundo color** (`HairColors.amount(settings, uv2)`, idéntico a `hair2_amount` del shader):
   - Puntas: `smoothstep(at − w, at + w, t)`, `w = 0,005 + 0,25·soft` (borde corto).
   - Degradado: lo mismo con `w = 0,1 + 0,9·soft` (siempre largo: nunca un corte).
   - Mechas: `1 − smoothstep(at − w, at + w, s)`, `w = 0,005 + 0,2·soft` («Dónde» = cuánto pelo llevan mechas).
   - Liso: 0.
6. **Solo la zona 0** (la del color de la pieza): las anillas de la trenza y otras zonas no cambian.
7. **Mezcla en lineal:** el shader mezcla `zone_color[0]` y `hair2_color` (lineales por `source_color`) × la textura.
8. **`.glb`:** `after_bake`, tras `ZoneExport.split`, `HairColors.paint` rehace la malla: quita UV2 en todas las
   superficies y, si el modo no es Liso, pone en la superficie de la zona 0 `COLOR_0 = lerp(c1, c2, amount)` en lineal,
   con albedo blanco y `vertex_color_use_as_albedo`. Comprobado el 2026-12-08 (script de 10 líneas): Godot 4.7.2 escribe
   `ARRAY_COLOR` en `COLOR_0` tal cual (sin pasar a lineal), en 8 bits; glTF lo toma lineal.
9. **Proyecto:** `"parametros": {"pelo_colores": {"modo", "color": [r,g,b], "donde", "suavidad"}}`, solo si el modo no
   es Liso (como `largos` en M15 y `ajuste` en M17): sin formato ni versión nuevos. Un valor no válido: aviso y Liso.
10. **Interfaz:** «Colores ▸» solo en piezas de ranura `pelo` puestas: selector (`_grab`, M72), desplegable de modo y dos
    deslizadores que cambian en vivo (un uniform); `drag_started` abre el cambio de Deshacer y `drag_ended` lo cierra.

Firmas (núcleo, `hair_colors.gd`):

```gdscript
const MODES := ["liso", "puntas", "degradado", "mechas"]
static func add_coords(mesh: MeshInstance3D, skeleton: Skeleton3D) -> bool   # false: sin cabeza o varias superficies
static func coords(points: PackedVector3Array, head: Transform3D) -> PackedVector2Array
static func has_coords(mesh: MeshInstance3D) -> bool
static func amount(settings: Dictionary, coord: Vector2) -> float
static func get_settings(mesh: MeshInstance3D) -> Dictionary                   # {"modo", "color", "donde", "suavidad"}
static func set_settings(mesh: MeshInstance3D, settings: Dictionary) -> void
static func read(material: Material) -> Dictionary                            # para el exportador (start)
static func paint(exported: MeshInstance3D, settings: Dictionary) -> void      # en after_bake
```

## 5. Prueba

- `probar_pelo_colores.gd` (sin ventana, `main.gd`, trenza de `claude_pelo` y `base/hair`): UV2 en [0, 1] con raíz 0 y
  punta 1; `amount` en raíz y punta por modo (Liso 0/0, Puntas 0/1, Degradado 0/1, Mechas con franjas 0 y 1); guardar →
  abrir conserva los ajustes; un cambio de modo y un arrastre de deslizador = un paso de Deshacer cada uno; `.glb`: en
  Puntas, `COLOR_0` de la raíz ≈ color de la pieza y de la punta ≈ segundo color (lineal, ± 0,02 — 8 bits), sin
  `TEXCOORD_1`; en Liso, sin `COLOR_0` en el pelo (como hoy).
- `probar_pelo_colores_shader.gd` (con ventana): un cuadrado con UV2.x de 0 a 1, shader de pieza sin luz: a la izquierda
  el color de la pieza y a la derecha el segundo en Puntas; los dos iguales en Liso.
- Control negativo: en `paint`, no poner `COLOR_0` → falla «la punta lleva el segundo color»; en `PICK`, sin la mezcla
  → falla el del shader.
- Se vuelven a lanzar: `probar_exportar_zonas`, `probar_deshacer_color_sitio`, `probar_pelo`, `probar_cadenas_pelo`,
  `probar_materiales`, `probar_ventana` (el núcleo no nombra `app/`).

## 6. Trampas conocidas

- Triángulos grandes: en el `.glb` el borde de Puntas y de Mechas es tan suave como la malla (color por vértice); en el
  editor es nítido (se calcula por píxel).
- En la coronilla todas las mechas se juntan (el azimut cambia deprisa): se ve como una estrella desde arriba.
- `.tres` del juego: el pelo exportado usa StandardMaterial3D, no el shader; el color va en `COLOR_0`.

## 7. Juicio visual

Lo juzga el usuario en el editor (sin capturas): ver `revision-visual.md` §M22.

## 8. Si te atascas

- Si rehacer la malla con UV2 rompe la física del pelo: calcular las coordenadas después de `HairChains.build`.
- Si `UV2` no llega al fragment: pasarla por un `varying` desde `vertex()`.

## 9. Hecho y medido (2026-12-08)

- Hecho como en §3 y §4 (M22a y M22b seguidos). UV2 de la trenza: x de 0 a 1, y de 0,0001 a 1 (12 965 vértices);
  rehacer la malla no mueve vértices, huesos, pesos ni formas, y la trenza sigue con física.
- `.glb`: en Puntas, raíz y punta a menos de 0,02 del color de la pieza y del segundo (lineal); sin UV2; en Un color, igual
  que antes. Shader (anime y clásico): izquierda (1, 0, 0) y derecha (0, 0, 1) exactos.
- Control negativo: sin `ARRAY_COLOR` en `paint` → 4 fallos; sin `pelo_colores` en `_worn_params` → Deshacer y guardar
  → abrir; sin la mezcla en `PICK` → «la derecha, del segundo color» (anime y clásico).
- Límites nuevos (PROVISIONAL): `COLOR_TOL` 0,02 y `PIXEL_TOL` 0,05.
