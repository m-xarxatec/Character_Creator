# F16 — Presets de luz

> Ficha del 2026-12-06 (nivel: simple). Solo la vista; no toca personaje, shaders ni exportación.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** presets de luz Día, Atardecer, Mazmorra, Neón y Vela, más Estudio (de serie).
**Hecho cuando:** `probar_presets_luz.gd` da TODO BIEN, `probar_ajustes` y `probar_ventana` siguen bien y el control negativo salta.

## 2. Archivos

- `godot/app/preview_light.gd`: `PRESETS` y `NAMES` (los demás ya existían desde SL.6: selector en Ajustes, guardado en `ajustes.cfg`, `BodyView.set_preview_light`).
- `pruebas/godot/probar_presets_luz.gd` (nuevo).

## 3. Diseño

- Cada preset es un diccionario (luz principal, contraluz, relleno, resplandor); 2 luces direccionales y el ambiente, sin luces nuevas.
- Mazmorra: fría, tenue, relleno casi 0. Vela: cálida, baja, relleno cálido muy bajo. Ya estaban Día, Atardecer, Noche y Neón (magenta + cian).
- El fondo no entra en el preset (sigue el tema claro/oscuro). Cambio directo, sin transición.
- Prueba: sin ventana no hay imagen, el brillo es una estimación (n·luz sobre los vértices que miran a la cámara).
