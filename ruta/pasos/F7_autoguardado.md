# F7 — Autoguardado

> Ficha del 2026-12-06 (nivel: medio). Sigue a P.4 (aviso al cerrar).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** guardar una copia sola del personaje en una carpeta propia y recuperarla si el programa se cierra de golpe.
**Hecho cuando:** `probar_autoguardado.gd` da TODO BIEN, `probar_aviso_cerrar.gd` y `probar_ventana.gd` siguen bien y el control negativo salta.

## 2. Nivel de modelo

**Medio.**

## 3. Archivos

- Nuevo `godot/addons/creador/autosave.gd` (núcleo): `save()` segura (temporal y renombrar), `pending()`, `clear()`, `needs_save()`.
- `godot/app/body_actions.gd`: `autosave()`, `recover()`, `quit()`, `discard_autosave()`; `open_preset(path, remember)`.
- `godot/app/main.gd`: temporizador, diálogo «¿Recuperar el personaje sin guardar?», salir pasa por `body_actions.quit()`.
- Prueba nueva `pruebas/godot/probar_autoguardado.gd`.
- No se toca: malla, huesos, shaders, exportación, formato `.gmolde`.

## 4. Diseño

- Carpeta propia `user://autoguardado/`, distinta de proyectos (`user://proyectos`) y de exportación.
- Mismo formato `.gmolde` (ProjectIO.build + ProjectFile.to_text). Una sola copia: `autoguardado.gmolde`.
- Cada 120 s, solo con cambios sin guardar y distintos de la última copia.
- Escritura: `autoguardado.gmolde.tmp` y luego renombrar. Solo la copia final se ofrece.
- Cierre normal (guardar y salir, salir sin guardar, salir sin cambios) borra la copia. Al abrir, si hay copia: Recuperar / Descartar (antes de la pantalla de inicio).
- Recuperar deja el personaje sin nombre y «con cambios», y no entra en los recientes.

## 5. Pruebas y controles negativos

Sin cambios no guarda; guarda y recupera el mismo personaje; cierre normal borra; temporal a medias no se ofrece; no toca fuera de su carpeta. Control: quitar el borrado en `Autosave.clear` y ver que salta.

## 6. Trampas

- Las pruebas usan una carpeta temporal (`autosave_folder`), nunca los datos reales.
- El Taller (piezas sin guardar) NO entra: pendiente.
- Un cierre por `get_tree().quit()` directo (fuera de `body_actions.quit()`) dejaría la copia.
