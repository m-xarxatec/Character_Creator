# M71b — Alargar más que la prenda

> Ficha del 2026-12-12 (nivel: fuerte). Fila M71b del listado (M71 partida en M71a, hecha, y M71b). Escrita tras leer
> `garment_length.gd` (cabecera, `fields`, `cuts`, `trim`), `app/body_view.gd` 880–955 (`lengths_of`,
> `set_piece_length`, `_length_entry`, `_retrim`, `_hide_image`) y la ficha `M71a_dobladillo.md`. Decisiones técnicas
> tomadas por el coordinador con permiso del usuario («toma las mejores decisiones técnicas»).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** el deslizador de largo (M15) pasa de 1: la manga, la pernera o la falda siguen bajando más allá del
borde de la prenda.
**Hecho cuando:**
1. Cada largo va de 0 a 2. De 0 a 1, como hoy (M15/M71a, malla idéntica). A 1, la prenda tal cual. A 2, llega al
   final: la manga a la muñeca (cabeza de `Hand`), la pernera y la falda al tobillo (altura de la cabeza de `Foot`).
   Si la prenda ya llega ahí, no se alarga nada (la misma malla).
2. Manga y pernera siguen al brazo o a la pierna y no atraviesan la piel (medido); la falda cae recta hacia abajo y
   tampoco atraviesa las piernas.
3. La parte nueva se mueve con el cuerpo: pesos de huesos y formas del cuerpo (Altura, Peso…) como la piel de debajo.
4. Se guarda en el `.gmolde` (`parametros.largos`, ahora también los valores > 1), entra en Deshacer y sale en el `.glb`.

## 2. Qué existe ya (reutilizar)

- `GarmentLength.fields` da la medida de cada vértice (manga: a lo largo del brazo desde el hombro; bajo: bajando desde
  las caderas) y `cuts` convierte 0–1 en metros. `trim` recorta; a 1 devuelve la misma malla.
- `body_view.gd` guarda la malla entera (`entry["entera"]`) y vuelve a calcular con `_retrim` al mover el deslizador.
- `BodyPiece.follow(mesh, species.mesh)` hace que la malla nueva siga las formas del cuerpo.
- `"parametros": {"largos": {…}}` ya existe (M15): **sin formato ni versión nuevos.** Hoy guarda solo los < 1; pasa a
  guardar los ≠ 1. Un programa anterior lo recorta a 1 (`clampf`): abre sin alargar.

## 3. Archivos

- `godot/addons/creador/garment_length.gd`: `MAX_VALUE := 2.0`; `cuts` (0–1) sin cambios de resultado; nuevo
  `extends(fields, values, joints)` → `{campo: metros hasta donde llegar}` (solo valores > 1); nuevo
  `extend(mesh, fields, extensions, body)` → malla alargada (la misma si no hay nada que alargar).
  `body`: `{arrays, skin, skeleton, joints}` del cuerpo (para piel, normales, pesos y formas).
- `godot/app/body_view.gd`: `set_piece_length` acepta 0–2; `_retrim` alarga (con los valores > 1) y luego recorta
  (con los < 1): un mismo largo nunca hace las dos cosas.
- `godot/app/project_io.gd`: `_worn_lengths` guarda los ≠ 1; `_wear_lengths` acepta 0–2 (fuera → aviso, como hoy).
- `godot/app/pieces_panel.gd`: el deslizador del largo, `max_value = 2.0`; su texto de ayuda en
  `godot/app/textos/ayuda_interfaz.csv` (más de 100 % = más largo que la prenda).
- Prueba: `pruebas/godot/probar_largo_prendas.gd` (caso nuevo `_check_longer`).
- Documentos: listado, `PLAN.md`, `revision-visual.md`, «Estado» de esta ficha.
- **No se tocan:** `pack.json`, generadores, malla base, huesos, presets, formato del proyecto, shaders, la máscara de
  piel (12.1b/M14: la piel bajo la parte nueva sigue ahí; la prenda flota encima), M71a (el dobladillo sigue siendo
  solo al acortar; con largo > 1 no hay dobladillo: dicho en la ayuda).

## 4. Diseño (una frase cada decisión)

1. **Borde:** las aristas abiertas (de un solo triángulo) de la región de ese largo cuyos dos vértices están a menos de
   `EDGE_BAND` (0,01 m, PROVISIONAL) de la mayor medida; se ordenan en lazos (uno por manga o pernera; uno en falda).
2. **Anillos:** cada lazo se extruye en anillos cada `RING_STEP` (0,02 m, PROVISIONAL) hasta la medida de destino;
   dos triángulos por tramo entre anillos, con el orden de vértices de la tela (caras hacia fuera).
3. **Posición, manga y pernera:** cada vértice del borde baja por el eje del miembro (manga: hombro → muñeca de su lado;
   pernera: cabeza de `UpperLeg` → cabeza de `Foot` de su lado) y se coloca sobre la piel más cercana del cuerpo
   (vértices del cuerpo de ese miembro) a lo largo de su normal, con la holgura que tenía el vértice del borde
   (mínimo `MIN_GAP`, 0,002 m, PROVISIONAL): así sigue al cuerpo y se estrecha con él.
4. **Posición, falda:** baja recta (−Y) conservando X y Z; si queda a menos de `MIN_GAP` de la piel, se empuja fuera
   por la normal de la piel.
5. **Pesos:** los del vértice de piel más cercano (los binds del cuerpo se traducen a los de la prenda por nombre de
   hueso; si a la prenda le falta ese hueso, los del vértice del borde). Máximo 4 influencias, suman 1.
6. **Formas:** la diferencia de cada forma = la del vértice de piel más cercano en la forma del cuerpo del mismo nombre
   (si el cuerpo no la tiene, la del vértice del borde).
7. **UV, color por vértice (zonas), tangente:** los del vértice del borde (la tela sigue igual y en su misma zona).
   Normales: las de la piel (manga, pernera) o las del borde (falda).
8. **Rendimiento:** la búsqueda de la piel más cercana con una rejilla de los vértices del cuerpo del miembro (no
   fuerza bruta). Objetivo: < 1 s al soltar el deslizador en `base/tights` (medir y anotar).

## 5. Prueba (`probar_largo_prendas.gd`, `_check_longer`)

- `base/tights` (pernera) y `claude_vestido_mangas` (manga y falda/bajo) a 2: más triángulos que a 1; la medida máxima
  llega al destino (± `RING_STEP`); a 1, la misma malla (el mismo objeto).
- Piel: ningún vértice nuevo dentro de la piel (lado de dentro del vértice de piel más cercano, con su normal) más que
  lo que ya entra la propia prenda (medido y anotado).
- Pesos que suman 1; mismo número de formas; con una forma del cuerpo a 1 (p. ej. Peso), la parte nueva sigue sin
  entrar en la piel.
- Guardar → abrir conserva 1,5; Deshacer (`wear_state`) lo pone y lo quita; el `.glb` exportado trae la parte nueva.
- Control negativo: sin colocar sobre la piel (solo trasladar por el eje) → falla «no atraviesa la piel».
- También: las demás de largos (`probar_largo_prendas` entera), `probar_proyecto`, `probar_exportar`, la autoprueba.

## 6. Medido

`HEM_KEEP` 0,03 m, `RING_STEP` 0,02 m, `MIN_GAP` 0,002 m, `FOLLOW_TOL` (prueba) 0,01 m: todos PROVISIONAL.
Destino a 2 (cuerpo neutro): manga 0,447 m (hombro → muñeca); pernera y falda 0,796 m (caderas → tobillo).

| Prenda, largo a 2 | Medida (m) | Triángulos | Tiempo al soltar | Más hondo bajo la piel (prenda / nueva; con Peso a 1) | Mayor holgura (prenda / nueva) |
| --- | --- | --- | --- | --- | --- |
| `vestido_mangas_2` falda (221 formas) | 0,317 → 0,796 | 47 639 → 62 739 | ~1,0–1,1 s | 0 / 0; 0 / 0 m | 0,117 / 0,187 m (cae recta) |
| `cargo_futurista` pernera (90 formas) | 0,753 → 0,796 | 75 224 → 85 544 | ~0,9 s | 0 / 0; 0 / 0 m | 0,0385 / 0,0385 m |
| `base/tights` cortada a 0,3, manga | 0,186 → 0,449 | 3224 → 10 184 (con la pernera) | 222 ms (las dos) | 0 / 0; 0 / 0 m | 0,0084 / 0,0084 m |
| `base/tights` cortada a 0,3, pernera | 0,352 → 0,809 | (ídem) | (ídem) | 0 / 0; 0 / 0 m | 0,0084 / 0,0084 m |

En el vestido, ~0,23 s es leer sus 221 formas, ~0,3 s calcularlas (en paralelo, una tarea por forma) y ~0,27 s crear
la malla; el resto, partir (50 ms) y colocar (50 ms, 7544 vértices de anillos).
Todas las prendas con «largos», a 2: se alargan `cargo_futurista`, `cargo_tactico`, `mallas_franja`, `mallas_tecno`,
`traje_futurista`, `traje_plumas`, `mono_rosa`, `female_casualsuit01`, `female_sportsuit01` (pernera) y
`vestido_mangas`, `vestido_mangas_2`, `vestido_mangas_4` (falda), entre 80 ms y 1,1 s; ningún corte da un borde
abierto. **Ninguna manga se alarga:** todas llegan ya a la muñeca (0,449–0,691 m ≥ 0,447). `tights`, `mono_largo` y
`male_casualsuit02/04` ya llegan al tobillo.

## 7. Riesgos

- La parte nueva lleva la UV del borde: con textura con dibujo se ve estirada (con colores lisos y zonas, bien).
- Prendas con borde muy irregular (puños con volantes) pueden dar lazos raros: si un lazo no se cierra, ese largo no
  se alarga y se avisa (no se inventa malla).
- Brazos en pose T y muñeca: el destino es la cabeza de `Hand`; si al doblar la mano la tela entra, es aceptable (es
  la misma piel con los mismos pesos).

## 8. Juicio visual

Sí (lo apunta el coordinador en `revision-visual.md`): mangas y perneras alargadas, falda alargada, con varios cuerpos.

## Estado

Hecho el 2026-12-12 (falta la revisión visual). Cambios respecto al diseño (§3–§4), con su motivo:

1. **Borde (§4.1–4.2) → partir y bajar el final.** Casi todas las prendas `claude_*` son cerradas (tela con grosor):
   no tienen aristas abiertas en el bajo (medido: cargo, vestidos, bomber… ninguna), así que extruir el borde no
   servía. Se hace como al alargar un patrón: se parte la prenda a `HEM_KEEP` de su final con `_clip` por los dos
   lados; el final (puño o bajo, con su grosor y su detalle) baja entero y el hueco se llena con anillos cada
   `RING_STEP` entre cada arista del corte y su copia de abajo (orden de vértices de su triángulo: caras hacia fuera,
   también la cara de dentro de la tela). Si el corte no da lazos cerrados, ese largo no se alarga y se avisa.
2. **Normales (§4.7):** las del corte en toda la columna (no las de la piel): con tela gruesa, la cara de dentro mira
   hacia la piel y con la normal de la piel saldría al revés; además no hay salto de sombreado arriba ni abajo.
3. **Pesos y formas (§4.5–4.6):** los de la piel más cercana, pero en los anillos mezclados desde los del corte
   (0 arriba → 1 abajo) para no dar un salto donde empieza la parte nueva. El final que baja usa los de su piel nueva.
4. **Firmas (§3):** `extends` es palabra reservada de GDScript → `extensions(fields, values, joints)`, que devuelve
   `{largo: metros}` (por largo, no por corte: pernera y falda se miden igual pero se colocan distinto).
   `extend(mesh, skin, fields, extensions, body)` lleva además el `skin` de la pieza (para traducir los binds) y
   `body` es `{"mesh": ArrayMesh, "skin", "skeleton", "joints"}` (las formas del cuerpo salen de la copia de M21).
5. **Piel más cercana (§4.8):** `AStar3D.get_closest_point` (búsqueda en C++; comprobada antes contra fuerza bruta:
   20 000 consultas en 5000 puntos, ~0,18 s, sin diferencias) en vez de una rejilla: la falda queda lejos de las
   piernas y la rejilla tenía que crecer mucho.
6. **Arreglo en `_over` (M15):** con dos cortes a la vez (manga y pernera), el −INSIDE de un corte mandaba sobre la
   medida de la región del otro y torcía el borde (la pernera de `tights` cortada salía dentada entre 0,513 y
   0,536 m de altura). Ahora manda la medida de la región. Con un solo corte el resultado es el mismo (las pruebas de
   M15 y M71a siguen igual); sin el arreglo, la prueba de M71b falla («pernera: llega al destino»).
7. **Prueba (§5):** `tights` y la manga del vestido ya llegan al destino → se comprueba que a 2 dan la misma malla;
   el alargado se prueba con `vestido_mangas_2` (falda), `cargo_futurista` (pernera) y, para manga y pernera a la vez,
   `tights` cortada a 0,3 y alargada con el núcleo. Además de «no atraviesa la piel», «sigue al miembro»: la parte
   nueva no tiene más holgura que el final de la prenda + `FOLLOW_TOL`.
8. **`MAX_VALUE` en `project_io`:** un largo fuera de 0–2 en el proyecto da aviso y se ignora.

Control negativo: en `_place`, solo bajar por el eje (sin colocar sobre la piel) → «no atraviesa la piel» (0,013–0,034
m) y «sigue al miembro» (holgura 0,07–0,09 m). Deshecho.

**Para decidir:** con el destino de la ficha (muñeca), el deslizador de manga de 1 a 2 no hace nada en ninguna prenda
de hoy. Opciones: dejarlo (sirve para prendas de manga corta con «largos», que hoy no hay) o, en otra tarea, mangas
que tapen la mano (otra forma: no pueden seguir los dedos) o añadir «largos» a camisetas y faldas cortas (`pack.json`).

