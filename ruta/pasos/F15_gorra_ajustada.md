# F15 — Gorra ajustada

> Ficha del 2026-12-06 (nivel: simple). Solo comprobar la gorra que ya está hecha; no se modela ni se toca el núcleo.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** comprobar que `gorra_plana_ajustada` (y su monograma GM), para cabezas sin pelo o rapadas, carga, no atraviesa la piel y no flota, con la cabeza neutra, más pequeña y más grande.
**Hecho cuando:** `probar_packs` y `probar_gorra_ajustada` dan TODO BIEN, el control negativo salta, y el responsable la revisa a mano.

## 2. Archivos

- `assets_3d_codex/claude_gorra/generar_gorra.py` y `godot/packs/claude_gorras/` (solo lectura).
- `pruebas/godot/probar_gorra_ajustada.gd` (nuevo).

## 3. Diseño y medidas

Hueco de diseño: banda 4 mm, arriba 6 mm (la holgada: 18 y 28 mm). Ranura `accesorio`, 100 % hueso `Head`. Con peinado puesto no pasa nada (no oculta ni avisa): ver D7 y `plan_assets.md` (A y B pendientes).
Límites `# PROVISIONAL` de la prueba nueva: penetración ≤ 1 mm (medido 0), separación ≤ 14 mm (medido 12,2 con Cabeza 0,75).

Pesos comprobados: máx. 1 influencia por vértice, suma 1,0000, solo hueso `Head` (ambas piezas); control negativo (un peso ×2) salta. (prueba `probar_gorra_ajustada.gd`)
