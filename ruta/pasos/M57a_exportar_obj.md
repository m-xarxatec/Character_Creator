# M57a — Exportar la pieza del Taller a OBJ

> Ficha del 2026-12-11 (nivel: simple). Fila M57 partida en M57a… M57e (ver el listado).
> Sin cambio de formato (receta, pack, `.glb` iguales) y sin controles nuevos.

## 1. Objetivo y «Hecho cuando»

El botón «Exportar» del Taller también escribe `.obj` (con su `.mtl` y, si la pieza lleva el dibujo, su `.png`).
Hecho cuando la espada y una pieza de imagen salen en OBJ con las mismas posiciones y caras que la malla, las caras
mirando hacia fuera, un material por región y el `.glb` sigue saliendo igual.

## 2. Qué existe (revisado antes de tocar nada)

- Contador de triángulos: ya existe (TA.3c, `_describe` en `workshop_page.gd`).
- Miniaturas automáticas: ya existen al guardar (TA.5b, `asset_thumbnail.gd`).
- Exportar: `request_export` / `export_piece` en `workshop_page.gd` y `AssetStore.export_glb`; el diálogo solo
  tiene el filtro `*.glb`. Solo existe donde `Platform.can("exportar_glb")` (M50): OBJ sigue esa misma regla.

## 3. Archivos

- Crear `godot/addons/creador/taller_assets/obj_export.gd` y `pruebas/godot/probar_exportar_obj.gd`.
- Cambiar `godot/app/taller_assets/workshop_page.gd` (filtro `*.obj` en el diálogo y elegir por extensión).
- `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.
- No se toca: `asset_store.gd`, receta, pack, `.glb`.

## 4. Diseño

1. `ObjExport.write(malla, ruta) -> String` ("" o el motivo). Un `o pieza`, y por superficie `g`/`usemtl` con su
   nombre de región; `v`, `vn` y `vt` (si hay UV) con índices propios de cada superficie desplazados.
2. Godot dibuja de frente las caras en sentido horario; OBJ, en antihorario: cada triángulo se escribe (a, c, b).
3. V de la UV: OBJ la quiere hacia arriba → `vt u 1-v`.
4. `.mtl` al lado, mismo nombre: `Kd` del `albedo_color`; con `albedo_texture`, `map_Kd <nombre>_<región>.png`
   guardado al lado.
5. `export_piece` elige por extensión: `.glb` → `store.export_glb`, `.obj` → `ObjExport.write`. La ruta dentro de la
   biblioteca se rechaza igual que en `.glb`.

## 5. Pruebas

```sh
(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_exportar_obj.gd 2>&1 | grep -E 'FALLO|RESULTADO')
```

Espada y pieza de imagen con dibujo: número de `v`/`f` = vértices y triángulos; volumen con signo de las caras del
OBJ > 0 (caras hacia fuera); un `usemtl` por superficie; el `.mtl` y el `.png` existen; `vt` de un punto rojo con
V invertida. Control negativo: escribir (a, b, c) → falla «caras hacia fuera».

## 6. Revisión visual

Abrir el `.obj` exportado en Blender (o cualquier visor) y ver que la pieza, sus colores y el dibujo están bien.
