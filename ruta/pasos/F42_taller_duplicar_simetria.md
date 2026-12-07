# F42 — Taller: duplicar y simetría

> Ficha del 2026-12-07 (nivel: medio). Aprobada con recorte: SOLO «duplicar una receta» y «simetría en X e Y». **Descartado por el usuario: «sacar en lote variantes de color o tamaño»** (no se hace). No toca el personaje, la malla del cuerpo, los huesos, los presets de datos ni la exportación del personaje.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** en el Taller, un botón «Duplicar» en la biblioteca, y dos casillas «Reflejar en X» y «Reflejar en Y» en «Desde imagen».
**Hecho cuando:** `probar_duplicar_simetria.gd` da TODO BIEN, `probar_biblioteca_asset`, `probar_receta_asset`, `probar_malla_silueta`, `probar_generador_espada` y `probar_ventana` siguen bien sin tocar sus límites, y el control negativo salta.

## 2. Archivos

- `godot/addons/creador/taller_assets/asset_recipe.gd`: campo opcional `simetria`.
- `godot/addons/creador/taller_assets/silhouette_mesh.gd`: refleja el contorno.
- `godot/addons/creador/taller_assets/asset_store.gd`: `duplicate_piece(id)`.
- `godot/app/taller_assets/library_panel.gd`: botón «Duplicar» (señal `duplicate_requested`).
- `godot/app/taller_assets/image_panel.gd`: las dos casillas.
- `godot/app/taller_assets/workshop_page.gd`: `duplicate_piece(id)` y el estado `simetria`.
- `pruebas/godot/probar_duplicar_simetria.gd` (nuevo).

(Son más de 3 archivos: la ficha lo prevé, núcleo + interfaz + prueba.)

## 3. Diseño

- **Duplicar:** `AssetStore.duplicate_piece(id)` abre la pieza y la guarda como pieza nueva con el nombre `«<nombre> (copia)»` (`«… (copia) 2»`, 3… si ya existe; el nombre se recorta para caber en 40). Id nuevo en minúsculas por `_new_id`. No usa `reemplaza`: nunca pisa. Copia receta, contorno, ajustes, imagen de origen y miniatura. La interfaz solo llama y refresca la lista.
- **Simetría = reflejo, no «hacer simétrico».** Campo opcional de la receta `simetria: {"x": bool, "y": bool}`. Sin el campo, igual que `false/false`: las recetas viejas abren sin cambios y no lo reciben al normalizar.
  - **Desde imagen (`extrusion_imagen`):** X voltea la silueta de izquierda a derecha; Y, de arriba abajo (la base sigue en Y = 0). Se refleja el contorno antes de triangular; `_solid` ya endereza cada triángulo y la normal sale del borde, así las caras siguen hacia fuera. La prueba lo mide (normal contra triángulo y volumen con signo).
  - **Espada (`espada_parametrica`):** sin casillas. Ya es simétrica en X (anillos centrados: reflejar X da lo mismo) y reflejar Y la pondría con la punta abajo, sin sentido. La receta de espada con `simetria` se rechaza.
  - **Camiseta básica:** modo sin generador en el Taller; no aplica.

## 4. Pruebas

`probar_duplicar_simetria.gd`: receta vieja abre; `simetria` válida/inválida; vértices reflejados en X, Y y XY (como conjunto: la triangulación cambia las repeticiones); caras hacia fuera y volumen positivo igual al de la base; duplicar no pisa, la copia tiene la misma receta, contorno y ajustes, segunda copia `(copia) 2`, ids inexistentes o ajenos fallan. Límite nuevo `EPS` 1e-5 m `# PROVISIONAL` (medido ~1e-7).
Control negativo: `_at()` con `-point.x` (reflejo sin reordenar triángulos) -> «normal invertida», salta; `reemplaza = id` en la copia -> 7 fallos.

## 5. Descartado y pendiente

- **Descartado:** sacar en lote variantes de color o tamaño.
- Reflejar la espada o «hacer simétrica» una silueta (copiar una mitad sobre la otra): idea, no se hace aquí.
