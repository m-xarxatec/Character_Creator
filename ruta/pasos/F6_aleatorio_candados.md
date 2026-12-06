# F6 — Aleatorio con candados

> Ficha del 2026-12-06 (nivel: medio). Sigue a PL.5 (aleatorio simple).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** bloquear zonas para que el azar no las cambie, elegir lo atrevido que es y repetir una tirada.
**Hecho cuando:** `probar_aleatorio.gd` y `probar_plantillas.gd` dan TODO BIEN y el control negativo salta.

## 2. Nivel de modelo

**Medio.**

## 3. Archivos

- Nuevo `godot/addons/creador/random_roll.gd` (núcleo): `values()` estática, `throw()`, `repeat()`, `free_zones()`.
- `godot/app/randomizer.gd`: delega en el núcleo (la tirada simple de PL.5).
- `godot/app/zone_picker.gd`: «Fijar» por zona, deslizador «Atrevimiento», botón «Repetir tirada» (pestaña Zonas).
- `godot/app/main.gd`: `randomize_body` usa `RandomRoll`; `repeat_roll`.
- Pruebas: nueva `probar_aleatorio.gd`; `probar_plantillas.gd` (+4).
- No se toca: malla, huesos, shaders, exportación.

## 4. Diseño

- Valor = actual·(1−atrevimiento) + azar·atrevimiento, con azar en 0,2–0,8 y recortado a [0, 1]. Atrevimiento 1 = PL.5.
- El azar de cada deslizador se saca siempre en el mismo orden: un candado no mueve el resultado de los demás.
- Zonas con candado: las que el azar ya tocaba (no la cara, Complexión ni Cabeza › Tamaño). Nada de especie humana fija: salen de la tabla.
- Repetir = misma semilla, candados y atrevimiento, desde los valores de antes de la tirada.

## 5. Pruebas y controles negativos

Zona fijada no cambia; todo fijado no cambia nada; misma semilla igual; atrevimiento 0 nada y alto más que bajo; límites [0, 1]; repetir. Control: quitar el `continue` del candado y ver que salta.

## 6. Trampas

- Los lados de un deslizador de dos lados se mezclan cada uno con su valor; solo a atrevimiento 1 quedan iguales.
