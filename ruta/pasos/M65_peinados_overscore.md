# M65 — Peinados de OverScore para el pack por defecto

> Ficha del 2026-12-16 (nivel: fuerte). Fila M65 del listado. Decisión del usuario (2026-12-16): sacar peinados del
> set CC0 OverScore Proxy 1.5, todos en un pack, que se parezcan a los de Quaternius, y él elige en la revisión visual.
> Sigue a RE.1c (`exportar_overscore.py`), F116 (`skin_shapes`), M63 (textura de mechones) y F12 (física por peinado).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** 16 peinados de OverScore en `godot/packs/overscore_pelo/`, con más polígonos, grosor, la textura de
mechones de Quaternius y su física, que no atraviesan la cabeza ni flotan.
**Hecho cuando:**
1. `exportar_overscore_pelo.py` termina con `RESULTADO: TODO BIEN` (hueco y % bajo la piel en sus límites, pesos bien,
   triángulos en 800–6000).
2. `probar_peinados_overscore.gd` da `TODO BIEN` y su control negativo salta.
3. Siguen bien `probar_packs`, `probar_pelo_toon_juego`, `probar_fisica_por_peinado` y la autoprueba.

## 2. Qué no entra (PARADA)

- Elegir peinados: los elige el usuario en la revisión visual; los que no quiera se quitan de `HAIRS` y se regenera.
- Shaders, `pack_library.gd`, `hair_physics.gd`, `hair_chains.gd`, `body_view.gd` y el pack `quaternius`: no cambian.
- Coletas con color propio (las gomas de OverScore): van con el color del pelo.
- Mapa de normales y miniaturas.

## 3. Archivos

- Nuevo: `blender/exportar_overscore_pelo.py` (usa `exportar_overscore` y `exportar_quaternius`, sin copiar).
- Nuevo: `godot/packs/overscore_pelo/` (16 `.glb` con su `.import`, `t_hair_1.png` con su `.import`, `pack.json`).
- Nueva: `pruebas/godot/probar_peinados_overscore.gd`.
- Documentos: `CREDITOS.md` y `godot/CREDITOS.txt` (una fila), listado, `PLAN.md`, `revision-visual.md`.

## 4. Diseño (una frase cada decisión)

- **Colocar:** el registro del cuerpo de OverScore sobre el nuestro de `exportar_overscore` (`source_body`, `carry`);
  `carry` solo mira la mitad x ≥ 0, así que el lado x < 0 se lleva reflejado (sirve también sin Mirror).
- **1. Más polígonos:** Mirror y Catmull-Clark (2 niveles; 1 si pasa de 6000 triángulos, 3 si no llega a 800; los dos
  PROVISIONAL); con Mirror y grosor, 2 niveles se pasan casi siempre: 12 peinados quedan con 1 nivel y 4 con 2.
- **2. Volumen:** la lámina se separa 2 mm de la piel (empuje por la normal de la piel, repartido a los vecinos) y
  luego Solidify hacia fuera con el grosor de OverScore a escala (1,7–6,8 mm); lo que el grosor aún meta, se separa
  igual. Normales suaves. Si la lámina mira a la piel, se le dan la vuelta a las caras.
- **3. Textura:** `t_hair_1.png` de Quaternius (sus mechones van en vertical, medido); UV propias: U = vuelta a la
  cabeza (2 vueltas de textura, costura detrás), V = arco desde la coronilla + lo que se aleja (raíz → punta), con la
  misma escala; la textura repite (`repeat_enable` en los shaders).
- **4. Física (F12):** `"fisica"` con los 4 valores por largo (PROVISIONAL): corto (rigidez 2, punta 1,5, arrastre
  0,6, gravedad 0), medio (1,4 / 0,8 / 0,5 / 0), largo (1 / 0,4 / 0,4 / 0,01), coleta y trenza (0,6 / 0,2 / 0,6 / 0,02).
  Las cadenas las pone `HairChains` sola: coletas y trenza, 1–3; flequillos y largos, 4–8; moños, ninguna.
- **Ligado:** como Quaternius (`bind`, `set_weights`, `hair_shapes`), pero sin la piel del párpado (la que se mueve
  > 0,5 mm con `expr_blinkLeft/Right`) ni la del brazo: el flequillo no parpadea y las coletas no siguen al brazo.
- **Medidas** (como Quaternius, `fit_failures`): hueco al cuero cabelludo frente al original en su cuerpo (los dos con
  la misma separación de 2 mm) y % bajo la piel; límites de `exportar_quaternius` (3 mm, +5 puntos).

## 5. Prueba

- Generador: 16 de 16 entran. Triángulos 1704–5072; RMS del hueco 0,74–2,57 mm; 0 % bajo la piel (todo ≥ 2 mm
  fuera); ≤ 4 influencias y suma 1. Pack 8,57 MB (16 `.glb`, 0,28–1,11 MB cada uno, y la textura 0,18 MB).
- `probar_peinados_overscore.gd` (ver su cabecera): pack, cada pieza (malla, UV, triángulos, pesos, formas de
  `cuerpo.glb`, textura y física), puesta y quitada en el editor (textura; simulador con su rigidez, arrastre y
  gravedad) y exportada a `.glb` (con textura y UV).
- Control negativo (comprobado): `body_view.set_piece` sin `settings_of(card)` → 14 FALLOS «simulador con su física».

## 6. Trampas

- Sin quitar el párpado, 16 vértices del «Flequillo sobre los ojos» y 6 del «Flequillo tapando un ojo» se ligaban a
  él (se movían al parpadear).
- El pelo junto a la oreja se mueve con las formas de oreja (F116; hasta 20 mm con `ear_height`): queda para la revisión.
- Los flequillos cuelgan delante de la cara y `HairChains` les pone cadenas: con física pueden rozar la cara.
- La coronilla es el polo de las UV: los mechones se juntan en un remolino.
- `godot/CREDITOS.txt` ya iba sin la fila de los dientes (antes de M65): `probar_licencias` lo marcará.

## 7. Juicio visual

Sí: el usuario, en el editor (pestaña Pelo), uno a uno (`revision-visual.md`, M65). Si quita alguno, se borra de
`HAIRS` y de `probar_peinados_overscore.gd` y se regenera.

## Estado

Hecho el 2026-12-16 (falta revisión visual).
