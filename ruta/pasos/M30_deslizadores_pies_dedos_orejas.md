# M30 — Más deslizadores de cuerpo: pies, dedos y orejas

> Ficha del 2026-12-09 (nivel: simple). Fila M30 del listado. Escrita tras leer `deslizadores.csv`, las formas de
> `cuerpo.glb` (396, sus nombres), `proportions.gd`, `character_updater.gd`, `preset.gd` (valores que faltan = neutro),
> `random_roll.gd`, `blender/exportar_datos.py` (`shape_specs`: solo filas Forma), los targets de MPFB 2.0.18
> (`ears/`, `feet/`, `hands/`) y las pruebas que cuentan filas.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** más control de pies y dedos sin regenerar `datos/` ni añadir formas ni huesos.
**Hecho cuando:**
1. Zona Pies: barra «Dedos» (`toe_size`, Proporción, escala del hueso `Toes`, ×0,8 a ×1,2, dos lados).
2. Zona Dedos: barra «Pulgar» (`thumb_size`, Proporción, escala de `ThumbMetacarpal` y sus hijos, ×0,8 a ×1,2, dos lados).
3. Entran en Deshacer, simetría, Restablecer zona, al azar y preset (todo genérico por fila; los presets viejos los
   leen en neutro).
4. El `.glb` exportado los lleva horneados: huesos con escala 1, malla igual que en memoria.

## 2. Qué ya está y qué no entra

- **Ya está:** pies (Tamaño), dedos (Largo, Grosor, Separación), orejas (Tamaño, Forma, Despegadas). Todos los targets
  de dedos de MakeHuman ya se usan. En la malla no hay ninguna forma de pies, dedos u orejas sin deslizador (las 266
  formas sin fila son correcciones y expresiones).
- **No entra (pide Blender, PARA):** orejas (no tienen hueso) y forma del pie (ancho, largo, tobillo). Ver §6.

## 3. Archivos

- Datos: `godot/datos/humana/deslizadores.csv` (2 filas, tras `finger_spread` y tras `foot_size`);
  `godot/datos/humana/manifiesto.json` (solo el sha256 del CSV; `version` sigue en 3: el formato no cambia).
- Interfaz: `godot/app/textos/ayuda_deslizadores.csv` (2 ayudas).
- Pruebas (solo números y casos; cuentas aprobadas por el usuario el 2026-12-09): `probar_carga.gd` (66 → 68 filas), `probar_panel.gd` (73 → 77 filas),
  `probar_proporciones.gd` (6 → 10 valores; casos de `toe_size` y `thumb_size`), `probar_edicion.gd` (Deshacer),
  `probar_exportar.gd` (`al_azar` con los dos nuevos).
- Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: código del núcleo y de la interfaz, `cuerpo.glb`, `articulaciones.json`, presets, huesos, límites.

## 4. Diseño

Filas nuevas (mismo formato que `hand_size`):
`thumb_size,Dedos,Pulgar,Proporción,escala:ThumbMetacarpal=0.8,escala:ThumbMetacarpal=1.2,2,0.5`
`toe_size,Pies,Dedos,Proporción,escala:Toes=0.8,escala:Toes=1.2,2,0.5`

Medido (scratch, Godot 4.7.2): `Toes` ×1,2 mueve 939 vértices, máx. 14,4 mm, y baja el suelo 1,5 mm (Tamaño de pie
×1,2 ya lo baja 13,8 mm). `ThumbMetacarpal` ×1,2 mueve 310 vértices, máx. 18,8 mm.

## 5. Prueba

- `probar_proporciones`: 10 valores; `toe_size_l` 0 → `LeftToes` ×0,8, el pie y el otro lado igual; `thumb_size_r` 1 →
  pulgar dcho. ×1,2 (metacarpo → distal), índice y otro pulgar igual.
- `probar_edicion`: mover los dos nuevos y deshacer los devuelve.
- `probar_exportar`: `al_azar` con `toe_size_l` y `thumb_size_r`; huesos, anclajes y malla iguales que en memoria.
- `probar_carga`, `probar_panel`; `pruebas/fase_2/probar_deslizadores.py` (valida hueso humanoide y rango).
- Control negativo: `escala:Toes` → `escala:Foot` en la fila → falla el caso de `toe_size_l`.

## 6. Lo que pediría Blender (no se hace sin OK)

Formas de MakeHuman (CC0) que no se usan: pies `l/r-foot-scale-horiz` (ancho), `l/r-foot-scale-depth` (largo),
`measure-ankle-circ` (tobillo); orejas `l/r-ear-lobe`, `l/r-ear-rot-backward/forward`, `l/r-ear-flap`, etc.
Pies (ancho + largo de dos lados = 8, tobillo = 2) + 3 de orejas de un lado (6) = 16 formas: 396 → 412, `cuerpo.glb`
de 28,7 a ~29,9 MB, ~+21 MB de memoria (1,3 MB por forma, M21). Toca `exportar_datos.py` sin código nuevo (filas),
regenerar `datos/`, manifiesto, `probar_carga` (396 aprobado) y las pruebas de fase 2.

## 7. Trampas

- Insertar las filas dentro de su zona: el orden de zonas sale del CSV.
- El CSV va con sha256 en el manifiesto: si no se actualiza, no carga nada.

## 8. Juicio visual

Dedos de los pies y pulgar al mínimo y al máximo, descalzo y con zapatos: ¿se ve natural? Lo juzga el responsable.
