# F117 — Puño fino para mangos muy delgados

> Ficha del 2026-12-17 (nivel: simple). Fila F117 del listado; visto en M66b: la flecha de Quaternius (mango de
> 4,6 mm de radio) con «puno» deja los dedos a 4–9 mm del mango. Medido con el conversor: es la única arma con el mango
> de menos de 19 mm (las demás, de 19 a 64 mm). El usuario pidió hacerla el 2026-12-17.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la mano se cierre sobre un mango muy fino (la flecha de Quaternius) en vez de dejarlo flotando.
**Hecho cuando:**
1. `agarres.json` «manos» tiene la postura `puno_fino` con su giro en las dos manos (la izquierda, en espejo);
   las demás posturas no cambian.
2. `scripts/exportar_armas_cc0.py` da `puno_fino` a los mangos de hasta 8 mm de radio (hoy solo la flecha); el resto del
   `pack.json` y todos los `.glb` salen iguales.
3. Con `puno_fino`, la flecha no sale por la piel (≤ `OUT_MAX`) y al menos 3 dedos la tocan (≤ `TOUCH_MM`), como pide
   `probar_armas_cc0` a toda pieza con «postura» (límites ya aprobados en M66b; no se tocan).

## 2. Archivos

- `godot/addons/creador/agarres.json` (postura y giros `puno_fino`, y su nota).
- `scripts/exportar_armas_cc0.py` (`POSTURE_BY_RADIUS`) → `godot/packs/quaternius_armas/pack.json` (solo la flecha
  gana `"postura": "puno_fino"`).
- `pruebas/godot/probar_armas_cc0.gd`: control nuevo (la flecha con «puno» no la rodea).
- Listado (F117), `PLAN.md`, `revision-visual.md`.

## 3. Diseño (una frase cada decisión)

1. **Postura:** los dedos más cerrados que «puno» y el pulgar encima; los grados, buscados con la medida de
   `probar_armas_cc0` (como M66b).
2. **Sitio:** el giro de «puno», con el mango más cerca de la palma (por la misma recta por la que `puno_medio` lo aleja).
3. **Umbral:** 8 mm de radio (la flecha mide 4,6; la siguiente, 19,1), en el conversor como las otras posturas.

## 4. Prueba

`probar_armas_cc0.gd` (sin ventana): la flecha pasa las dos comprobaciones de toda pieza con «postura». Control nuevo
dentro de la prueba: la flecha en «puno» no tiene 3 dedos a ≤ 3 mm (medido en M66b: 4–9 mm). Que detecta el fallo: la
flecha sin «postura» en `pack.json` → falla «la mano la rodea» deja de mirarse; por eso el control.

## 5. Riesgos

- Si ningún cierre de dedos llega a 3 dedos a ≤ 3 mm sin salir por la piel, parar y decirlo (alternativa del listado:
  la flecha sin agarre de puño).

## 6. Juicio visual

En el editor, la flecha de Quaternius en la mano: ¿la mano la agarra cerrada, sin dedos que la atraviesen?

## 7. Hecho (2026-12-17)

Buscado con la medida de la prueba (4 sitios × 18 cierres): el mejor, dedos 50·80·60 con el sitio de «puno» (0 celdas
fuera; dedos a 0 / 0,3 / 0 / 6,9 mm). Acercar el mango a la palma (4 a 12 mm, §3.2) daba más celdas fuera y dedos más
lejos: el giro de `puno_fino` es el de «puno» (desvío del §3.2). Rompiendo la postura (dedos de «puno»), 1 FALLO.
