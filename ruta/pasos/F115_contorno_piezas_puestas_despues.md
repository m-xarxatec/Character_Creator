# F115 — Contorno elegido en las piezas puestas después

> Ficha del 2026-12-14 (nivel: simple). Fila F115 del listado; visto al escribir la ficha D2c (§5) y medido con un
> script suelto: con el contorno de «piezas» en rojo, `set_piece` de `base/tights` y `base/cuernos` deja su
> `outline_color` en el del estilo (0,07, 0,05, 0,06); el pelo `base/hair` sí sale rojo (`_copy_band`).

## 1. Objetivo y «Hecho cuando»

Una prenda o un accesorio que se pone después de elegir los colores de contorno (M70) sale con los colores elegidos,
no con los del estilo. Pasa al ponerlos a mano, al abrir un `.gmolde` (`PresetFile.apply` y luego
`ProjectIO.wear_pieces`) y con los personajes traídos al Estudio (`StudioCast`).
**Hecho cuando:** tras elegir el contorno de «piezas», poner una prenda y un accesorio los deja con ese color; sin
colores elegidos, como hoy (los del estilo).

## 2. Archivos

- `godot/app/body_view.gd`, en `set_piece`: tras `_copy_line(mesh)` de la prenda y tras `_copy_line(meshes[k])` del
  accesorio, `BodyMaterial.set_line_zone(<malla>, "piezas", BodyMaterial.line_colors_of(species.mesh))`, igual que
  ya hace `set_piercings`.
- `pruebas/godot/probar_contorno_personaje.gd`: al final, el principal con el contorno de «piezas» en rojo, se ponen
  `base/tights` y `base/cuernos`; dos comprobaciones nuevas (la cuenta de comprobaciones pasa de 7 a 9).
- No se tocan: `studio_cast.gd`, `preset_file.gd`, `project_io.gd` ni ningún límite.

## 3. Prueba

`(ulimit -v 4000000; timeout 200 godot --headless --path pruebas/godot -s probar_contorno_personaje.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')`
y `probar_contorno_color.gd`. Control negativo: quitar la línea nueva de la prenda → «la prenda puesta después lleva
el contorno elegido» da FALLO.
