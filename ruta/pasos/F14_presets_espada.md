# F14 — Presets de espada

> Ficha del 2026-12-06 (nivel: simple). Solo valores de la receta de espada y un desplegable; no toca el generador de malla, los límites, la exportación ni el personaje.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** en Taller → Espada, un desplegable «Modelo» con daga, corta, larga, mandoble y hoja rota que carga sus valores en el editor (luego se pueden seguir tocando).
**Hecho cuando:** `probar_presets_espada.gd` da TODO BIEN, `probar_ventana`, `probar_biblioteca_asset`, `probar_receta_asset` y `probar_generador_espada` siguen bien sin tocar sus límites, y el control negativo salta.

## 2. Archivos

- `godot/addons/creador/taller_assets/sword_presets.gd` (nuevo): los datos (núcleo, sin interfaz).
- `godot/app/taller_assets/sword_panel.gd`: desplegable y señal `preset_chosen`.
- `godot/app/taller_assets/workshop_page.gd`: `apply_preset(id)`.
- `pruebas/godot/probar_presets_espada.gd` (nuevo).

## 3. Diseño y medidas

`longitud_m` es el largo de la **hoja**; con mango y pomo el total es ~1,26 veces mayor. Los límites de la receta (hoja 0,5-1,5 m, ancho 0,045-0,135 m, escalas 0,5-1,5) no se tocan. Medidas **orientativas**, sin fuente comprobada (órdenes de magnitud de la esgrima histórica y la fantasía habitual):

| Preset | Hoja | Ancho | Grosor | Total medido |
| --- | --- | --- | --- | --- |
| Daga | 0,50 | 0,050 | 0,012 | 0,62 m |
| Corta | 0,60 | 0,070 | 0,014 | 0,75 m |
| Larga | 0,90 | 0,090 | 0,018 | 1,13 m |
| Mandoble | 1,10 | 0,110 | 0,024 | 1,40 m (mango ~0,2 m, a dos manos) |
| Hoja rota | 0,55 | 0,080 | 0,018 | 0,69 m |

Escalas (punta · guarda · mango · pomo): daga 1,3·0,8·0,8·0,7; corta 1·0,9·0,9·0,9; larga 1·1,1·1·1; mandoble 1,1·1,4·1,2·1,3; hoja rota 0,5·1,1·1·1.
Elegir un preset reemplaza los parámetros y conserva los colores.

## 4. Pendientes (no se hacen aquí)

- **Daga real:** su hoja sería de 0,2-0,35 m, pero el mínimo de la receta es 0,5 m (cambiarlo toca `SWORD_LIMITS` y `probar_receta_asset.gd`: necesita aprobación). Hoy la daga es «la más corta posible».
- **Hoja rota de verdad:** un borde irregular o en ángulo exige cambiar el generador de malla. Hoy es una hoja corta con la punta roma (`escala_punta` 0,5).
