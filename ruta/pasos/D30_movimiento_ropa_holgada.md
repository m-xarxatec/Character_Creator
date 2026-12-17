# D30 — Movimiento en la ropa holgada

> Ficha del 2026-12-17 (nivel: medio). Fila D30 del listado (idea del usuario: «que la ropa holgada se sienta viva»).
> Escrita tras leer `assets_3d_codex/herramientas/fisica_pack.py` (D6a, D6b `anillo`, D6d `colgante`/`manga`) y la ficha
> `ruta/pasos/D6d_fisica_dentro_prenda.md`. **Decisiones tomadas con la recomendación** (§8), por orden del usuario
> («aplicando tus recomendaciones»); se revisan en `revision-visual.md`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la ropa holgada (sudaderas, chaquetas, jersey, kigurumi, pantalones cargo) se mueva un poco al
andar y posar: el bajo de la prenda y las perneras anchas se balancean; el resto sigue al cuerpo como hoy.
Movimiento simple (como pidió el usuario en D6d): lo fino lo ajusta él al repasar los assets.
**Hecho cuando:**
1. Cada prenda de §3 trae su entrada `fisica` en `pack.json`, escrita por su generador.
2. Con el cuerpo en movimiento (la misma prueba de D6b/D6d), el bajo o la pernera se mueven; la parte de arriba de la
   prenda (lo que se apoya en el cuerpo) no va con las cadenas.
3. Quieta y en reposo, la prenda sale como hoy (gravedad 0: no se mueve sola).
4. Los `.glb` y `.mapa` de las prendas no cambian (solo `pack.json`), salvo que el generador no pueda escribir la
   ficha sin regenerar: entonces se dice.

## 2. Qué ya está y qué no entra

- **Ya está:** cadenas de huesos `x_*` desde `pack.json` (PieceChains, D6a), anillos de falda (D6b), colgantes y mangas
  dentro de una prenda con `alcance` (D6d), rigidez de piezas 3,0 / 1,5 (M47), D22 (la tela suelta ya no marca bultos).
- **No entra:** tela simulada; capuchas y cordones (las capuchas van cosidas al cuello; el cordón del kigurumi se quitó
  en D6d); vestidos y faldas (ya tienen física); ceñidas; armaduras.

## 3. Prendas y qué se mueve

| Prenda (pack) | Qué se mueve |
| --- | --- |
| sudadera_capucha (`claude_sudaderas`) | bajo (anillo) |
| chaqueta_capucha (`claude_trajes`) | bajo |
| jersey_rosa (`claude_jersey_rosa`) | bajo |
| kigurumi_conejo (`claude_kigurumis`) | perneras (un anillo por pierna) |
| bomber_verde (`claude_bomber`) | bajo |
| chaqueta_cyber, chaqueta_tecno, chaqueta_negra | bajo (la negra conserva sus cintas de D6d) |
| cargo_futurista, cargo_tactico | perneras (un anillo por pierna, desde la rodilla) |

## 4. Archivos

- `assets_3d_codex/herramientas/fisica_pack.py`: solo si hace falta un ayudante (`bajo(puntos, alto)`, `pernera(...)`)
  sobre `anillo`, sin cambiar lo que ya escribe.
- Los generadores de las prendas de §3 y sus `pack.json`.
- Prueba: `pruebas/godot/probar_fisica_prendas.gd` (ampliada) o nueva `probar_fisica_holgadas.gd`.
- `godot/addons/creador/piece_chains.gd`: solo si un anillo por pierna (raíz `LeftUpperLeg`/`RightUpperLeg`) no
  funciona hoy; si hace falta, el cambio mínimo y se dice.

## 5. Diseño

1. **Bajo:** `anillo(puntos, arriba, segmentos)` con `arriba` = unos 8–10 cm por encima del borde inferior de la
   prenda (solo la banda baja; lo de encima sigue al cuerpo), raíz `Hips`, segmentos 2.
2. **Perneras:** un anillo por pierna con los puntos de esa pierna por debajo de la rodilla, raíz `<Lado>UpperLeg`
   (o `LowerLeg` si con UpperLeg la rodilla dobla mal), segmentos 2–3.
3. Rigidez de piezas (3,0 / 1,5), arrastre 0,4, gravedad 0: movimiento suave, sin colgar solo.

## 6. Prueba

- Por prenda: el cuerpo se mueve (como D6d) → el bajo o la pernera se mueve más de un mínimo (PROVISIONAL); la
  isla/zona de arriba (lo que se apoya en el pecho o la cadera) no está en las cadenas; quieta, no se mueve.
- Las prendas de D6/D6d siguen igual (se relanzan `probar_fisica_faldas`, `probar_fisica_prendas`,
  `probar_fisica_piezas`, `probar_packs`, `probar_piezas`).
- Control negativo: quitar la `fisica` de una prenda → falla «se mueve».

## 7. Trampas

- Una prenda abierta por delante (chaquetas): el anillo no es cerrado; que las cadenas no unan los dos lados.
- El bajo de una sudadera toca la cadera: si el anillo mete en la piel al moverse, subir el radio de colisión o la
  rigidez, no la gravedad.
- Perneras: el anillo de una pierna no debe llevarse la otra (puntos separados por x).
- Las cadenas se suman a los huesos del personaje exportado: comprobar que el `.glb` sigue pasando sus pruebas.

## 8. Decisiones tomadas (2026-12-17, recomendación aplicada por orden del usuario)

- **P1 — Cómo se mueve.** **A) Cadenas de D6 por prenda** (bajos y perneras), con lo que ya existe · B) Un sistema
  nuevo en el núcleo que sacuda la tela suelta según la holgura de D22. Elegida A: reutiliza lo hecho, se exporta como
  huesos y el usuario lo ajusta por prenda.
- **P2 — Qué partes.** **A) Bajos y perneras** · B) También capuchas y cordones. Elegida A (las capuchas, cosidas al
  cuello, se romperían).
- **P3 — Cuánto.** **A) Rigidez de piezas (3,0 / 1,5), gravedad 0** · B) Como el pelo. Elegida A («movimiento simple»).

## 9. Hecho (2026-12-17; recomendaciones aplicadas por orden del usuario, falta su revisión visual)

- `fisica_pack.py`: `leer`, `bajo` (banda de 9 cm sobre el borde; raíz Hips, o UpperChest en las chaquetas cortas),
  `perneras` (un anillo por pierna desde 8 cm bajo la rodilla, raíz `<Lado>LowerLeg`: con UpperLeg la pernera no
  seguía la rodilla) y `holgada`. 9 generadores y sus `pack.json` (sin regenerar: `.glb` y `.mapa`, mismo sha).
- **Chaquetas cortas** (chaqueta_capucha, chaqueta_tecno; bajo a la altura del pecho): raíz UpperChest. Con Hips
  entraban 30 y 43 mm en la piel (alarma §3); con UpperChest, 13,1 y 11,5 mm (a mirar en la revisión visual).
- **chaqueta_negra:** `piece_chains.gd` (2 líneas): lo que cuelga con su «alcance» (cintas de D6d) no entra en el anillo
  del bajo. Sin ese cambio, el anillo se llevaba las cintas (control negativo: 2 FALLOS en `probar_fisica_prendas`).
- **jersey_rosa, sin física:** su anillo se llevaría también el body ceñido de debajo (no hay límite por abajo ni por
  capa); limitarlo no es un cambio mínimo. Su tela, además, es poco holgada (D22: h media 0,16).
- Al andar se apartan: sudadera 18 mm, bomber 27, cyber 13, chaqueta_capucha 51, tecno 21, negra 35, kigurumi 102,
  cargo 80 y 82 (perneras: balanceo grande con rigidez 3,0/1,5; con 6/3 el cargo bajaba a 54 mm).
- Prueba `probar_fisica_holgadas.gd` (nueva, `MOVE_MM` 10 PROVISIONAL): TODO BIEN; sin la física de la sudadera, 4 FALLOS.
