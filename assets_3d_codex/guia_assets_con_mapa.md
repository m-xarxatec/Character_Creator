# Guía: assets con mapa del cuerpo

Para los agentes que modelan assets. El diseño y las medidas están en `ruta/pasos/mp_mapa_cuerpo.md`; aquí, solo cómo
se hace.

## Qué es

Una prenda que sigue al cuerpo necesita las formas del cuerpo (Complexión, Grasa, Pecho…). En vez de guardarlas
en el `.glb` (cientos de copias, MB), la pieza trae `<pieza>.mapa`: para cada vértice, de qué vértices de la piel
cuelga (hasta 8 anclas), con qué peso, y opcionalmente su altura sobre la piel y un mínimo de movimiento. Al ponerla,
el núcleo (`BodyFit`) calcula las formas. Pesa de 4 a 6 veces menos y sale igual (≤ 0,1 mm).

## Qué piezas lo llevan

- **Sí**: las que mueven cada vértice como una mezcla fija de la piel (`Σ w · d[ancla]`), con o sin altura y mínimo:
  maillots, bikini, bomber, armadura, zapatillas, botas, guanteletes, alas, sudadera, vestido…
- **Formas propias** (`FORMAS_PROPIAS`): las formas que usan otra mezcla (las del pecho del vestido, que «cuelgan») se
  quedan en el `.glb`; mandan por nombre sobre las calculadas.
- **No**: las rígidas que siguen a un punto (colas, tentáculos, orejas), las afines por ejes (cascos, sombrero), las
  de más de 8 anclas (gorra, falda) y las de otra cuenta (coraza, mono del traje). También si `fit_primera_s` pasa de
  1 s con 4 hilos (eva) o si con el mapa no pesa menos.

## Receta

1. **Anclas con la piel soldada**: `sud.nearest_skin(puntos, 8, máscara)` da `si` (índices de la piel soldada,
   `sud.P0`) y `sw` (pesos que suman 1). Nunca índices del `.glb` del cuerpo a mano.
2. **Escribir**:
   - Si la pieza va por `generar_bikini.write` (o `cortes.build`): pasa `own=FORMAS_PROPIAS`; devuelve
     `(sha, formas, mapa)` y escribe `<pid>.mapa` en `bk.OUT`.
   - Si tiene su propio `write_glb`: deja en el `.glb` solo las formas propias y llama a
     `herramientas/mapa.write_map(ruta, v, si, sw, alturas, minimos, umbral_previo, umbral_final)` con los mismos
     umbrales que su cuenta (forma ≥ 0,5 mm → `umbral_previo` 0,0005). `write_map` pasa `si` al `.glb` (`_first`).
3. **Ficha**: `tr.card(..., mapa=mapa)` añade `"mapa": {"archivo", "sha256"}` al `pack.json`. La pieza debe llevar
   `sigue_al_cuerpo: true` y no puede tener `corte`, `derivada` ni `generador` (el pack se rechaza).
4. **Dónde**: el generador escribe en `godot/packs/<id>/` (una sola copia). Cada `.glb`, con su `.glb.import`
   (`[remap]`, `importer="keep"`); el `.mapa` no lleva `.import`. Los `.glb` y `.mapa` van por Git LFS.
5. **Licencia y créditos**: los assets nuevos van con `"licencia": "CC0-1.0"` en su `pack.json` y una fila del pack en
   `CREDITOS.md` y en `godot/CREDITOS.txt` (iguales): autor «GameMolde», licencia «CC0 1.0», el generador en «De dónde
   sale». Y su tamaño en `CLAUDE_MAX_BYTES` de `probar_packs.gd` (PROVISIONAL).

## Cómo comprobarlo

1. Referencia: regenera la pieza **sin** mapa (`own=None`) con el cuerpo actual, en una copia, y guárdala fuera.
2. Regenera con mapa en su sitio y compara (desde la raíz):
   `godot --headless --path godot -s ../assets_3d_codex/herramientas/comparar_mapa.gd -- <nuevo.glb> <nuevo.mapa>
   <referencia.glb> [--corte=0.00001]` → `RESULTADO: TODO BIEN`. `--corte` es el del `write_glb` del asset (0,2 mm
   por defecto; la sudadera, 0,01 mm).
3. Antes del commit: `git lfs ls-files | grep '\.mapa'` muestra el mapa nuevo; `probar_packs`, `probar_piezas` y
   `probar_licencias` en `TODO BIEN`.

Qué mira `comparar_mapa`: cada forma y 5 cuerpos horneados a ≤ 0,1 mm (con las formas guardadas como las guarda su
`write_glb`); la diferencia exacta, aparte (≤ 1 mm); los vértices del **filo** (a ≤ 1 µm de un umbral) quedan fuera,
y no pueden pasar del 0,5 % de la pieza; el tamaño se da siempre y falla si no baja; `fit_s` y `fit_primera_s` ≤ 1 s
con 4 hilos.

## Errores típicos

- **Índices sin `_first`**: con índices del `.glb` (o sin pasar los soldados por `write_map`) la huella no lo ve
  (se calcula con los mismos índices): lo ven las formas de `comparar_mapa`.
- **`own=()` frente a `None`**: `()` es «con mapa y sin formas propias»; `None`, «sin mapa». Compara siempre con
  `is not None`, nunca con `if own:` (`()` es falso). Lo prueba `herramientas/probar_own.py`.
- **Finales de línea CRLF**: algunos generadores (`generar_sudadera.py`, `generar_mascara.py`) son CRLF. Edita sin
  cambiarlos (lee y escribe bytes) y mira que `git diff --stat` solo cuente lo que cambiaste.
- **Pack del cuerpo viejo**: si el `.glb` del pack no coincide con el generador de hoy, es del cuerpo anterior;
  la referencia se regenera, no se copia del pack.
- **Umbral distinto**: la cuenta del mapa corta por la componente mayor (no por la longitud) y con una sola mezcla
  por pieza; si el asset usa otra cosa, esas formas son propias o la pieza va sin mapa.
