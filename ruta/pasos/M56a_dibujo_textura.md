# M56a — El dibujo como textura de la pieza

> Ficha del 2026-12-10 (nivel: medio). Filas M56a, M56b y M56c del listado (M56 partida en tres).
> **Decidido (2026-12-10): opción (b).** Campo `textura` y receta `version` 2; las recetas `version` 1 se abren igual.
> El `.glb` puede llevar `TEXCOORD_0` y la imagen incrustada; sin textura, el `.glb` no cambia.

## 1. Objetivo y «Hecho cuando»

En «Desde imagen», una casilla «Usar el dibujo como textura» pinta el frente y la espalda de la pieza con la imagen de
origen; el lateral lleva el color «principal». Hecho cuando la pieza guardada, reabierta y exportada conserva la
textura, y las piezas ya guardadas (sin el campo) se abren igual que antes.

## 2. Qué existe (revisado antes de tocar nada)

- No hay máscara a mano, zonas por color ni textura en el Taller. La malla (`silhouette_mesh.gd`) no tiene UV y su
  material es un `StandardMaterial3D` de un solo color.
- La imagen de origen ya viaja dentro del pack (`fuentes/<nombre>.png`, con su `sha256` en la receta).
- `AssetRecipe.normalize` rechaza cualquier campo desconocido y `AssetStore._same_mesh` solo compara el color.

## 3. Por qué para aquí (regla 8)

- **Receta**: hace falta un campo nuevo (propuesta: `"textura": true|false`, opcional, solo en `extrusion_imagen`).
  Una pieza guardada con él no la abre una versión anterior del programa.
- **`.glb`**: lleva `TEXCOORD_0` y una imagen incrustada (unos KB a 1 MB según el PNG). Revisar si algún límite de
  tamaño de pack lo impide (`MAX_EDIT_BYTES` no cuenta el `.glb`).

**Decisión del usuario:** (b). `normalize` admite `version` 1 y 2; `textura` (verdadero o falso) solo en `version` 2
y en `extrusion_imagen`. El Taller escribe `version` 2 y `textura` solo con la casilla marcada (como `simetria`).

## 4. Archivos (si se aprueba)

- `godot/addons/creador/taller_assets/asset_recipe.gd`: campo `textura` opcional.
- `godot/addons/creador/taller_assets/silhouette_mesh.gd`: `generate(data, contour, image := null)`; UV en las 4
  pasadas de `_solid` (frente y espalda: posición del contorno en la imagen / `tamano`; lateral: UV 0) y, con
  textura, `albedo_texture` y `albedo_color` blanco en el frente, segunda superficie «lateral» con el color.
- `godot/addons/creador/taller_assets/asset_store.gd`: pasar la imagen a `_build`; `_same_mesh` compara también la
  textura (tamaño y hash de bytes).
- `godot/app/taller_assets/image_panel.gd` y `workshop_page.gd`: la casilla, que emite `edited("dibujo", "textura", on)`.
- `GameMolde listado de tareas.md`, `PLAN.md`, `revision-visual.md`.
- `pruebas/godot/probar_textura_taller.gd` (nuevo) y `probar_receta_asset.gd` (la «versión futura» pasa de 2 a 3).

## 5. Diseño

1. UV = (contorno sin reflejar en píxeles) / tamaño de la copia de trabajo; con simetría, UV del punto original.
   La espalda usa la misma UV (se ve el dibujo en espejo, como un recorte de cartón).
2. La textura es la copia de trabajo de `ImageMask` (≤ 1024 px): no se incrusta el original de 4096 px.
3. Sin `textura` o con `false`: malla y material exactamente como hoy (las pruebas de TA.4b no cambian).

## 6. Pruebas

```sh
(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_textura_taller.gd)
```

Imagen sintética de 64 × 64 (mitad roja, mitad azul, fondo transparente): la UV de un vértice del frente en la
mitad roja muestrea rojo; el lateral no tiene textura; guardar, abrir y exportar a `.glb` conservan la imagen; una
receta sin el campo da la misma malla que antes. Control negativo: invertir la V de la UV y ver que la prueba salta.

## 7. M56b y M56c (sin ficha todavía)

- M56b, zonas por color: varias regiones con su color en la receta (cambia el formato, como aquí).
- M56c, máscara a mano: pincel sobre la miniatura; interfaz grande. Guardarla sin cambiar el formato es posible si
  la máscara se hornea en la imagen de origen (se guarda la imagen editada como nueva fuente).
