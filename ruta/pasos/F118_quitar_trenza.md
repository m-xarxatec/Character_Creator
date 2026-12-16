# F118 — Quitar la trenza y el pack `claude_pelo`

> Ficha del 2026-12-16 (nivel: simple). Pedido del usuario al limpiar el listado (quitó F86: «elimina totalmente la
> trenza roja»). Rama `trabajo-b`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la trenza `cabello_trenza` deje de existir en el programa, sus datos y sus pruebas.
**Hecho cuando:**
- No existe `godot/packs/claude_pelo/` (era su única pieza) ni su generador `assets_3d_codex/claude_pelo/`.
- `palabras.json` no la ofrece; ningún preset de serie ni ejemplo la usa.
- Las pruebas que la usaban de muestra pasan con `long01` (o la quitan si ya la cubre `long01`).
- `grep -ri trenza` en código, datos y pruebas no da nada; en documentos de historia (`PLAN.md`, fichas viejas,
  `ruta/medidas/`) se deja (es registro).

## 2. Archivos

- Borrar: `godot/packs/claude_pelo/` (entera), `assets_3d_codex/claude_pelo/`, las fichas de plano
  `assets_3d_codex/planos/fichas/cabello.md` y `cabello2.md` si solo son de la trenza (mirar antes).
- Editar: `godot/addons/creador/palabras.json` (entrada «trenza»), `godot/addons/creador/hair_scene.gd` (comentario),
  `assets_3d_codex/plan_assets.md` (su fila), `CREDITOS.md`/`README.md` si la nombran, `.claude/agents/ficha-a-plano-3d.md`
  (si la usa de ejemplo, cambiar el ejemplo sin nombrarla), `revision-visual.md` (casillas que solo son de la trenza).
- Pruebas: `probar_fisica_por_peinado.gd`, `probar_pelo_al_atacar.gd`, `probar_pelo_proyecto_vacio.gd`,
  `probar_fisica_piezas.gd` (comentario de `SKIN_MM`), `probar_pelo_colores.gd`.
- Listado: quitar F108 (peso de la trenza). `PLAN.md`: una línea.

## 3. Diseño

1. Pruebas con dos peinados (`long01` y trenza): quedarse con `long01`. Los límites de la trenza se borran con ella;
   no se cambia ningún otro límite (regla 9).
2. `probar_pelo_proyecto_vacio.gd`: exporta `long01` en vez de la trenza. Sus constantes (`CELLS`, `DRAG`) salen de la
   física de `long01` (léelas de su pack); si `long01` no tiene física y la prueba la necesita, **para y dilo**.
3. `probar_pelo_colores.gd`: si ningún otro peinado tiene varios colores, la prueba queda en pausa: imprime
   «PAUSA: no hay peinado con varios colores» y sale con TODO BIEN, sin borrar su código (decisión del usuario,
   2026-12-16).
4. Si el usuario tiene la trenza puesta en un preset guardado, al abrirlo la pieza falta: el programa ya avisa de
   piezas que no existen (comprobarlo, no cambiarlo).

## 4. Prueba

Las cinco de arriba, `probar_packs`, `probar_texto` y la autoprueba (`godot --headless --path godot -- --autoprueba`).

## Estado

Ficha del 2026-12-16; el usuario aprobó el plan («haz lo que mencionas»).

Hecho el 2026-12-16.
