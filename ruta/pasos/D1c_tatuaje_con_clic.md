# D1c — Colocar un tatuaje con un clic en el cuerpo

> Ficha del 2026-12-14 (nivel: medio). Fila D1c del listado; idea apuntada en `PO3_tatuajes.md` §2 («PO.3c»).
> Escrita tras leer `PO3_tatuajes.md` §5, `tattoo_paint.gd` (`base_of`, `anchor`, `footprint`, `RAY`, `FADE`),
> `tattoo_panel.gd` (cabecera, `SLIDERS`, `_add`, `_set_key`), `zone_ray.gd` (`nearest_vertex`), `body_view.gd`
> (`_gui_input`, `point_at`, `zone_at`, `set_touch_zones`) y `place_row.gd` (precedente: apaga «Tocar zonas»).
> Hecho el 2026-12-14.

## 1. Objetivo y «Hecho cuando»

En la sección «Tatuajes», un botón «Colocar con clic»: el siguiente clic sobre el cuerpo lleva ahí el tatuaje elegido
(zona, Horizontal y Vertical), sin tocar las barras.
**Hecho cuando:**
1. Un clic sobre la piel cerca de una zona pone el tatuaje con su centro en ese punto (error ≤ 1 cm, aprobado el 2026-12-14),
   con la pose y las formas que tenga el personaje en ese momento.
2. Un clic lejos de toda zona, o fuera del cuerpo, no cambia nada y lo dice en el panel («Ahí no hay zona de tatuaje»).
3. Un clic = un paso de Deshacer. Mientras el modo está encendido, el clic no salta a otra pestaña (`zone_touched`).
4. Sin usar el botón, todo funciona igual que hoy (mismo preset y mismo `.glb`).

## 2. Qué ya está y qué no entra

- **Ya está:** el rayo al cuerpo con la pose de ahora (`ZoneRay.nearest_vertex`, IU.7a/F13), el ancla de cada zona
  sobre la malla base en reposo (`TattooPaint.anchor`: centro `c`, normal `n`, arriba `u`, derecha `r`) y el
  tatuaje medido en `x`, `y` sobre ese plano (±0,2 m).
- **Clave:** el vértice que da el rayo es el mismo índice en la malla base en reposo (`base["p"]`), así que el clic
  sobre el cuerpo posado o deformado se traduce a la malla base sin deshacer pose ni formas.
- **No entra:** arrastrar el tatuaje por la piel (sería una idea al listado); girar o escalar con el ratón; vista
  previa al pasar el ratón; el Estudio.

## 3. Decisiones (aprobadas por el usuario el 2026-12-14: P1-A, P2-A y P3-A)

- **P1. Qué mueve el clic.** A) el tatuaje elegido en la lista; si no hay ninguno, añade uno nuevo con el diseño de
  partida (recomendada). B) siempre añade uno nuevo.
- **P2. Cuánto dura el modo.** A) un solo clic y se apaga solo; Esc o volver a pulsar el botón lo cancelan
  (recomendada). B) sigue encendido hasta que se apague a mano.
- **P3. Qué zona elige.** A) la del ancla más cercana al punto, entre las que lo tienen a ≤ 0,2 m en su plano, a
  ≤ 5 cm de profundidad y con una normal a menos de 60° de la suya (recomendada; los mismos 60° que `FADE`).
  B) la zona por hueso de mayor peso del vértice (como «Tocar zonas»): más simple, pero las zonas de tatuaje no son
  una por hueso (pecho y vientre, espalda alta y baja, caras…).

## 4. Archivos

- `godot/addons/creador/tattoo_paint.gd` (núcleo, sin interfaz): `static func place_at(base, zones, vertex) ->
  Dictionary`: `{"zona", "x", "y"}` o `{}`. Con P3-A: para cada zona con ancla, `d = p − c`; vale si `|d·n| ≤ DEPTH`,
  `|d·r|` y `|d·u|` ≤ 0,2 y `normal(p)·n ≥ FADE[1]`; gana la de menor `|d|`; `x = d·r`, `y = d·u`. Constante nueva
  `PLACE_DEPTH := 0.05` (aprobado el 2026-12-14).
- `godot/app/body_view.gd`: `var skin_click := Callable()`. Si es válido, un clic sin arrastrar (el mismo
  `CLICK_SLOP` de `_gui_input`) llama `skin_click.call(vertex)` con `zone_ray.nearest_vertex` (−1 si no toca) y no
  emite `zone_touched`; funciona aunque «Tocar zonas» esté apagado. Con el espejo de la vista, igual que `zone_at`.
- `godot/app/tattoo_panel.gd`: botón conmutable «Colocar con clic» (con ayuda) bajo «Zona»; al encenderlo pone
  `view.skin_click`; al hacer clic: `place_at` → zona, `x`, `y` en un solo cambio de Deshacer (`editor.watch`
  «tatuajes», como `_set_key`), refresca zona y barras, pinta y apaga el modo (P2-A). Se apaga también con Esc, al
  cerrar la sección o al cambiar de tatuaje. Texto de aviso si `place_at` da `{}`.
- Prueba nueva `pruebas/godot/probar_tatuaje_clic.gd` (sin ventana). No se tocan: el preset, `.glb`, `.tres`,
  `zonas.json`, la capa ni el shader.

## 5. Prueba (`probar_tatuaje_clic.gd`)

- Núcleo: para cada zona, el vértice más cercano a su ancla **que mira hacia fuera** da esa zona con `|x|`, `|y|`
  ≤ 1 cm (aprobado el 2026-12-14; en ojos y boca el más cercano es el de dentro, que un clic no toca); un vértice a 5 cm a la
  derecha y 3 cm arriba del ancla de la **espalda alta** da `x` ≈ 0,05 e `y` ≈ 0,03 (±1 cm; en el antebrazo, redondo,
  ese punto cae fuera de la piel); la planta del pie da `{}`.
- Medido (2026-12-14): ancla de cada zona, el más lejos a 9,6 mm (`puente`); espalda, x 50,2 mm, y 28,7 mm; clic con
  pose y Altura, 0 mm.
- Pose y formas: con el antebrazo girado y Altura cambiada, el vértice del ancla del antebrazo (rayo desde la cámara
  hacia su posición posada) da la misma zona y `x`, `y` ≈ 0.
- Panel: con el modo encendido, `skin_click` con ese vértice cambia zona, `x` e `y` del tatuaje elegido, deja un
  paso de Deshacer (Ctrl+Z vuelve a los de antes) y apaga el modo; con −1 no cambia nada y sale el aviso; con el modo
  encendido no se emite `zone_touched`.
- Pasan también `probar_tatuajes.gd` y `probar_tatuajes_panel.gd`.
- Control negativo: en `place_at`, cambiar `d·u` por `d·r` en `y` → fallan el vértice desplazado y el ancla de `puente`.
