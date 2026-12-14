# M68 — Dientes (los colmillos, pendientes)

> Ficha del 2026-12-14 (nivel: fuerte). Fila M68 del listado. Decidido por el usuario: dientes anime (arcada lisa) con el
> estilo anime y dientes separados con los demás. Los colmillos se hicieron y **se quitaron** el mismo día («no quedaron
> bien»; el usuario buscará otra manera): ver §6.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** una pieza de dientes aparte (M6) que sigue a la boca.
**Hecho cuando:**
1. Pack `claude_dientes`, pieza «Dientes» (Accesorios): arcada de arriba 100 % `Head` y de abajo 100 % `Jaw`; abren con
   las visemas (que llevan el giro de `Jaw` dentro, D69) y con el hueso `Jaw` animado.
2. Cambia sola con el estilo: arcada lisa en anime, dientes separados en los demás (también al cambiar de estilo con la
   pieza puesta, sin perder su color ni sus zonas).
3. Boca cerrada: no se ven. Ningún diente atraviesa la piel de los labios con cada forma de la boca a 1 y con labios
   grandes (`lip_upper` + `lip_lower` + `boca_anime` al máximo).

## 2. Medidas del cuerpo (`cuerpo.glb`, reposo)

- Línea donde se tocan los labios: y ≈ 1,486 m, de x = −22 a +22 mm (más allá, comisura sin separación). Los dos labios
  son láminas sueltas que solo se tocan. Frente de los labios: z ≈ 0,150 (centro), 0,146 (x = 12 mm), 0,142 (x = 24 mm).
- Bolsa (verde de COLOR_0 < 0,5; 498 vértices): x ±0,038; y 1,450–1,532; z 0,046–0,145. Pared de dentro de los labios:
  z ≈ 0,141 (centro), 0,134 (x = 24 mm): **los labios cerrados tienen ~7 mm de fondo**.
- Huesos: `Head` en (0; 1,5146; 0,0440); `Jaw` en (0; 1,5208; 0,0565).

## 3. Archivos

`assets_3d_codex/claude_dientes/generar_dientes.py`; `godot/packs/claude_dientes/` (`dientes.glb`, `dientes_anime.glb`,
`pack.json`); `pruebas/godot/probar_dientes.gd`; `godot/addons/creador/pack_library.gd` («por_estilo»);
`godot/app/body_view.gd` (archivo del estilo al poner la pieza y `_restyle_pieces`); `ruta/ARQUITECTURA.md`;
`pruebas/godot/probar_packs.gd` (`CLAUDE_MAX_BYTES`); `assets_3d_codex/plan_assets.md`; `CREDITOS.md`.

## 4. Diseño

1. Generador numpy (Python de Blender). `dientes_anime`: una banda lisa por arcada. `dientes`: 14 dientes separados por
   arcada (incisivos, caninos, premolares y molares, con hueco), 6 mm de alto, del mismo contorno. Porcelana, zona única.
   Todo dentro de la bolsa con margen ≥ 1,2 mm a su pared; el borde, a ≥ 1,8 mm de la costura de su labio.
2. Formas propias (134: las del cuerpo que mueven la boca > 0,3 mm, `expr_*` incluidas): cada diente (o punto de la
   banda) rígido con la bolsa de su lado que tiene cerca (giro + traslación por mínimos cuadrados); `keep_hidden`: no
   pasan la línea de los labios ni la pared de delante de la bolsa (los de atrás, encogiéndose sin mover la encía).
3. **«por_estilo»** (campo opcional de `pack.json`): `{"anime": {"archivo", "sha256"}}`; el «archivo» de siempre para
   los demás estilos. `PackLibrary.piece_file/load_piece(pack, pieza, estilo)`; `body_view` lo pide al poner la pieza y,
   al cambiar de estilo, cambia la malla conservando color, zonas y ajustes. La clave de la pieza no cambia.

## 5. Hecho y medido

- `probar_dientes` TODO BIEN (control negativo: sin `_restyle_pieces` → 3 fallos); `probar_packs` y
  `probar_piezas_crecen` TODO BIEN.
- `dientes.glb` 1,91 MB (2828 vértices), `dientes_anime.glb` 2,39 MB (1428); `CLAUDE_MAX_BYTES` = 4 304 328.
- 0 cruces y 0 vértices a la vista con la boca cerrada, en los dos estilos. En `aa`, los de abajo de delante bajan
  13,5 mm (anime) y 13,4 mm (clásico); el labio de abajo, 16,3 mm (83 % y 82 %).
- Trampa de Godot: `Geometry3D.segment_intersects_triangle` y `ray_intersects_triangle` tienen un épsilon fijo y no ven
  triángulos de milímetros (la prueba usa su propio Möller–Trumbore); un rayo por x = 0 cae en las aristas del plano de
  simetría (la prueba lo aparta 0,01 mm).

## 6. Colmillos: lo que se probó (quitado)

Para quien los rehaga. Un colmillo recto desde la encía no puede quedar delante del labio contrario sin atravesarlo
(los labios tienen ~7 mm de fondo); solo vale inclinado ≥ 60° (parece de jabalí). Se hizo en gancho: nace en la encía,
cruza entre los labios casi en horizontal por la línea donde se tocan y cuelga por delante del labio contrario, con
«Largo» 0,5–10 y una raíz explícita en `pack.json` (con la de `PieceAdjust.root_of`, la de los colmillos de abajo sale
en la punta). Pasaba la prueba (0 cruces con labios grandes y visemas), pero el usuario no lo aprobó al verlo. Quedaban
además: cruces con «Tamaño» ≠ 1 y, con `aa` y largo 10, la punta de abajo a 19 mm de donde la llevaría el giro de `Jaw`
(las formas trasladan, no giran). Generador y prueba de entonces: fuera del repo (no se guardaron).
