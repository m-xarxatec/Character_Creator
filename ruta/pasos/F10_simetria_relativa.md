# F10 — Simetría relativa

> Ficha del 2026-12-06 (nivel: simple). Sigue a F8.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** al mover un lado de un par izquierda/derecha, el otro se mueve lo mismo y conserva la diferencia que ya tenían (izq. 0,6 y der. 0,5; izq. a 0,7 → der. 0,6).
**Hecho cuando:** `probar_simetria_relativa.gd` da TODO BIEN, `probar_edicion.gd`, `probar_panel.gd` y `probar_ventana.gd` siguen bien y el control negativo salta.

## 2. Nivel de modelo

**Simple.**

## 3. Archivos

- `godot/addons/creador/shape_weights.gd` (núcleo): `set_value(..., symmetry, relative := false)`.
- `godot/app/body_editor.gd`: campo `relative` y lo pasa al núcleo.
- `godot/app/slider_panel.gd`: casilla «Mantener la diferencia» bajo «Simetría».
- Prueba nueva `pruebas/godot/probar_simetria_relativa.gd`; `probar_panel.gd` gana 3 comprobaciones.
- No se toca: malla, huesos, shaders, exportación, formato `.gmolde`.

## 4. Diseño

- Delta = nuevo − viejo del lado movido (ya recortado a [0, 1]); el otro lado += delta, recortado a [0, 1]. Sin lista de pares: usa el emparejamiento `_l`/`_r` que ya hay (Forma y Proporción).
- Modos: Simetría desmarcada = No; marcada = Copiar (como hoy); marcada + «Mantener la diferencia» = Relativa. La casilla se desactiva sin Simetría.
- En Relativa las dos filas se ven (hay que ver la diferencia); en Copiar sigue una sola fila « ⇆». Al quitar Relativa con lados distintos sale el mismo aviso de Simetría (Mantener / Igualar).
- Deshacer: `BodyEditor.set_value` guarda el estado entero, así que los dos lados se deshacen en un paso (también un arrastre).
- Guardado: la simetría hoy no se guarda en el `.gmolde`, así que el modo tampoco (empieza en Copiar al abrir). Si algún día se guarda, irá con el mismo patrón y viajará en el código de F8.

## 5. Pruebas y controles negativos

Ejemplo del enunciado; la diferencia se conserva en los dos sentidos; límites (se queda en 0 o 1); valor movido recortado; NaN; modo Copiar y sin simetría sin cambios; deshacer/rehacer/arrastre; todos los pares con `lados=2`. Control: copiar en vez de sumar el delta (saltan 9 comprobaciones).

## 6. Trampas

- Si el otro lado choca con 0 o 1, se queda en el límite y la diferencia se pierde solo ahí (no se recupera al volver).
