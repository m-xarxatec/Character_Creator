# M60 — Recortes en las texturas de las piezas

> Ficha del 2026-12-11 (nivel: medio; la parte del `.glb`, fuerte y corta). Partida en M60a (13.3h-b, hecho) y M60b
> (el recorte), decidido por el coordinador el 2026-12-11.

## 1. Objetivo y «Hecho cuando»

Una pieza importada cuya textura tiene alfa se ve recortada (no mezclada) en la vista, sale igual en el `.glb`
(`alphaMode: MASK` + `alphaCutoff`) y en el `.tres`, y cuenta como transparente para «Borrar la piel tapada».
Una pieza opaca no cambia (`.glb` con el mismo `sha256`).

## 2. Lo que hay hoy (revisado el 2026-12-11) y decisión pendiente

- El listado dice «hoy salen opacas con un aviso». **No es así:** 13.3h-b («importar y poner en la vista») nunca se
  hizo. `BodyMaterial.set_base_texture` no se llama desde ningún sitio fuera de las pruebas; `body_view._set_accessory`
  pone solo el color de cada parte. `ALPHA_NOTE` no existe. Resultado: la textura de una pieza importada **no se ve**
  en la vista ni sale en el `.glb` (13.3h-c solo se probó poniéndola a mano).
- `SkinCull.see_through` trata toda pieza con `PieceShader` (sin pasada de cristal) como opaca: no mira el alfa de
  `base_tex`.

**P1 decidido:** sí, primero M60a y luego M60b.

### M60a (2026-12-11, hecho)

- `piece_import.gd`: `texture_of(image)` (copia sin comprimir, con mipmaps) y `_append` hornea `uv1_scale` y
  `uv1_offset` del material en las UV (solo con textura). Godot lee `KHR_texture_transform` en `uv1_*` (comprobado).
- `app/body_view.gd` `_set_accessory`: `BodyMaterial.set_base_texture` con la textura de cada parte. Sin cambiar
  pack, `.gmolde` ni `.glb`: la textura ya viajaba en `pieza.glb` y al abrir se vuelve a leer.
- El `.tres` es solo el material del cuerpo: la textura de la pieza va en el `.glb` (como en 13.3h-c).
- Hallazgo: Godot guarda en 16 bits, al importar, las UV que se salen de 0..1 (error medido 2,3e-5).
- Pruebas: `probar_textura_pieza.gd` (referencia `pruebas/capturas/13.3h/antes/plano.glb` y `plano.tres`, sacada con
  el código de antes). El `.tres` y los píxeles, solo con ventana.

### M60b (2026-12-11, hecho)

- `discard` con `texture(base_tex, UV).a < 0.5` en `PieceShader.PICK` (pasada opaca, transparente y capas) y en
  `outline.gdshader` (justo tras la línea de `hide_mask`). Umbral: el de `GameMerge.ALPHA_CUT`.
- `.glb`: comprobado con un script mínimo que Godot 4.7.2 escribe `ALPHA_SCISSOR` como `alphaMode: MASK` y
  `alphaCutoff: 0.5`, y lo relee igual. Solo con alfa en la textura: la pieza opaca sale igual (mismo `sha256`).
- `.tres`: lleva la línea nueva del contorno; la prueba del `.tres` sin textura (M60a) compara ahora el archivo sin esa
  línea con la referencia (todo lo demás, idéntico).
- `SkinCull.see_through`: pieza con `base_tex` con alfa = transparente.
- Hallazgo de la prueba: `SkinCull` cargado por otra ruta que la vista (`res://../../` frente a ruta absoluta) tiene otra
  copia de `PieceShader` y no reconoce sus shaders; la prueba lo carga como la vista.
- Fuera: una pieza con zonas (`ZoneExport.split`, objetos de pack) rehace sus materiales sin el recorte (M60c).

### M60c (2026-12-11, hecho; nivel: simple)

- Archivos: `godot/addons/creador/zone_export.gd` (`material`) y `pruebas/godot/probar_exportar_zonas.gd` (caso nuevo).
- **Diseño:** en `ZoneExport.material`, si la zona no es transparente y la textura tiene alfa → `ALPHA_SCISSOR` con
  `GameMerge.ALPHA_CUT`, igual que `_color_pieces`; una zona de cristal sigue con `ALPHA` (mezcla, `BLEND`), que ya
  usa el alfa de la textura.
- Sin cambio de formato: solo `alphaMode`/`alphaCutoff` en el `.glb`. Casco sin textura: mismo `sha256` que antes.
- Prueba: el casco felino con una textura con un píxel de alfa 0 → zonas opacas `MASK` 0,5 y el cristal `BLEND`.
  Control negativo: quitar el recorte → falla «zonas opacas, recortadas».

## 3. Archivos (M60b)

- `godot/addons/creador/piece_shader.gd` (recorte en la pasada opaca y en el contorno de pieza).
- `godot/addons/creador/outline.gdshader` (mismo `discard` con el alfa de `base_tex`).
- `godot/addons/creador/glb_exporter.gd` (`_color_pieces`: `TRANSPARENCY_ALPHA_SCISSOR` y umbral solo si la textura
  tiene alfa).
- `godot/addons/creador/skin_cull.gd` (`see_through`: pieza con `base_tex` con alfa = transparente).
- `pruebas/godot/probar_textura_pieza.gd` (casos nuevos).
- No se toca: formato de `pack.json`, `.gmolde`, `toon.gdshader`/`toon_soft.gdshader` del cuerpo.

## 4. Diseño (una frase cada decisión)

- **Recorte con `discard`, no `ALPHA`:** la pieza sigue en la pasada opaca, así no cambia el orden de dibujo ni el
  contorno toon.
- **Umbral fijo `ALPHA_CUT := 0.5`** (el de `GameMerge` y el valor por defecto de glTF).
- `discard` si `texture(base_tex, UV).a < ALPHA_CUT`, en material y contorno (blanco por defecto: alfa 1, nada cambia).
- `.glb`: solo si `texture.get_image().detect_alpha() != ALPHA_NONE` → `transparency = ALPHA_SCISSOR`,
  `alpha_scissor_threshold = 0.5` (Godot lo escribe como `MASK` + `alphaCutoff`; **NO VERIFICADO**: lo mira la prueba).
- `.tres`: lleva el shader incrustado, así que lleva el `discard` (verificar en la prueba).

## 5. Pruebas

`(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_textura_pieza.gd 2>&1 | grep -E 'FALLO|AVISO|MEDIDA|RESULTADO|ERROR')`
y con ventana (`-- --comparar`): textura hecha por código (mitad alfa 0, mitad alfa 1); píxel transparente donde
alfa < 0,5; `.glb` releído con `alphaMode` `MASK` y `alphaCutoff` 0,5; `.tres` con el `discard`; `see_through` = true;
pieza opaca con el mismo `sha256`. Control negativo: quitar el `discard` → falla el píxel.

## 6. Revisión visual

Una casilla en `revision-visual.md`: abrir el editor, importar una pieza con hojas/plumas y ver el recorte.
