# M56b, M57c y M57d — Receta `version` 3: zonas por color, pivote y lados

> Ficha del 2026-12-11 (nivel: fuerte). Filas M56b, M57c y M57d del listado.
> **Aprobado (2026-12-10):** la receta sube a `version` 3; las recetas 1 y 2 se siguen leyendo igual (una sola zona,
> pivote y lados de hoy). Único cambio de formato: la receta. Nada de packs, manifiesto, `.gmolde` ni `.glb`.

## 1. Objetivo y «Hecho cuando»

- **M56b:** en «Desde imagen», «Zonas de color» (1 a 8). Con 2 o más, el frente y la espalda se pintan por zonas:
  cada píxel del dibujo va a la zona cuya **muestra** (color del dibujo) se le parece más, y se pinta con el
  **color** de esa zona. El canto lleva el color «principal».
- **M57c:** «Pivote» (origen de la pieza): base, centro o mango (mango, solo en la espada).
- **M57d:** «Lados» del mango y del pomo de la espada (6 a 32).

Hecho cuando la pieza guardada, reabierta y exportada conserva los tres campos, y una receta 1 o 2 da exactamente la
misma malla que antes (comparado con un volcado hecho antes de tocar nada).

## 2. Qué existe (revisado antes de tocar nada)

- Nada de zonas, pivote ni lados. La espada tiene su origen en el centro del mango y 8 lados en guarda, mango y
  pomo; la pieza desde imagen, en el centro de la base. M56a ya pinta frente y espalda con una textura (`_drawing`,
  superficies «dibujo» + «principal»): las zonas reutilizan ese camino.
- `AssetRecipe.normalize` rechaza campos desconocidos y versiones que no estén en `VERSIONS`.

## 3. Formato (receta `version` 3)

Campos opcionales, solo en `version` 3 (sin ellos, la pieza sale como hoy):

| Campo | Modo | Valor | Por defecto |
| --- | --- | --- | --- |
| `pivote` | los dos | `"base"`, `"centro"`; `"mango"` solo en la espada | espada `"mango"`; imagen `"base"` |
| `lados` | espada | entero de 6 a 32 (mango y pomo) | 8 |
| `zonas` | imagen | lista de 2 a 8 `{"muestra": "#RRGGBB", "color": "#RRGGBB"}`; no junto a `textura: true` | una zona |

`AssetRecipe.lowest_version(receta)`: 3 si hay campos de la 3, 2 si hay `textura`, si no 1. El Taller escribe esa
versión (como hacía M56a): una pieza que no usa nada nuevo la sigue abriendo un programa anterior.

**Decisión (una frase):** las zonas se pintan en la textura del frente y la espalda, no como mallas separadas,
porque cortar la malla por colores rompe el cierre del sólido y sería mucho más código.

## 4. Archivos

- `godot/addons/creador/taller_assets/asset_recipe.gd`: `VERSIONS` [1, 2, 3], los tres campos y `lowest_version`.
- `godot/addons/creador/taller_assets/zone_map.gd` (nuevo): `suggest(imagen, contorno, n)` (colores dominantes dentro
  del contorno) y `paint(imagen, zonas)` (textura pintada por zonas, con caché de la clasificación).
- `godot/addons/creador/taller_assets/silhouette_mesh.gd`: zonas en `_drawing` (superficie «zonas») y pivote.
- `godot/addons/creador/taller_assets/sword_generator.gd`: lados de mango y pomo, y pivote.
- `godot/addons/creador/taller_assets/asset_store.gd`: la imagen también se lee para `zonas` al guardar.
- `godot/app/taller_assets/sword_panel.gd`, `image_panel.gd` y `workshop_page.gd`: controles y receta.
- `pruebas/godot/probar_receta_v3.gd` (nueva); `probar_receta_asset.gd` y `probar_textura_taller.gd` (la «versión
  futura» pasa de 3 a 4).
- `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.

## 5. Diseño

1. **Zonas.** `suggest`: recorre como mucho 256 × 256 muestras de la copia de trabajo dentro del contorno (relleno por
   filas), agrupa por color en cubos de 4 bits por canal y toma los cubos más poblados que se separan de los ya
   elegidos; la muestra es la media del cubo. `paint`: clasifica cada píxel por la muestra más cercana (RGB) y pinta
   con `Image.blend_rect_mask` una máscara por zona (opaca). La clasificación se guarda en caché (imagen + muestras):
   cambiar un color no la repite.
2. **Pivote.** Solo mueve en Y: imagen «centro» baja media altura; espada «base» sube hasta el fondo del pomo y
   «centro» deja en 0 el centro de la altura total. Con el valor por defecto no se suma nada (malla idéntica).
3. **Lados.** `_surface(lados, …)` en mango y pomo; la hoja (4) y la guarda (8) no cambian.
4. **Taller.** Espada: «Pivote» (desplegable) y «Lados» (barra) en una sección «Forma». Imagen: «Pivote» y «Zonas de
   color» (1 a 8) con un botón de color por zona; elegir zonas apaga «Usar el dibujo como textura» y al revés. Sin
   imagen de origen, las zonas no se pueden cambiar y la pieza se abre sin ellas (como la textura de M56a).

## 6. Pruebas

```sh
(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_receta_v3.gd)
```

Receta: versiones, valores válidos e inválidos, `lowest_version`. Malla: lados (vértices de un anillo), pivote (Y
mínima o centro), zonas (dos colores del dibujo → dos colores en la textura, cambiar un color repinta), v1/v2 sin
cambios; guardar, abrir y exportar con zonas. Control negativo: en `zone_map.gd`, elegir la muestra más lejana →
falla «píxel de la zona». Comparación v1/v2 antes y después con un volcado de mallas (en el scratchpad).
