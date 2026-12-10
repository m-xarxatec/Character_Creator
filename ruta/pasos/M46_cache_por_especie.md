# M46 — Varios personajes a la vez: caché del mapa del cuerpo por especie

Nivel: medio. Ficha del 2026-12-10, escrita tras leer `addons/creador/body_fit.gd`, `species_data.gd`,
`app/body_view.gd` (línea 829) y `pruebas/godot/probar_mapa_cuerpo.gd`. No toca M21 (memoria).

## Causa
`BodyFit` guarda una sola caché (§5.6 de `mp_mapa_cuerpo.md`) ligada a la malla del cuerpo con un `WeakRef`. Cada
personaje carga su `SpeciesData` y tiene su propia `ArrayMesh` (mismo `cuerpo.glb`, comprobado por sha256): al poner
una pieza con mapa en otro personaje, la caché se rehace aunque sea la misma especie.

## Diseño
- `body_fit.gd`: `_cache` pasa a `_caches` (clave → caché). `fit` y `fit_file` aceptan `species := ""` al final.
  - Con especie: la caché es la de esa clave, para cualquier malla con los mismos vértices y formas (si no casan, se
    rehace). Sin especie (`""`): como antes, ligada a la malla.
  - `static var builds` cuenta las construcciones (para la prueba). `clear_cache()` las suelta todas.
  - Un `Mutex` en `_cache_for` (buscar o construir): hoy solo se llama desde el hilo principal; así es seguro si un
    día se llama desde otro hilo (el `.glb` de M43 no usa `BodyFit`). El trabajo del fit solo lee la caché.
- `app/body_view.gd`: pasa `species.folder` (la carpeta de la especie es su id). El núcleo no nombra la interfaz.

## Archivos
`godot/addons/creador/body_fit.gd`, `godot/app/body_view.gd` (1 línea), nueva `pruebas/godot/probar_cache_especie.gd`.
No se tocan: presets, manifiesto, formato, malla base, huesos, límites existentes.

## Prueba
`probar_cache_especie.gd` (sin ventana): dos `SpeciesData` de `datos/humana` (mallas distintas); la misma pieza
(`mapa_fixtures.cloth8`) en los dos con la especie → 1 construcción y las mismas formas que sin compartir; otra
clave construye otra. Mide el tiempo del 1.º y del 2.º fit. Control negativo: sin la clave en `_cache_for`, salta.
