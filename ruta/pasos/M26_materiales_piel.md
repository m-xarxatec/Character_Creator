# M26 — Materiales para la piel

> Ficha del 2026-12-08 (nivel: fuerte). Fila M26 del listado. Escrita tras leer `materiales.json`,
> `material_library.gd` (to_shader), `piece_shader.gd` (EXTRAS, _tail, compose), `zone_export.gd` (material),
> `toon_soft.gdshader` (light, fragment), `body_material.gd` (SKIN, SOFT_DEFAULTS, set_skin, standalone),
> `glb_exporter.gd` (start, compute, _material), `finish_panel.gd` (SECTIONS, NAMED), `preset.gd` (_load_skin) y M25.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la piel pueda llevar uno de los materiales de serie de `materiales.json` (brillante, metálica,
plástico…), en estilo anime, sin otra lista de materiales.
**Hecho cuando:**
1. En Acabado, sección «Material de piel», barra «Material» con su nombre al lado: 0 = «Piel normal», 1 a 10 = los
   de serie de `materiales.json`, en su orden.
2. «Piel normal» deja la imagen idéntica a la de antes.
3. Cada material con brillo, metal, borde o emisión cambia la piel (Tela no tiene nada de eso: se ve como la normal).
4. Se guarda y se abre (preset y `.gmolde`); viaja en el `.tres`.
5. En el `.glb`, el material «cuerpo» lleva la metalicidad y la rugosidad glTF del material, con la misma traducción
   que las piezas (`ZoneExport.material`); con la prenda base visible, solo en la piel (textura de metal y rugosidad).

## 2. Qué ya está y qué no entra

- **Ya está:** la lista y sus valores (`MaterialLibrary`), la traducción a uniforms (`to_shader`) y a glTF
  (`ZoneExport.material`), el lóbulo del brillo de piel (`lips_shine`, M25).
- **No entra:** materiales propios del usuario (solo los de serie: la clave es un número), transparencia, suavidad y
  pelaje en la piel, el color del material (la piel sigue con su color), emisión en el `.glb` (D66), el estilo clásico,
  Deshacer de Acabado (F75), materiales nuevos como «Porcelana» o «Piedra» (idea para el listado).

## 3. Archivos

- Tocados: `toon_soft.gdshader`, `body_material.gd`, `glb_exporter.gd` (núcleo); `godot/app/finish_panel.gd`.
- Prueba nueva: `pruebas/godot/probar_materiales_piel.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: el bloque común de `toon_soft` (lo vigila `probar_base_ojo`), `eye_layers.gdshader`, `materiales.json`,
  `material_library.gd`, `zone_export.gd`, `piece_shader.gd`, `preset.gd`, presets de serie, `manifiesto.json`,
  formato y versión del preset, malla, huesos, renderizador.

## 4. Diseño

1. **Clave nueva** `skin_material` en `SKIN` (0 a 10; en `WHOLE_SKIN`; 0 en `SKIN_START`). No es uniform: como
   `hair_band`, vive en el material. `SKIN_MATERIALS` (10) = los de serie de `materiales.json` (la prueba lo vigila).
2. **Uniforms nuevos** en `toon_soft` (y en `SOFT_DEFAULTS`, a 0): `skin_mat_gloss`, `skin_mat_metal`, `skin_mat_rim`,
   `skin_mat_emission`. `set_skin("skin_material", n)` los pone desde `MaterialLibrary.to_shader` del material n
   (zone_gloss, zone_metal, zone_rim, zone_emission); 0, todos a 0.
   Van en `KEEP_ON_SWITCH`, como `paint_strokes`: salen de una clave de la piel, no son del estilo.
3. **Shader**, solo en `fragment` y solo en la piel (`skin`), dentro de `if (suma > 0)`: metal, el color × las franjas
   del reflejo de las piezas y sin sombra toon (`shade_ratio` y `edge_ratio` hacia 1); borde, el color × (1 + rim
   × borde); brillo, `lips_shine += skin_mat_gloss` (el lóbulo del brillo de piel); emisión, `EMISSION = color ×
   emisión × 3` antes de `if (unlit)`. Las piezas componen desde este shader: allí `skin` = 0, no cambia nada.
4. **`.glb`:** en `start`, si el material no es el 0, `job["skin_pbr"]` = [metálico, rugosidad] de
   `ZoneExport.material` (sin alfa ni emisión). En `compute`, con la prenda visible, una textura ORM con
   `GarmentTexture.bake_arrays` (piel: G rugosidad, B metal; prenda: rugosidad 1, metal 0). En `_material`, factores
   o textura (comprobado: Godot 4.7.2 la escribe como `metallicRoughnessTexture`).
5. **Interfaz:** sección «Material de piel» en `SECTIONS`; nombres en `NAMED` («Piel normal» + los de serie). Es una
   barra y no un desplegable porque `probar_acabado` exige una barra por clave de `SKIN`.

## 5. Prueba (`probar_materiales_piel.gd`; con ventana)

- Clave, rango = número de materiales de serie; panel con su barra y el nombre.
- Vista: material 0 → imagen igual que antes; metal, plástico, neón y peluche cambian la piel; volver a 0 → igual.
- Guardar y abrir (Preset). Exportar: «cuerpo» sin material, metálico 0 y rugosidad 1; con Metal, los de
  `ZoneExport` y textura de metal y rugosidad; el `.tres` lleva los uniforms.
- Control negativo: quitar el `lips_shine +=` → falla «Plástico cambia la piel»; sin la textura ORM → falla el `.glb`.

## 6. Trampas

- No tocar los anclajes de `PieceShader.compose` (línea de `garment`, `ALBEDO … }\n}`, `DIFFUSE_LIGHT`).
- Si se añade un material a `materiales.json`, sube `SKIN_MATERIALS` y el rango (la prueba avisa).

## 7. Juicio visual

Piel clara y oscura con Metal, Plástico, Satinado, Látex, Cristal y Neón, de frente y de lado: ¿se lee el material y
sigue siendo anime? Lo juzga el responsable.
