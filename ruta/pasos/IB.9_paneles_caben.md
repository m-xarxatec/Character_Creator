# IB.9 — Paneles que se salían y flechas de la barra (interface)

> Ficha del 2026-12-16 (nivel: simple). **Hecha el 2026-12-16** (falta revisión del usuario). Del informe del revisor de interfaz.

## 1. Objetivo y «Hecho cuando»

- Ningún panel de herramienta pasa de `Tokens.PANEL_HERRAMIENTA` (300 px) con cualquier sección abierta. Antes:
  - Materiales › Biblioteca, 497 px: la frase del modo no saltaba de línea.
  - Cuerpo › Piel › Manchas y rayas (con dibujo), 333 px: zonas en 3 columnas fijas.
  - Pose › Huesos › Bloquear partes, 321 px: 2 columnas fijas.
- Barra a 1280 × 720: cada ▾ baja un paso entero o llega al final. Antes ▴ aparecía al bajar, quitaba 22 px y el último
  botón quedaba a medias. Ahora, si la barra no cabe, ▴ y ▾ guardan su sitio siempre (transparentes si no sirven).

## 2. Archivos

Modificar:
- `godot/app/material_editor.gd`: `mode_label` con `autowrap_mode`.
- `godot/app/pattern_panel.gd` y `godot/app/studio_panel.gd`: `HFlowContainer` en vez de `GridContainer`.
- `godot/app/barra_herramientas.gd`: `_name_arrows`, `_arrow_on`, `arrow_shown`.
- `pruebas/godot/probar_barra_herramientas.gd`: usa `arrow_shown`; comprobación «cada ▾ baja un paso».

Crear:
- `pruebas/godot/probar_paneles_caben.gd`.

## 3. Prueba

- `probar_paneles_caben.gd`. Control negativo: con las tres causas viejas → 3 FALLOS (333, 321 y 497 px).
- `probar_barra_herramientas.gd`. Control negativo: ▴ sin sitio guardado → «cada ▾ baja un paso».
