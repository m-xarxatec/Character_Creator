# M40b2 — Material anime para la malla junta

> Ficha del 2026-12-17 (nivel: medio). Fila M40b2 del listado. Escrita tras leer `M40b_optimizado_completo.md`,
> `game_merge.gd`, `export_scene.gd` (SETUP, `read`, `save`), `body_material.gd` (`standalone`, `is_soft`),
> `piece_shader.gd` (`compose`, `init_zones`, `base_tex`), `body_view.gd` (`start_export`, `finish_export_begin/end`) y
> `probar_exportar_juego.gd`. Decisiones del usuario (2026-12-17): 1a `.glb` + `.tres` + `.tscn`; 2a el atlas se lee
> del `.glb` al arrancar; 3a solo color, luz y contorno (sin metal ni neón en el toon).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** con «Optimizado para juego» salen también `<nombre>.tres` (material anime de la malla junta) y
`<nombre>.tscn` (lista para «play»), como en la exportación normal.
**Hecho cuando:**
1. Con la casilla salen `.glb`, `.tres` y `.tscn`; el `.glb` es idéntico al de antes de este paso (sha256).
2. El `.tres` es el shader de pieza (`PieceShader`, estilo del cuerpo: anime o clásico) incrustado, sin mapas de la
   piel, con `base_tex` vacío y su contorno en `next_pass`; sin la imagen del atlas dentro (pesa < 100 KB).
3. Al instanciar la `.tscn` (con el `.glb` leído por `GLTFDocument`), SETUP pone el `.tres` a la malla junta y su
   `base_tex` (y la del contorno) es la textura de color del material del `.glb`.
4. Sin la casilla, el `.glb` y el `.tres` salen como antes; la `.tscn` solo gana SETUP nuevo y `atlas = false`
   (Godot guarda todas las variables exportadas, como `hair = ""`).

## 2. Qué no entra

- Metal, rugosidad y emisión en el toon (decisión 3a): el `.glb` los sigue llevando para su material normal.
- Pelo toon aparte (`_pelo.tres`, D29b): el pelo va dentro de la malla junta.
- Sombra de cara limpia (D29), rubor y brillo de piel en vivo, relieve, zonas, prenda base con botón: leen mapas en las
  UV del cuerpo, que la malla junta no tiene. Rubor, pecas, maquillaje y delineado ya van pintados en el atlas (D66).

## 3. Archivos

- Nuevo: `godot/addons/creador/game_toon.gd` (el material de la malla junta).
- Tocados: `godot/addons/creador/export_scene.gd` (SETUP: `atlas`), `godot/app/body_view.gd` (la escena también con
  `game`), `godot/app/body_actions.gd` (el mensaje de «Guardado»).
- Prueba nueva: `pruebas/godot/probar_optimizado_toon.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: `game_merge.gd`, `glb_exporter.gd`, `piece_shader.gd`, `body_material.gd`, shaders, presets, formato,
  malla, huesos, límites de pruebas viejas.

## 4. Diseño (una frase cada decisión)

1. **`GameToon.make(mesh)`** (al empezar a exportar, en `start_export`, como `job["toon"]`): `ShaderMaterial` con el
   código de `PieceShader.compose(BodyMaterial.is_soft(mesh))` incrustado (Shader sin ruta, como `_standalone`),
   `PieceShader.init_zones(material, Color.WHITE)` (todo zona 0, color blanco: el color es el del atlas), `unlit` false.
2. **Contorno:** el `next_pass` de `BodyMaterial.standalone(mesh)` (color, grosor y tinte del estilo), sin
   `skin_zones` ni mapas de zonas de línea (sus UV no son las del atlas): el grosor de cara y manos (D72) se pierde.
3. **`job["game_toon"]`:** solo con `game`; `finish_export_end` lo guarda como `.tres` en lugar de `job["toon"]`.
4. **Escena:** con `game`, `finish_export_begin` ya no se salta `ExportScene.read` (pelo toon `{}`; física del pelo y
   de las piezas como siempre: sus huesos siguen en el esqueleto) y pone `scene["atlas"] = true`.
5. **SETUP:** `@export var atlas := false`; en `_ready`, si es true, antes del override toma `albedo_texture` del
   material de la superficie 0 del `.glb` y la pone en `base_tex` del material y de su `next_pass`.
6. **Recorte:** el shader de pieza ya descarta donde el alfa de `base_tex` < 0,5 (M60b, el `ALPHA_CUT` de GameMerge):
   las líneas del ojo se ven como en el `.glb`.
7. **Mensaje:** «Guardado optimizado para juego» lista también el `.tres` y la `.tscn`.

## 5. Prueba

`probar_optimizado_toon.gd` (programa entero, sin ventana; camiseta y orbe): exporta con la casilla y comprueba §1.1–3
(lee el `.glb` con `GLTFDocument`, lo pone bajo la raíz de la `.tscn` como hace Godot e instancia SETUP: material de la
malla = el del `.tres`, `base_tex` = la textura del `.glb`). §1.4: exporta sin la casilla y compara con los tres
archivos de la ruta de antes (`game` false) en la misma ejecución. Debe detectar: SETUP sin copiar el atlas, y el
`.tres` con el atlas dentro.

## 6. Trampas

- `probar_exportar_juego.gd` (M40) exige «sin .tres ni .tscn» con la casilla: ahora salen. Es lo que pide esta tarea;
  cambiar esa comprobación necesita aprobación (regla 9).
- `material_override` en un `.tres` compartido: poner `base_tex` en `_ready` lo cambia para todas las copias de la escena
  (es la misma textura: no importa).
- En el editor de Godot, sin jugar, la malla se ve con su material normal (SETUP no es @tool), como ya pasa (F40).

## 7. Juicio visual

El usuario abre la `.tscn` optimizada en un proyecto de Godot y le da a «play»: la malla junta se ve anime, con contorno.

## Estado

Listo, falta revisión visual (2026-12-17). `probar_optimizado_toon.gd`: TODO BIEN; `.tres` optimizado 63 014 bytes.
Detecta el fallo (hecho y deshecho): SETUP sin `_use_atlas` → «base_tex = la textura del .glb» y «también en el
contorno». `probar_optimizado_completo.gd` en verde. `probar_exportar_juego.gd` falla solo «sin .tres ni .tscn»
(trampa §6): pendiente de aprobar el cambio.

Aprobado por el usuario (2026-12-17): `probar_exportar_juego.gd` pide ahora que con la casilla salgan `.tres` y `.tscn`; pasa en verde.

Tras el revisor visual (2026-12-17, el usuario pidió sus propuestas 1, 3 y 4; tocan además `game_merge.gd` y
`glb_exporter.gd`): contorno con piel y prenda en blanco (el tinte sale del atlas; antes casi negro); `game_merge.gd` pasa la máscara del ojo del cuerpo (UV2.x) a la malla junta; la física del pelo y de las piezas se mide con el cuerpo de antes de juntar (`glb_exporter.gd` guarda `game_body`; antes, 14 mm de diferencia; ahora 0). La prueba detecta los tres (hechos y deshechos).
