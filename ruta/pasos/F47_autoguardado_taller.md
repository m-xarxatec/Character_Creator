# F47 — Autoguardado del Taller

> Ficha del 2026-12-07 (nivel: medio). Sigue a F7 (su §6 dejaba el Taller pendiente).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la copia automática guarde también las piezas del Taller sin guardar y se puedan recuperar tras un cierre a la fuerza.
**Hecho cuando:** `probar_autoguardado_taller.gd` da TODO BIEN; `probar_autoguardado`, `probar_biblioteca_asset`, `probar_receta_asset`, `probar_duplicar_simetria`, `probar_ventana` y `probar_aviso_cerrar` siguen bien; los controles negativos saltan.

## 2. Nivel de modelo

**Medio.**

## 3. Archivos

- Nuevo `godot/addons/creador/taller_assets/workshop_autosave.gd` (núcleo): `encode`, `save` (temporal y renombrar), `pending`, `clear`.
- `godot/app/taller_assets/workshop_page.gd`: `autosave(folder)`, `recover_autosave(folder)`.
- `godot/app/body_actions.gd`: `discard_autosave()` borra también la copia del Taller.
- `godot/app/main.gd`: el tic llama a las dos copias; el aviso de recuperar nombra lo que hay (mismo diálogo).
- Nueva prueba `pruebas/godot/probar_autoguardado_taller.gd`.
- No se toca: `autosave.gd`, malla, huesos, exportación, formato de la biblioteca, límites de pruebas.

## 4. Diseño

- Misma carpeta y mismo temporizador que F7, **archivos aparte**: `autoguardado_taller.json` (+ `autoguardado_taller.png`).
- Solo se escribe si el Taller tiene cambios sin guardar (`has_changes()`, que ya solo es cierto si se ha editado algo). Guarda la receta de la espada y/o, de la imagen: valores, ajustes, contorno y origen (archivo y sha256).
- **Imagen:** el PNG original se copia solo cuando cambia su sha256 (los demás tics solo reescriben el JSON, de unos KB). Sin PNG (pieza reabierta sin su imagen) se recupera igual, con «no disponible», como en TA.5b.
- **Recuperar:** deja la pieza abierta como sin guardar y sin ruta (`open_pieces` vacío); no escribe en la biblioteca. La copia se queda hasta guardar o descartar (así otro cierre a la fuerza no la pierde).
- **Borrado:** el tic sin cambios borra la copia si ya se escribió en esta sesión (cubre guardar, abrir otra pieza o restablecer); salir normal y «Descartar» del aviso usan `discard_autosave()`.
- El aviso es el diálogo de F7 con texto «¿Recuperar lo que había sin guardar?» y una línea por cosa.

## 5. Pruebas y controles negativos

Con cambios escribe; sin cambios no; sin cambios nuevos no repite; el PNG no se reescribe; recuperar deja la misma receta/contorno sin ruta y sin tocar la biblioteca; guardar y descartar borran; temporal a medias, texto roto y copia vacía no se ofrecen; el personaje sigue igual. Controles: quitar `has_changes`, quitar el `clear` o dejar un `id` al recuperar.

## 6. Trampas

- Camiseta no tiene generador: no entra.
- Un cierre con `get_tree().quit()` directo dejaría la copia (igual que F7).
