# F66 — ERROR de `add_child` en la autoprueba

> Ficha del 2026-12-08 (nivel: simple). Fila F66 del listado. Visto en M9.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la autoprueba no muestre «Parent node is busy setting up children, `add_child()` failed».
**Hecho cuando:** la autoprueba sale sin ese ERROR; el `.tscn` exportado sale idéntico (byte a byte); pasan
`probar_exportar` y `probar_pelo_proyecto_vacio` (la escena exportada de F40).

## 2. Causa

`ExportScene.read` (F40) metía una copia del esqueleto en `root` para hornear la animación. La autoprueba exporta
dentro de la `_ready` de la ventana, cuando la raíz aún está montando hijos: `add_child` falla. Sale desde F40
(commit `df281a3`). El horneado no necesita el árbol: sin él el `.tscn` sale idéntico.

## 3. Archivos

- Tocados: `godot/addons/creador/export_scene.gd` (quitar el `add_child`; `copy.free()` sigue),
  `pruebas/godot/probar_pelo_proyecto_vacio.gd` (comprobación F66 con control negativo).
- No se tocan: límites, exportador, formato.

## 4. Pruebas

Autoprueba sin ERROR; `probar_exportar`; `probar_pelo_proyecto_vacio`. Control: con `root.add_child` de vuelta, F66 da FALLO.
