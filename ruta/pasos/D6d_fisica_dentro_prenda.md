# D6d — Física en las partes que cuelgan dentro de una prenda

> Ficha del 2026-12-17 (nivel: fuerte). Fila D6d del listado; sigue a `ruta/pasos/D6_fisica_cuelga.md` (§5d).
> Escrita tras leer `piece_chains.gd` (D6a, D6b), `assets_3d_codex/herramientas/fisica_pack.py` y medir las islas de
> los `.glb` de los packs (2026-12-17, script de solo lectura). **Aprobada el 2026-12-17:** A, A y A (§8); movimiento simple, sin afinar: los arreglos los hará el usuario al repasar los assets.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que se muevan solas las partes que cuelgan dentro de una prenda, sin llevarse el resto de la prenda:
mangas sueltas (leotardo blanco, vestidos 1, 2 y 4), cordones y pompones del kigurumi y cintas de la chaqueta negra.
**Hecho cuando:**
1. Cada una de esas piezas lleva sus cadenas y la parte que cuelga se mueve al animar (andar): más de 1 cm respecto
   a sin física (PROVISIONAL).
2. El resto de la prenda (tronco, falda con su anillo) se mueve **igual** que sin estas cadenas: < 0,1 mm (PROVISIONAL).
3. Quieta, en reposo, la pieza queda idéntica a sin física (< 0,1 mm, como D6a).
4. Pesos ≤ 4 que suman 1; sale en el `.glb` + `.tscn` como D6a.
5. Las entradas sin «alcance» (colas, tentáculos, faldas, conejo) y el pelo salen **idénticos** a antes.

## 2. Qué ya está y qué no entra

- **Ya está:** cadenas por eje («desde») y por anillo (D6a, D6b), simulador con choques, salida `.glb` + `.tscn`.
- **Medido (islas, soldadas por posición):** todas las partes que cuelgan son **islas sueltas** de la malla: mangas de
  gasa y sus cintas (leotardo), mangas campana (vestido 1), mangas y volantes (vestidos 2 y 4), cordones y pompones
  (kigurumi) y las dos cintas (chaqueta). Las piezas están en pose A.
- **El kigurumi no tiene orejas** (se quitaron, `plan_assets.md` K): solo cordones y pompones.
- **No entra:** el vestido 3 (mangas cerradas en el puño, D6c); tela simulada; choques con el brazo; pesos del
  kigurumi sin rasgarse (`plan_assets.md` J).

## 3. Pasos

Un solo paso (D6d): núcleo, generadores y prueba.

## 4. Archivos

- Núcleo: `godot/addons/creador/piece_chains.gd` (lo único que cambia del núcleo; `pack_library.gd` ya valida con
  `check_entry`).
- Herramienta: `assets_3d_codex/herramientas/fisica_pack.py` (`cadena(..., alcance=None)`).
- Generadores (excepción de assets, regla 1): `claude_leotardo_mangas`, `claude_vestido_mangas`,
  `claude_vestido_mangas_2`, `claude_vestido_mangas_4`, `claude_kigurumi/generar_kigurumi.py` (o `generar_capucha.py`)
  y `claude_chaqueta_negra`; con ellos, su `pack.json`. Si al regenerar cambia algo más que `pack.json` (el `.glb`),
  se para y se dice (señal 6).
- Prueba nueva: `pruebas/godot/probar_fisica_prendas.gd`. Se relanzan `probar_fisica_piezas`, `probar_fisica_faldas`
  y `probar_fisica_pelo`.
- Registro: listado, `PLAN.md`, `assets_3d_codex/plan_assets.md` (filas de las 6 piezas) y esta ficha.

## 5. Diseño

1. **Entrada:** la de D6a con una clave más, `"alcance": metros`. Con ella, la cadena solo se lleva las **islas cuyo
   centro** está a menos de «alcance» de su eje; si hay varias cadenas, la más cercana (como hoy). Las islas que no
   están cerca de ninguna conservan sus pesos. Sin «alcance», todo igual que hoy (cada isla a la cadena más cercana).
2. **Pesos:** los de D6a: lo de antes de «desde» sigue al cuerpo y pasa a la cadena en `FADE`.
3. **Mangas:** raíz `LeftLowerArm`/`RightLowerArm`, eje por el centro de la manga desde el codo hasta el bajo: la
   parte de arriba sigue al brazo y desde el codo cuelga. El generador escribe el eje (sabe dónde está la manga).
4. **Cordones y pompones:** una cadena por lado, raíz `UpperChest`, eje del cordón hasta el centro del pompón
   (cordón y pompón son dos islas, las dos dentro de «alcance»).
5. **Cintas de la chaqueta:** una cadena por cinta, raíz `Hips`, de arriba al bajo.
6. **Valores:** los de serie de `fisica_pack` (gravedad 0: quieta no se mueve). Se afinan en la revisión visual.
7. **Validación:** `check_entry`: «alcance», si está, es un número > 0.

## 5b. Lo que cambió (2026-12-17)

- **Eje:** `fisica_pack.colgante` (de «desde» al centro de lo más lejano de los vértices de la parte) y `manga` (del codo
  hacia la mano, raíz en el antebrazo, «alcance» 0,10); cintas de la chaqueta, raíz `Hips`, «alcance» 0,02. Segmentos 4,
  `radio` 0,02, valores de serie.
- **Kigurumi, sin física (F125):** el cordón va unido a la capucha (`bridge_open`): solo se llevaría el pompón.
- **Regenerados los packs:** solo cambia `pack.json` (`.glb` y `.mapa`, iguales).
- **`probar_fisica_faldas`:** mira solo la entrada del anillo; el simulador y el `.glb` cuentan también las cadenas de
  las mangas (hijas de `LeftLowerArm`/`RightLowerArm`).
- **Medido al andar:** lo que cuelga se aparta de 42 mm (cintas) a 278 mm (mangas del leotardo) de sin física; lo demás,
  < 0,04 mm. Las cadenas se llevan del 0,8 % (chaqueta) al 22,9 % (vestido 4) de la prenda.

## 6. Prueba (`probar_fisica_prendas.gd`)

- Las 6 piezas: crean sus cadenas; en reposo, < 0,1 mm; pesos ≤ 4 que suman 1.
- Andar, a mitad del clip: la punta de cada parte que cuelga se aparta > 1 cm de donde va sin física, y los vértices
  de las islas sin cadena, < 0,1 mm (PROVISIONAL).
- Una entrada sin «alcance» (cola): misma malla y pesos que antes.
- Control negativo: sin «alcance» (todas las islas a la cadena) → FALLO en el tronco.
- Medida (se informa, sin límite): cuánto entran el pompón en el pecho y la manga en el muslo.

## 7. Trampas

- La manga cruza el codo: con la raíz en el antebrazo, lo de antes de «desde» (codo) debe conservar sus pesos.
- Una prenda con anillo (vestidos) y mangas: el anillo ya deja fuera lo que va con los brazos; las mangas no deben
  tocar los pesos de la falda.
- Varias cadenas con raíces distintas en la misma pieza: nombres `x_<pieza>_<k>` y binds como en D6a.
- Regenerar el pack no debe cambiar el `.glb` (si el generador da otro resultado que el de hoy, se para).

## 8. Decisiones tomadas (2026-12-17, usuario: A, A y A)

- **P1 — Cómo se limita la cadena.** **A)** Por islas: las de centro a menos de «alcance» del eje. **B)** Por zona de
  color de la prenda. **C)** Vértice a vértice, por distancia al eje. Recomendado: A (todas son islas sueltas; B falla
  porque las zonas son de material: la manga del vestido 1 comparte zona con otras partes; C se lleva la tela del
  pecho que queda bajo el cordón).
- **P2 — Desde dónde se mueve la manga.** **A)** Desde el codo (raíz en el antebrazo). **B)** Toda la manga desde el
  hombro (raíz en el brazo). Recomendado: A (con B, al doblar el codo, la manga no se dobla con él).
- **P3 — Cordones del kigurumi.** **A)** Como lo demás: quietos no se mueven, solo al animar. **B)** Péndulo con
  gravedad (se balancean más, pero quieto ya no queda idéntico). Recomendado: A.
