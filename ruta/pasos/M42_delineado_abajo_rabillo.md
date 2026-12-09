# M42 — Delineado abajo y rabillo

> Ficha del 2026-12-09 (nivel: medio). Fila M42 del listado. Escrita tras leer `eye_mesh.gd` (`_with_liner_rows`,
> `_support`), `eye_line.gdshader`, `eye_texture.gd` (`_line_column`), `finish_panel.gd`, `body_view.gd` (`_copy_liner`)
> y `ojos.json` (tira de arriba: 24 columnas hasta u 1,081; de abajo: 11 filas hasta 0,75 mm). No existía nada parecido.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** con el método del delineado de arriba (PO.2: filas de más apoyadas en la piel, dibujo en el shader de la
tira), engordar la línea de abajo del ojo y añadir un rabillo anime que sale de la esquina exterior.
**Hecho cuando:** con los valores de serie el dibujo es el de antes (mismo alfa en las filas y columnas de antes; las
nuevas, transparentes); «Delineado de abajo» engorda la línea de abajo; «Rabillo del delineado» saca una punta hacia
la sien que se alarga con la barra y sube con «Subida del rabillo»; los dos ojos igual; sale en el `.glb`.

## 2. Archivos

- Tocados: `godot/addons/creador/eye_line.gdshader` (uniforms `liner_lower`, `liner_wing`, `liner_wing_lift`, `wing()`),
  `eye_mesh.gd` (filas de más en las dos tiras), `eye_texture.gd` (lo mismo
  en el horneado del `.glb`), `body_material.gd` (3 claves de piel), `godot/app/finish_panel.gd` (3 barras en
  «Maquillaje de ojos»), `godot/app/body_view.gd` (copiar también a `linea_inferior_*`).
- Pruebas: nueva `pruebas/godot/probar_delineado_abajo.gd`; `probar_linea_ojo.gd` (solo la cuenta de filas de la tira de
  abajo, y el grosor medido hasta su última fila de `ojos.json`, como antes). Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: `datos/` (ni `ojos.json`), presets (al cargar, la clave que falta toma su valor de serie), manifiesto,
  formato, malla, huesos, límites existentes.

## 3. Diseño (una frase cada decisión)

1. **Línea de abajo:** su mitad de fuera × `liner_lower` (0,5 a 5,5; serie 1), como `liner_thickness` arriba.
2. **Sitio:** la tira de abajo gana `LOWER_ROWS` filas (1,1 a 3 mm) apoyadas en la piel con `_with_liner_rows`.
3. **Rabillo:** triángulo con la base sobre la línea en la esquina exterior (u de 0,94 a 1) y la punta `liner_wing`
   filas más allá del lazo (0 a 5 mm; serie 0 = sin rabillo), corrida hacia u menor `liner_wing_lift` × largo (−0,4 a
   0,8; serie 0). Va por filas y no por u > 1 porque la cola de la tira (u > 1) baja rodeando la esquina: medido,
   un rabillo por u > 1 salía hacia abajo; en la esquina las filas van hacia la sien, y u menor sube.
4. **Sitio del rabillo:** `LINER_ROWS` pasa de 4 a 8 filas (hasta 5,7 mm), apoyadas en la piel como las de PO.2.
5. **Simetría:** u va de dentro (0) a fuera (1) en los dos ojos, así que el mismo valor da el mismo rabillo.
6. **Deshacer y guardado:** son claves de piel: entran solas en el `editor.watch("acabado")` y en el proyecto.

## 4. Prueba

`(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_delineado_abajo.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')`
Y `probar_linea_ojo.gd` y `probar_pecas_maquillaje.gd` (con ventana), `probar_expresiones.gd`, `probar_acabado.gd`, `probar_hornear_piel.gd`.
Límite nuevo: `SYMMETRY_MM` 0,05 (`# PROVISIONAL`; medido 0,0006 mm).
