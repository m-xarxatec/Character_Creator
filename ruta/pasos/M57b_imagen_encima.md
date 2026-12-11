# M57b — Taller: imagen de origen encima del visor

> Ficha del 2026-12-11 (nivel: simple). Fila M57 partida en M57a… M57e (ver el listado).
> Sin cambio de formato (receta, pack, `.glb` iguales). Un solo control nuevo, pequeño.

## 1. Objetivo y «Hecho cuando»

En «Desde imagen», un botón en el visor pone la imagen de origen semitransparente encima para comparar con la pieza.
Hecho cuando el botón solo sale en ese modo y con imagen cargada, y pulsado muestra la imagen al 45 % sin atrapar el ratón.

## 2. Qué existe (revisado antes de tocar nada)

Nada igual: la «silueta» de `image_panel.gd` es la máscara del contorno, otra cosa.

## 3. Archivos

- `godot/app/taller_assets/workshop_page.gd` y `pruebas/godot/probar_superponer_imagen.gd` (nueva).
- `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.

## 4. Diseño

1. Botón «Imagen» (chip, con ayuda) en la cabecera del visor, junto a las vistas; no quita sitio al visor.
2. `TextureRect` hijo del visor, a pantalla completa, imagen centrada, `OVERLAY_ALPHA` 0,45, `MOUSE_FILTER_IGNORE`.
3. `_refresh_overlay()` (al cambiar de modo y tras cargar o abrir una imagen) decide visibilidad y textura.

## 5. Pruebas

```sh
(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_superponer_imagen.gd 2>&1 | grep -E 'FALLO|RESULTADO')
```

Control negativo: quitar `current_mode == IMAGE and` de `_refresh_overlay` → falla «en la espada no hay botón».

## 6. Revisión visual

Ver que el botón cabe en la cabecera y que la imagen se ve centrada y semitransparente (comparación aproximada).
