# D7 — Pelo y piezas que se cruzan

> Ficha del 2026-12-18 (nivel: fuerte). Fila D7 del listado. Escrita tras leer `assets_3d_codex/plan_assets.md`
> (pendientes A y B), `ruta/pasos/F15_gorra_ajustada.md`, la cabecera de `hair_physics.gd`, `hair_contact.gd`,
> `piece_adjust.gd` y `body_view.gd` (`set_piece`). Decisiones del usuario (2026-12-18): **1b, 2b, 3b** (§8).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que una pieza que va encima de otra la meta dentro en vez de atravesarla: el pelo bajo la gorra o el
sombrero y la pernera dentro de la bota. Lo que la pieza de encima no tapa (melena, coleta, flequillo bajo la
visera, el pantalón por encima de la caña) no cambia.
**Hecho cuando:**
1. Con cada peinado de serie y la gorra ajustada, la holgada y el sombrero de bruja: 0 vértices del pelo fuera de la
   cara interior de la pieza en la zona que tapa (medido, margen PROVISIONAL), con la cabeza neutra, ×0,75 y ×1,3.
2. Con cada pantalón largo y cada bota: 0 vértices de la pernera fuera de la caña de la bota (medido).
3. Lo que queda fuera de la pieza se mueve ≤ 1 mm (PROVISIONAL), y hay transición suave en el borde (sin escalón).
4. Quitar la pieza devuelve la malla de antes (idéntica). El `.glb` exportado sale con el pelo y la pernera metidos.
5. Las pruebas de piezas, pelo y física que ya pasaban siguen pasando; el control negativo salta.

## 2. Qué ya está y qué no entra

- **Ya está:** `cubre` (quitar una ranura entera: cascos, kigurumi), ranura `cabeza`, piezas rígidas con ajuste afín en
  memoria (M47), física del pelo con choques en cabeza y cuello (PE.4, F12), ajuste de piezas (M17), largos (M15).
- **No entra:** simulación de tela; física con la gorra (decisión 3b); cascos
  (ya quitan el pelo con `cubre`); deformar la pieza de encima (la gorra y la bota no cambian).

## 3. Diseño: «contenedor» (genérico, en el núcleo)

Una pieza declara en `pack.json` qué ranuras mete dentro: `"contiene": {"ranuras": ["pelo"], "centro": "Head"}`
(gorras, sombrero) o `"contiene": {"ranuras": ["ropa_piernas"], "eje": "piernas"}` (botas).

1. **Cara interior de la pieza:** rayos desde el centro (punto: el centro de la cabeza) o desde el eje (cada pierna:
   del `LowerLeg` al `Foot`) hacia fuera; el primer choque con la malla de la pieza da su radio interior en esa
   dirección. Se guarda en una rejilla de direcciones (esfera) o de alturas × ángulos (cilindro).
2. **Zona tapada:** las direcciones donde el rayo choca con la pieza. En las que no, no se toca nada; en una franja
   de ~2 cm junto al borde (PROVISIONAL) se mezcla de 1 a 0 (sin escalón).
3. **Qué se mete** (visto al probar, 2026-12-18): en modo centro, solo lo que está dentro o atraviesa la pieza (hasta
   1 cm por fuera de su cara interior) y lo unido a eso por la zona tapada (malla con las costuras de UV unidas); en la
   franja, solo lo que está junto a la pieza. Así una coleta que sale por debajo del borde, o que cuelga lejos, no se
   toca aunque su dirección cruce la gorra. Una coleta atada por encima del borde sí atraviesa: se mete (2b). En modo
   eje, toda la pernera de la zona (la ancha también entra en la bota).
4. **Meter dentro (por capas, no aplastar sobre una superficie):** en cada dirección tapada, el radio del vértice
   entre la piel y su máximo se lleva al intervalo [piel, interior − margen]. Así las capas del pelo siguen en orden
   y no se pelean con la tela (z-fighting).
5. **Formas:** lo mismo con cada forma (la cabeza más grande mueve la gorra y el pelo): posición de la forma metida
   con la pieza en esa forma; delta nuevo = metida − base metida. Aproximado al combinar formas.
   **Hecho así (más simple):** se mide con las formas y la X rígida de ahora y el mismo desplazamiento va a la base y a
   cada forma (como PieceAdjust); al soltar un deslizador se vuelve a calcular desde la malla sin meter. Tamaño de
   cabeza (Proporción, escala de hueso) no cambia nada: la gorra y el pelo escalan juntos con `Head`.
6. **Cuándo:** al poner o quitar el contenedor o la pieza de dentro, al cambiar su ajuste (M17) o su largo (M15) y al
   soltar un deslizador (como `_refit_hair`). Se parte siempre de la malla sin meter (guardada), así quitar la pieza
   devuelve la de antes.
7. **Física del pelo:** sin choque con el contenedor (3b); se revisa a mano.
8. **Peinados extremos** (afro, moños altos): se meten igual (2b).
9. **Correas sobre el pelo** (1b): una correa alrededor de la cabeza es un contenedor en modo centro (no hizo falta un
   modo propio): mete el pelo bajo ella, con la franja de mezcla a los lados. Ninguna pieza de hoy la usa: se prueba con
   una correa hecha en la prueba (la banda de la gorra).

## 4. Archivos

- `godot/addons/creador/piece_contain.gd` (nuevo): rejilla interior, zona y meter dentro (solo arrays, núcleo).
- `godot/app/body_view.gd`: llamarlo en los momentos de §3.6 (cambio mínimo).
- `godot/addons/creador/pack_library.gd`: leer y validar `"contiene"`.
- `pack.json` (y su generador) de `claude_gorras`, `claude_sombreros` y `claude_botas`, `claude_botas_futuristas`.
- Prueba nueva `pruebas/godot/probar_contener.gd`.

Son más de 3 archivos: previsto aquí (señal de alarma 1).

## 5. Partes

- **D7a:** núcleo `piece_contain.gd` + gorras y sombrero con el pelo (§3.1–3.5) + prueba.
- **D7b:** botas con la pernera (modo «eje») + prueba.
- **D7c:** correas sobre el pelo (modo «correa», 1b).

## 6. Prueba (`probar_contener.gd`)

- Por pareja (peinado × gorra/sombrero; pantalón × bota): vértices fuera de la cara interior en la zona = 0; fuera de
  la zona, desplazamiento ≤ 1 mm; quitar la pieza → malla idéntica; con la cabeza ×0,75 y ×1,3.
- Tiempo de meter el pelo al poner la gorra (PROVISIONAL, se mide).
- Se relanzan `probar_packs`, `probar_piezas`, `probar_gorra_ajustada` y las de física del pelo.
- Control negativo: quitar `"contiene"` de la gorra → falla «pelo fuera».

## 7. Trampas

- El flequillo sale por debajo de la visera: la visera no tapa la frente desde el centro de la cabeza (el rayo
  choca con la visera por delante y abajo). Medirlo; si mete el flequillo en la frente, la zona solo cuenta la copa.
- Pelo dentro de la piel tras meterlo: el mínimo es la piel + 1 mm.
- Peinados con cadenas de física: meter dentro también la malla de serie de la que se sacan las cadenas, o las
  cadenas se calculan antes de meter (que no salgan huesos fuera de la gorra).
- Pantalón con largo (M15) o dobladillo: meter después de recortar.

## 8. Resultado (2026-12-18)

`probar_contener.gd`: 45 peinados × (gorra holgada, ajustada, sombrero, correa) × (cabeza neutra, ancha y alta): 0
vértices cruzando la pieza, 0 mm movido 4 cm bajo ella; 12 pantalones × 2 botas: 0 vértices fuera de la caña (4 largos
metidos), 0 mm movido 6 cm sobre la bota; vista: poner, cambiar la cabeza y quitar; `.glb`: 0 vértices fuera. Lo más
lento, un pantalón largo: 959 ms (`MS_MAX` 1200 ms PROVISIONAL); un peinado, ~100 ms. Controles negativos: sin meter
(falla «fuera»), `BAND` 30 (falla «lejos»), no volver a la original (falla «quitar»).

## 9. Decisiones (tomadas el 2026-12-18: 1b, 2b, 3b)

1. **Correas sobre el pelo:** a) fuera de D7 (ninguna pieza de hoy cruza el pelo con una correa: los cascos con
   correa quitan el pelo) y se apunta como idea · b) dentro: una correa también es «contenedor» (mete el pelo bajo ella).
   Recomendación: **a**.
2. **Peinados que no caben** (afro, moños altos): a) la gorra los oculta (lista `"oculta": [...]` en la gorra) ·
   b) se meten igual aunque queden raros. Recomendación: **a**.
3. **Física:** a) el contenedor añade su choque al simulador del pelo (esfera o cápsula de la cara interior) ·
   b) sin física: las cadenas que cuelgan bajo el ala no tocan la gorra en reposo y basta. Recomendación: **b**
   (más simple; se revisa a mano y, si atraviesa al animar, se hace a).
