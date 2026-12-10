# M51 — Cerrar el Taller (TA.10 y TA.11)

> Ficha del 2026-12-10 (nivel: medio). Fila M51 del listado. No había ficha TA.10/TA.11 antes: esta es la ficha.

## 1. Objetivo y «Hecho cuando»

Que todo error del Taller se vea con un mensaje en español, que los límites estén en constantes con nombre, y que
quede documentado y resumido. Hecho cuando: cada camino de error tiene su mensaje y una prueba que lo provoca.

## 2. Revisión (hecha antes de tocar nada)

- Con mensaje y prueba ya: PNG dañado o que no es PNG, de más de 256 MB, de más de 4096 px, sin silueta, contorno
  que se cruza, espada que no se genera, guardar (nombre repetido o no válido), abrir pieza dañada, borrar,
  duplicar, exportar (fuera de `.glb`, dentro de la biblioteca, sin pieza). Límites ya con constantes:
  `MAX_SOURCE_SIDE`, `MAX_VERTICES`, `MIN_AREA` (image_mask.gd), `MAX_FILE_BYTES` (image_source.gd), `MAX_NAME`,
  `MAX_EDIT_BYTES` (asset_store.gd), `MIN_SCALE`/`MAX_SCALE` (asset_recipe.gd). **No se tocan.**
- Callaban: (a) la copia automática del Taller que no se puede escribir; (b) la copia que no se puede recuperar.
  Ambas salen ahora en el texto de estado del Taller (`pending`), sin interfaz nueva.

## 3. Archivos

- `godot/app/taller_assets/workshop_page.gd` (solo `autosave` y `recover_autosave`; no tocar lo de M50).
- `pruebas/godot/probar_errores_taller.gd` (nuevo).
- `README.md` (sección corta), `PLAN.md`, `GameMolde listado de tareas.md`, `revision-visual.md`.

## 4. Informe final del Taller (TA.11)

Una fila en `PLAN.md`: qué hace el Taller, sus límites y sus pruebas. Nada más. Sin límites nuevos.
