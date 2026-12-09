# M39 — Luces como pieza

> Ficha del 2026-12-09 (nivel: medio). Fila M39 del listado. Escrita tras leer `M38_mano_agarra_sola.md`, `rigid_piece.gd`,
> `hand_grip.gd`, `sockets.gd`, `character_baker.gd`, `body_view.gd` y `studio_view.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** una pieza da luz si su `"categoria"` (pack.json) está en la tabla `luces` de `agarres.json`: color, energía,
alcance y punto de donde sale. Un asset nuevo con luz = una línea en la tabla (y su categoría en el pack). Muestra: antorcha
(omni que parpadea), linterna (foco) y orbe (omni fija).
**Hecho cuando:**
1. La luz aparece al poner la pieza y desaparece al quitarla, en la vista y en el estudio.
2. Color, energía, alcance (y ángulo del foco) son los de la tabla; sale del punto; el foco mira a su dirección; «Colocar» la lleva.
3. El `.glb` de un personaje sin piezas de luz sale igual byte a byte. Reposo, malla, huesos, presets, manifiesto y formato, sin cambios.

## 2. Archivos

- Nuevo: `godot/addons/creador/piece_light.gd` (núcleo, sin interfaz). Tocados: `agarres.json` (tabla `luces` y 3 líneas en
  `manos`), `godot/app/body_view.gd` (`attach` al poner la pieza, parpadeo en `_process`), `godot/app/studio_view.gd` (copia
  en el anclaje del personaje horneado).
- Datos: `assets_3d_codex/claude_luces/generar_luces.py` → `godot/packs/claude_luces/` (3 `.glb`, 64 KB);
  `categorias_piezas.py`; `CREDITOS.md` y `godot/CREDITOS.txt`.
- Pruebas: `pruebas/godot/probar_luz_pieza.gd` (nueva) y `probar_packs.gd` (`CLAUDE_MAX_BYTES`).
- No se tocan: `pack.json` (sin campos nuevos), presets, manifiesto, formato, malla, huesos, exportador, giros de `agarres.json`.

## 3. Diseño (una frase cada decisión)

1. **Datos:** `agarres.json` → `luces.categorias.<categoria>`: `tipo` (omni/spot), `color`, `energia`, `alcance`, `punto`
   (metros, en el sitio de la pieza: el origen es su agarre), `angulo` y `direccion` (foco), `parpadeo` (fracción, 0 = fija).
   Valores PROVISIONALES.
2. **Luz hija de la malla:** así sigue a la pieza con «Colocar» y se va con ella al quitarla. Sin campo nuevo en `pack.json`.
3. **Parpadeo:** dos senos lentos, determinista; la vista hace parpadear todo el grupo `luz_pieza` (también el estudio).
4. **Estudio:** el personaje horneado lleva una copia de la luz colgada del nodo del anclaje (`<socket>_attachment/<socket>`);
   la del vivo queda oculta con él.
5. **Manos:** `manos` suma antorcha y linterna → `puno`, orbe → `esfera` (dedos 35/45/30, PROVISIONAL).
6. **Sin sombras de luz** (más barato; se pueden añadir con otro dato).

## 4. Exportación (comprobado, no hecho)

Godot 4.7.2 **sí** escribe `KHR_lights_punctual` (probado con un script: omni y foco con color, intensidad, rango y cono).
Pero el horneado (`CharacterBaker`/`GlbExporter`) solo recibe mallas de las piezas rígidas y corre en un hilo; exportar la luz
pide pasar los datos de la luz por el trabajo y colgarla del anclaje del `.glb`. Sin luces el `.glb` no cambiaría, pero toca el
exportador, y no estaba en el diseño: **propuesta aparte** (tarea nueva). Hoy la prueba exige que con antorcha puesta el `.glb`
no lleve luces, y que sin piezas de luz sea igual byte a byte.

## 5. Prueba

`probar_luz_pieza.gd`: aparece/desaparece, color, alcance y energía de la tabla, punto (medido desde el hueso; 0,1 mm
PROVISIONAL, medido 0,0000), dirección del foco (0,1° PROVISIONAL, medido 0), parpadeo dentro de su fracción, orbe fija,
«Colocar», estudio (luz horneada en su sitio; la del vivo oculta), `.glb` igual. Controles negativos: punto +0,1 m → 4 fallos;
sin color → 2; luz que no se quita → 7. `probar_packs` (límite del pack nuevo) también salta con 1 byte menos.
