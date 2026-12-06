# F11 — Exportar en lote

> Ficha del 2026-12-06 (nivel: medio). Sigue a F10. Usa el azar de F6 y el exportador que ya hay.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** sacar de una vez de 1 a 100 personajes aleatorios en `.glb`, desde el personaje de ahora, respetando candados y atrevimiento.
**Hecho cuando:** `probar_exportar_lote.gd` da TODO BIEN (3 `.glb`, distintos entre sí, repetibles, zona con candado igual, personaje actual intacto, cancelar a mitad), `probar_exportar_hilo.gd` y `probar_ventana.gd` siguen bien y el control negativo salta.

## 2. Nivel de modelo

**Medio.**

## 3. Archivos

- `godot/addons/creador/batch_export.gd` (núcleo, nuevo): plan del lote y bucle de exportar, sin conocer la interfaz.
- `godot/app/batch_dialog.gd` (nuevo): el diálogo «Exportar en lote…» (cantidad, carpeta, semilla, progreso, cancelar).
- `godot/app/body_actions.gd`: `export_in_thread(path)` (las mismas tres partes que `_on_file_selected`, sin aviso por archivo).
- `godot/app/main.gd`: crea el diálogo y su botón en la barra de abajo.
- Prueba nueva `pruebas/godot/probar_exportar_lote.gd`.
- No se toca: `GlbExporter`, malla, huesos, shaders, `RandomRoll`, formato `.gmolde`.

## 4. Diseño

- Personaje `i` (1 a N) usa la semilla `inicial + i` con `RandomRoll.values(base, sliders, rng, candados, atrevimiento)`; todos parten del personaje actual (no encadenados). Mismo lote = mismos personajes.
- Archivo `lote_<semilla inicial>_<i en 3 cifras>.glb` (y su `.tres` al lado, como el exportador). Si el `.glb` ya existe se salta y se cuenta en el resumen (nunca se sobrescribe).
- `BatchExport.run(items, apply, export, restore)` (corrutina): por cada item llama a `apply(values)`, espera `export(path)` (que devuelve un `Error`) y emite `progress`. `cancel()` para antes del siguiente (el que está en marcha termina). Siempre llama a `restore()` al final, también al cancelar.
- La interfaz pone `apply` = `view.set_values(copia)`, `export` = `BodyActions.export_in_thread` (hilo, la ventana sigue viva) y `restore` = volver a los valores y la referencia de antes. El editor no se toca: ni Deshacer ni «cambios sin guardar» cambian.
- Cantidad limitada a 1–100; la carpeta se crea si no existe. Carpeta por defecto: la última usada y, si no hay, `user://exportados/` (propia, separada de `user://proyectos` y del autoguardado).

## 5. Pruebas y controles negativos

3 archivos; distintos (sha256); repetir da los mismos; zona con candado igual en los 3 y los valores aplicados a la vista son los del plan; personaje actual igual (valores y referencia); cancelar a mitad deja los ya exportados; no sobrescribe; el del diálogo (con hilo) sale byte a byte como el síncrono; cada `.glb` pasa las comprobaciones que ya existen (`CharacterChecks`). Controles: misma semilla para todos, no restaurar.

## 6. Trampas

- `view.set_values` guarda la referencia del diccionario: pasar siempre copias.
- Los candados y el atrevimiento se leen al pulsar «Empezar», no durante.
