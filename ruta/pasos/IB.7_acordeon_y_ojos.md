# IB.7 — Acordeón y Ojos › Editar fija (interface)

> Ficha del 2026-12-14 (nivel: simple). **Hecha el 2026-12-14** (falta revisión del usuario). Rama `interfaz-b`. Pedido del usuario.

## 1. Objetivo y «Hecho cuando»

- Acordeón en todos los paneles: al abrir una sección, las demás de la parte se cierran (la lista no crece tanto).
- Cara › Ojos: «Editar» con sus tres casillas (Ambos / Izq. / Der.) va arriba del todo, siempre abierta y sin cabecera de desplegable.
  - El acordeón no la cierra.
  - Las secciones fijas se listan en `Tools.FIXED`.

## 2. Archivos

Modificar:
- `godot/app/herramientas.gd`: `FIXED`; Ojos empieza por `editar`.
- `godot/app/seccion_plegable.gd`: `fixed` y `make_fixed`.
- `godot/app/panel_herramienta.gd`: `_close_others`.
- `godot/app/eyes_panel.gd`: la etiqueta de la fila pasa a «Editar».
- `pruebas/godot/probar_panel_herramienta.gd`: acordeón y Ojos.
- `pruebas/godot/datos/inventario_b.json`: regenerado; solo cambia «Ojos» → «Editar».

## 3. Prueba

`probar_panel_herramienta.gd`. Control negativo: sin `_close_others` → falla «acordeón» y «Ojos: abrir otras no cierra Editar».
