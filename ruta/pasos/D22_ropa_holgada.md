# D22 — Ropa holgada

> Ficha del 2026-12-17 (nivel: fuerte). Fila D22 del listado. Escrita tras leer `godot/addons/creador/body_fit.gd`
> (MP.1a: la cuenta de cada forma) y `ruta/pasos/mp_mapa_cuerpo.md` (§11: «holgura por vértice», la idea de partida).
> **Aprobada el 2026-12-17 (usuario): A, A y A** (§8); tras D22a (§9), **P4 = B** y el pecho, aceptado. Después,
> movimiento en la ropa holgada: D30 del listado.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la ropa suelta (sudadera, chaqueta, kigurumi, cargo, jersey…) no copie cada bulto de la piel al
cambiar el cuerpo: los cambios grandes (más alto, más ancho, más pecho, más barriga) sí la mueven; los pequeños
(abdominales, ombligo, costillas, definición de músculos, pezones) no se marcan en la tela.
**Hecho cuando:**
1. Con los deslizadores que marcan bultos pequeños al máximo, en una prenda holgada la tela separada de la piel se
   marca menos que hoy: su alta frecuencia (rms, medida de D22a §9) baja al menos un 20 % en la sudadera (PROVISIONAL;
   medido 27 % con R = 3 cm).
2. La tela no entra en la piel más que hoy (medido con los cuerpos extremos de las pruebas de prendas).
3. Las prendas ceñidas (bikini, leotardo, mallas, bodysuits, armadura) y las piezas sin mapa salen **idénticas** a
   hoy (≤ 0,01 mm), aunque tengan lazos o costuras separados. En las mixtas (leotardo con mangas, vestidos) solo se
   suaviza la zona con mucha tela; lo pegado de esa prenda sale idéntico.
4. En reposo (cuerpo neutro) toda prenda sale idéntica a hoy.
5. Ponerse la prenda no tarda más de lo que permite `FIT_MAX_S` (MP: 1,0 s más que hoy) — medido.

## 2. Qué ya está y qué no entra

- **Ya está:** `BodyFit` (MP.1a): cada vértice de la pieza cuelga de hasta 8 anclas de la piel y en cada forma se mueve
  como su mezcla, más su altura sobre la normal (que gira con la forma). Las alturas solo vienen en algunos mapas.
- **No entra:** tela simulada; ropa importada (D21, quitada del listado); pliegues nuevos; la física (D6).

## 3. Pasos

| Subpaso | Qué deja hecho | Nivel |
| --- | --- | --- |
| **D22a** | Medir sin tocar el programa (script en el scratchpad): qué formas del cuerpo hacen bultos pequeños, cuánto se marcan hoy en 2–3 prendas holgadas y cómo quedan con 2–3 radios de suavizado; coste en tiempo | Fuerte |
| **D22b** | Núcleo: el suavizado en `BodyFit` y su prueba | Fuerte |
| **D22c** | Ajuste fino: radio y holgura de serie elegidos por el usuario en el editor; campo opcional por pieza si hace falta | Medio |

## 4. Archivos

- D22a: ninguno del repo (scratchpad). Informe con medidas.
- D22b: `godot/addons/creador/body_fit.gd` (lo único del núcleo); prueba nueva `pruebas/godot/probar_ropa_holgada.gd`.
  Se relanzan las de mapa y prendas (`probar_body_fit*`, `probar_mapa*`, `probar_largo_prendas`, `probar_packs`,
  `probar_piezas`).
- D22b también (P4 = B): `pack_library.gd` (campo opcional `"holgura": true|false` en la ficha de la pieza; sin él,
  automático) y, solo si una prenda no se arregla sola, su generador y su `pack.json`.
- D22c: ninguno nuevo; el radio (3 o 5 cm) lo elige el usuario en el editor.

## 5. Diseño (D22b, con las opciones recomendadas)

1. **Holgura por zona** (0 = pegado, 1 = suelto), automática: altura de cada vértice = (p − mezcla de sus
   anclas)·normal; la de la **zona** = mediana de las alturas de la prenda en un radio de unos 3 cm alrededor (así un
   lazo o una costura sueltos no cuentan como tela holgada); `h = clamp((zona − PEGADO) / (SUELTO − PEGADO), 0, 1)`
   con PEGADO y SUELTO elegidos en D22b para que las ceñidas den h = 0 en todo (de partida 4 mm y 2,5 cm). Campo
   `holgura` del `pack.json`: `false` → h = 0 en toda la pieza; `true` → sin el umbral de pieza (si lo hubiera).
2. **Movimiento suavizado de cada ancla:** al ponerla, cada ancla que usa la prenda guarda unos vecinos de la piel
   dentro de un radio R (3 cm, gaussiana σ = R/2; como mucho N = 24 vecinos). En cada forma, su
   movimiento suave = media ponderada del movimiento de esos vecinos.
3. **Mezcla:** desplazamiento del vértice = Σ peso·[(1 − h)·movimiento del ancla + h·movimiento suave]; el giro de la
   normal, igual con las normales (lo pegado, como hoy).
4. Todo en `BodyFit` al poner la pieza: sin cambiar el formato de los packs ni los generadores.

## 6. Prueba (`probar_ropa_holgada.gd`)

- Una prenda holgada (p. ej. sudadera o cargo) con los deslizadores de bultos al máximo: la tela suelta se marca menos
  que sin D22b (medida de D22a, PROVISIONAL); no entra en la piel más que hoy.
- Ceñidas (bikini, leotardo, bodysuit dorado, mallas tecno): idénticas a hoy (≤ 0,01 mm). Mixta (leotardo con
  mangas): el cuerpo pegado, idéntico; las mangas sueltas, suavizadas. `holgura: false` en una holgada: idéntica.
  Reposo: idéntica.
- Tiempo de ponerla, como MEDIDA, dentro de `FIT_MAX_S`.
- Control negativo: h = 0 en todo → falla «se marca menos».

## 7. Trampas

- Las anclas están en el cuerpo soldado (`c["rest"]`); los vecinos, también (no los vértices partidos por las UV).
- Una prenda con capas (forro y tela, interior y exterior) debe suavizar igual las dos o se cruzan: la holgura sale de
  la altura de cada una.
- Cerca de un borde (cuello, puños) la holgura cambia: sin escalones (h continua).
- Las formas propias del `.glb` (las que el mapa no reproduce) no pasan por aquí.
- La caché del cuerpo es por especie: los vecinos de cada ancla dependen solo del cuerpo (caben en ella).

## 8. Decisiones tomadas (2026-12-17, usuario: A, A y A)

- **P1 — De dónde sale la holgura.** **A)** Automática por la distancia de la tela a la piel (lo pegado, igual que
  hoy; lo separado, suavizado), sin tocar los packs. **B)** Solo en las piezas que lo digan en `pack.json`.
  **C)** Pintada vértice a vértice por cada generador (mapa nuevo). Recomendado: A (sirve para todas sin regenerar
  nada; B y C obligan a repasar cada prenda).
- **P2 — Dónde se suaviza.** **A)** En el núcleo, al poner la prenda (vecinos de cada ancla). **B)** En los
  generadores (anclas más repartidas en el mapa). Recomendado: A (con 8 anclas, B apenas suaviza y hay que regenerar
  todas las prendas).
- **P3 — Cuánto se suaviza.** **A)** D22a prueba 2–3 radios y tú eliges viéndolo en el editor (D22c). **B)** Un radio
  fijo de 3 cm desde el principio. Recomendado: A.

## 9. D22a (2026-12-17): medidas (scratchpad `d22a/`)

- Bultos: no hay deslizador de abdominales; vienen de Músculo, Grasa, Complexión y Pecho › Volumen (vientre ≤ 4 mm).
- Marca de bultos (alta frecuencia, rms de |desplazamiento − su media gaussiana de 3 cm|, tela a ≥ 1 cm de la piel;
  cuerpo Músculo 1, Grasa 0, Complexión 0): baja con R = 3 cm, N = 24 un 27 % (sudadera), 28 % (kigurumi), 19 %
  (jersey), 31 % (cargo); con R = 5 cm, 25–44 %.
- Penetración con R = 3: igual que hoy en el tronco; el cargo mejora (39 → 0 mm). Pecho grande: la tela suelta lo sigue
  un 5–15 % menos (aceptado por el usuario).
- Tiempo con R = 3 (4 hilos): +0,1 a +0,9 s (el jersey, el que más). N = 48 no aporta con R = 3.
- **Alarma §3.8:** con holgura por vértice las ceñidas NO salían idénticas (lazos y costuras > 4 mm: bikini 1,4 mm,
  leotardo 1,8 mm; bodysuit dorado con partes a 21 mm). De ahí P4.

## 10. Decisión P4 (2026-12-17, usuario: B y «las ceñidas fuera; en las mixtas, solo la zona con más tela»)

- **P4 — Ceñidas.** A) umbral automático por pieza; **B) automático + campo opcional `holgura` en `pack.json`**; C) solo
  las marcadas. Con la holgura **por zona** (§5.1) las mixtas solo suavizan su parte holgada.

## 11. D22b hecho (2026-12-17; aprobado temporal por el usuario hasta su revisión visual)

- `body_fit.gd`: holgura por zona (percentil 10 de las alturas en 6 cm, de 8 a 12 mm) y h = mín(zona, vértice: de 4 a
  25 mm); suave con R = 3 cm y 24 vecinos (caché de la especie); con `loose = false`, la cuenta de antes. Todo PROVISIONAL.
- `pack_library.gd`: campo opcional `holgura` (true/false, solo con `mapa`); `body_view.gd` lo pasa. `"holgura": false`
  en el traje futurista y el arnés de tiras (generador y `pack.json`; `.glb` y `.mapa` sin cambiar).
- Medido: sudadera −26 %, kigurumi −28 %, cargo −28 %, jersey −12 % (aceptado; afinar en D22c); 17 ceñidas idénticas
  (0,0000 mm); tiempo +0,16 s (sudadera) a +0,74 s (peor pieza).
- `probar_mapa_cuerpo`: sus referencias MP.1a, sin holgura (`fit_file(..., "", false)`; aprobado).
- `probar_largo_prendas`: 4 fallos en la manga de `vestido_mangas`, ya presentes antes de D22 (comprobado en HEAD).

## 12. D22c cerrado (2026-12-17, recomendación aplicada por orden del usuario)

- Radio de serie: 3 cm (`LOOSE_RADIUS`); el jersey se queda en −12 %. Sin cambios de código. Si en la revisión visual
  quiere más suavizado: `LOOSE_RADIUS` 0,05 (5 cm: −25 a −44 %, +0,3 a +1,3 s, el kigurumi entra algo más en el pecho).
