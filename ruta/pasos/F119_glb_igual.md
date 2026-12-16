# F119 — El `.glb` con pelo sale igual cada vez

> Ficha del 2026-12-16 (nivel: simple). Rama `trabajo-b`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** dos exportaciones iguales dan el mismo `.glb`, byte a byte.
**Hecho cuando:** exportar dos veces el mismo personaje con peinado da el mismo sha256, sin quitar nada a mano, y el
`.glb` no lleva ningún nodo `PhysicalBoneSimulator3D`.

## 2. Archivos

- `godot/addons/creador/glb_exporter.gd` (`write_prepare`).
- Prueba nueva: `pruebas/godot/probar_glb_igual.gd`.
- Listado (F119), `PLAN.md`.

## 3. Diseño

Causa (medida): `HairScene.measure` mete el personaje en el árbol y el `Skeleton3D` crea un hijo interno
`PhysicalBoneSimulator3D` (compatibilidad de Godot) con nombre automático `@PhysicalBoneSimulator3D@<n>`; `GLTFDocument`
lo exporta como nodo `_PhysicalBoneSimulator3D_<n>`. En `write_prepare`, antes de `append_from_scene`, se libera todo
`PhysicalBoneSimulator3D` sin hijos (sin huesos físicos no hace nada). Las pruebas viejas que quitan ese número siguen
valiendo (no se tocan).

## 4. Prueba

`probar_glb_igual.gd`: con `makehuman/long01`, exporta dos veces como el editor; mismo sha256 y ningún nodo con
«PhysicalBoneSimulator3D» en el JSON. Detecta el fallo: sin el arreglo, fallan las dos comprobaciones.
