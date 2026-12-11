# M71a — Dobladillo opcional al acortar una prenda

> Ficha del 2026-12-11 (nivel: medio). Fila M71 del listado, partida en M71a (dobladillo) y M71b (alargar más que la
> prenda). Escrita tras leer la ficha de M15, `garment_length.gd`, `app/body_view.gd` (`set_piece_length`),
> `app/project_io.gd` (`_worn_lengths`, `_dress`, `wear_state`), `app/pieces_panel.gd` (`show_lengths`) y
> `probar_largo_prendas.gd`. No existía nada de dobladillo ni de alargar (grep «dobladillo», «hem», «alargar»).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** al acortar una prenda (M15), poder ponerle dobladillo: por dentro del borde cortado se ve la tela, no el
brazo, la pierna ni el hueco.
**Hecho cuando:**
1. En «Largo ▾» hay una casilla «Dobladillo» (apagada por defecto) debajo de los deslizadores.
2. Encendida y con algún largo < 1: la prenda lleva, además, la cara de dentro del último tramo (`HEM_WIDTH`) junto
   al borde cortado. Apagada, o sin cortar, la malla es la de M15 (a 1, el mismo objeto).
3. El dobladillo no entra en la piel más que la propia prenda (mismas posiciones que la tela, medido).
4. Se guarda en el `.gmolde`, entra en Deshacer y el `.glb` lo lleva; un proyecto sin él abre sin dobladillo.

## 2. Qué existe ya (reutilizar)

- `GarmentLength.trim` (M15): recorta con `_clip` (Sutherland–Hodgman) y `_rebuild` (copia por tramos e interpola
  posición, normal, UV, tangente, pesos y formas). El dobladillo reutiliza las dos para sacar la franja del borde.
- `"parametros"` de la pieza es un objeto libre (D75; M17 y M22 ya añadieron claves): `"dobladillo": true` va ahí.
  **Sin formato ni versión nuevos.** El código GM2 guarda el proyecto entero: lo lleva sin tocarlo.

## 3. Archivos

- `godot/addons/creador/garment_length.gd` (`trim(…, hem)`, `_hem`, `HEM_WIDTH`).
- `godot/app/body_view.gd` (`hem_of`, `set_piece_hem`; `set_piece_length` comparte `_retrim`).
- `godot/app/project_io.gd` (guardar/abrir y Deshacer `parametros.dobladillo`).
- `godot/app/pieces_panel.gd` (casilla «Dobladillo» en «Largo ▾»), `godot/app/textos/ayuda_interfaz.csv` (su ayuda).
- Prueba: `pruebas/godot/probar_largo_prendas.gd` (caso nuevo `_check_hem`).
- Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: `pack.json`, generadores, malla base, huesos, presets, formato del proyecto, shaders, máscaras, M14.

## 4. Diseño (una frase cada decisión)

1. **Qué es:** una copia de la tela que queda a menos de `HEM_WIDTH` (0,03 m) del corte, con las caras al revés
   (orden de vértices invertido, normales al revés y el signo de la tangente cambiado): la cara de dentro de la tela.
2. **Dónde:** en el mismo sitio que la tela (sin separarla hacia dentro): así nunca atraviesa la piel más que la
   prenda, y como mira al lado contrario no parpadea con ella.
3. **Cómo:** la franja se saca recortando la malla ya cortada por `medida ≥ corte − HEM_WIDTH` con el mismo `_clip`,
   solo en los triángulos que tocan la franja (rápido); pesos, UV, zonas y formas salen igual que en la tela.
4. **Cuándo:** solo si hay corte (a 1 no hay borde nuevo): la malla y la prueba de M15 no cambian sin dobladillo.
5. **Proyecto:** `"parametros": {"dobladillo": true}` solo si está encendido; algo que no es `true`/`false` → aviso.
6. **Interfaz:** una casilla dentro de «Largo ▾» (la sección que ya se despliega): no quita sitio al visor.

## 5. Prueba (`probar_largo_prendas.gd`, `_check_hem`)

- `base/tights` y el vestido con manga y bajo a 0,5: con dobladillo, más triángulos que sin él; cada vértice de la
  franja está en una posición de la tela (≤ 0,01 mm) y a menos de `HEM_WIDTH` del corte; sus normales miran al revés
  que las de la tela; pesos que suman 1; mismas formas; nada pasa del corte.
- Piel: vértices del dobladillo dentro de la piel (lado de dentro del vértice de piel más cercano, normal de la piel)
  ≤ los de la tela en la misma franja.
- Sin cortar con dobladillo: la misma malla; apagarlo vuelve a la malla de M15.
- Guardar → abrir conserva el dobladillo; Deshacer (`wear_state`) lo pone y lo quita; casilla en «Largo ▾».
- Control negativo: sin invertir las normales en `_append_flipped` → «normales al revés» (hecho).

## 6. Medido

`HEM_WIDTH` 0,03 m (PROVISIONAL). Manga y bajo a 0,5:

| Prenda | Triángulos sin → con dobladillo | Tiempo al soltar (sin → con) | Más hondo bajo la piel (tela / dobladillo) |
| --- | --- | --- | --- |
| `base/tights` | 3756 → 5248 | ~250 → ~500 ms | 0 / 0 m |
| `vestido_mangas` (214 formas) | 44 088 → 59 503 | ~1,06 → ~1,7 s | 0 / 0 m |

Cada vértice nuevo es un vértice de la tela (con la normal al revés) o está en una arista suya (±0,1 mm). En el
vestido, el tiempo extra es copiar la franja en sus 214 formas (~0,43 s) e invertirla (~0,1 s).

## 7. Riesgos

- Sin grosor: desde fuera el borde se ve igual de fino que en M15 (un dobladillo con grosor necesitaría separar la
  franja de la piel: mejor con M71b, que mide la piel).
- El contorno (outline) de la cara de dentro crece hacia dentro: puede verse una raya oscura justo dentro del borde.
- Con dobladillo, el vestido tarda ~1,7 s al soltar el deslizador (sin él, ~1,06 s).
