# M16 — Deshacer con piezas

> Ficha del 2026-12-08 (nivel: medio). Fila M16 del listado. Escrita tras leer `app/body_editor.gd` (Deshacer, `extra`
> de F63b), `app/eyes_panel.gd`, `app/body_view.gd` (`set_piece`, `lengths_of`, `set_piece_length`),
> `app/project_io.gd` (`worn_pieces`, `wear_pieces`), `app/pieces_panel.gd`, `app/main.gd` y `app/body_actions.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** Deshacer y Rehacer también ponen y quitan piezas (prendas, pelo y accesorios) y cambian sus largos (M15).
**Hecho cuando:**
1. Poner, quitar (también la que quita otra de su ranura) y cambiar un largo es un cambio de Deshacer cada uno.
2. Deshacer y rehacer dejan las piezas puestas y sus largos **exactamente** como estaban; una pieza que vuelve trae su
   color, sus zonas, sus largos y su sitio (accesorios).
3. Abrir un proyecto (ya era un cambio) también devuelve las piezas de antes al deshacerlo.
4. Los ojos (F63b) y los deslizadores siguen igual.

## 2. Qué existe ya (reutilizar)

- `BodyEditor` (4.4, F63b): historial con `begin_change`/`end_change`, `_snapshot` y `_restore`; `extra` lo guarda
  quien lo cambia (los ojos). No se crea otro Deshacer.
- `ProjectIO.worn_pieces(view)`: las piezas puestas con todo lo suyo (como en el `.gmolde`); `wear_pieces` las pone.

## 3. Archivos

- Tocados: `app/body_editor.gd` (`watch`: estado «vivo»), `app/project_io.gd` (`undo_state`, `wear_state`; el bloque
  que viste una pieza pasa a `_dress`, sin cambiar lo que hace), `app/pieces_panel.gd` (poner, quitar y largo dentro de
  un cambio), `app/main.gd` (registra las piezas en el editor y pasa el editor a los paneles).
- Prueba nueva: `pruebas/godot/probar_deshacer_piezas.gd`.
- Documentos: listado, `PLAN.md`.
- No se tocan: núcleo (`addons/creador/`), formato del proyecto, presets, malla base, huesos, `eyes_panel.gd`, límites.

## 4. Diseño (una frase cada decisión)

1. **Estado vivo:** `editor.watch(parte, leer, poner)`; cada foto de Deshacer lee las piezas en ese momento (no se
   guardan aparte), así nunca se quedan viejas aunque cambie un color que no entra en Deshacer.
2. **Qué se guarda:** `worn_pieces` ordenado por clave (como en el proyecto; sin mallas) y, en los accesorios, su
   colocación exacta (`sitio`): los 8 números del proyecto redondean el giro y no volvía igual.
3. **Al deshacer:** se quitan las que sobran, se ponen las que faltan con todo lo suyo (`_dress`) y a las que siguen
   solo se les devuelven los largos (color o sitio de una pieza que sigue no entran en Deshacer: no se tocan).
4. **Un cambio:** el panel envuelve `set_piece` y `set_piece_length` en `begin_change`/`end_change`.
5. Una pieza que ya no se puede poner (borrada u oculta) se salta, sin error.

## 5. Prueba (`probar_deshacer_piezas.gd`, sin ventana, con `main.gd`)

- Poner `base/tights` desde el panel → deshacer: no está; rehacer: está.
- Largo de manga a 0,4 → deshacer: 1 y la malla entera (el mismo objeto); rehacer: 0,4.
- Color propio + quitar → deshacer: vuelve con su color y su largo.
- Accesorio `base/halo` movido + quitar → deshacer: vuelve en su sitio.
- En cada paso, `undo_state` igual al de antes (exacto) y los valores de los deslizadores sin cambiar.
- Control negativo: sin `"vivo"` en `BodyEditor._snapshot` → fallan «deshacer poner» y siguientes.

## 6. Riesgos

- Deshacer quitar una prenda grande la vuelve a construir (~1 s en el vestido, como ponerla).
- Un color o sitio cambiado después no entra en Deshacer; el de una pieza que se quita sí vuelve con ella.
