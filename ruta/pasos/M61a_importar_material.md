# M61a — Importar un `.json` de material

> Ficha del 2026-12-11 (nivel: simple). Fila M61 partida en M61a (esta), M61b (más de 8 zonas) y M61c (zonas pintadas).
> Sin cambio de formato: se lee el mismo `.json` que ya escribe «Guardar» (`user://materiales/<id>.json`).

## 1. Objetivo y «Hecho cuando»

Un botón «Importar…» en el editor de materiales añade a «tus materiales» los de un `.json` de otra persona.
Hecho cuando un material guardado en una biblioteca se importa en otra con sus valores, nunca pisa uno existente y un
archivo que no es de materiales da un aviso sin importar nada.

## 2. Qué existe (revisado antes de tocar nada)

- Guardar materiales propios en `.json`: ya existe (`MaterialLibrary.save`, MZ.1). No hay botón de exportar: el archivo
  ya es el `.json` compartible (carpeta `user://materiales/`).
- Importar de un proyecto (`add_from_project`): solo para el `.gmolde`, sin elegir archivo.
- Importar un `.json` suelto: no existía. «Como pieza» se entiende como «material propio» (las piezas llevan materiales).

## 3. Archivos

- `godot/addons/creador/material_library.gd` (`import_file`, `_safe_id`).
- `godot/app/material_editor.gd` (botón «Importar…», `FileDialog`, `import_file`).
- Nueva `pruebas/godot/probar_importar_material.gd`.
- `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.

## 4. Diseño

1. `import_file(ruta) -> {ids, warnings}`: lee, exige `formato` y `materiales`, y añade cada uno como propio.
2. El id se limpia a `[a-z0-9_]` (va en un nombre de archivo: sin `../`) y, si existe, toma uno libre.
3. Límites `# PROVISIONAL`: 256 KB y 50 materiales por archivo.
4. El editor elige el primero importado y avisa con `saved`, para que lo demás se refresque.

## 5. Pruebas

```sh
(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_importar_material.gd 2>&1 | grep -E 'FALLO|RESULTADO')
```
Control negativo: quitar `_safe_id` en `import_file` hace saltar «el id raro se limpia».
