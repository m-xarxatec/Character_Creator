# F103 — probar_tema en rojo (colores a mano fuera de tema/)

Nivel: simple. Archivos: `pruebas/godot/probar_tema.gd`, `godot/app/{body_view,main,material_editor,tattoo_panel}.gd` (solo un comentario).

- Aprobado (2026-12-11): los 25 sitios restantes son datos 3D, no interfaz.
- `preview_light.gd` entero va a `LOOSE_COLOR_EXCEPTIONS` (colores de luces 3D).
- Las líneas con el comentario `# dato 3D` se saltan; puesto solo en las 4 líneas que marcaba la prueba.
- Control negativo: `Color(1, 0, 0)` sin marca salta; con `# dato 3D` no salta; deshecho.
