# M66 — Integrar las armas CC0 descargadas

> Ficha del 2026-12-14 (nivel: medio). Fila M66 del listado. Usa la receta de M20a–M20c (objeto rígido de pack con
> zonas en `COLOR_0`, sin campos nuevos), F72 y M38b (giro de partida en la mano) y F73 (sale en Accesorios).
> Escrita tras leer `rigid_piece.gd`, `hand_grip.gd`, `agarres.json`, `pack_library.gd` (`_check_zones`),
> `claude_objetos/generar_objetos.py` (`write_glb`), `probar_packs.gd`, `probar_objetos_agarre.gd`,
> `probar_licencias.gd`, `probar_zonas_packs.py` y los OBJ+MTL de `recursos_externos/armas_cc0/` (F32).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** todas las armas de los dos paquetes CC0 de F32, como piezas de pack, para que el usuario las pruebe en
el editor y elija con cuáles se queda (la revisión visual decide; aquí no se descarta ninguna por gusto).
**Hecho cuando:**
1. Pack `quaternius_armas` con las 24 armas de Quaternius LowPoly Medieval Weapons y pack `kaykit_armas` con las 6
   armas de KayKit Mini-Game Variety Pack 1.2 (espada, arco, flecha, blaster, bomba, tirachinas).
2. Cada una, rígida (`sigue_al_cuerpo: false`), en su agarre de serie (escudos y arcos en `socket_hand_l`, el resto en
   `socket_hand_r`), con una zona por material del original, en metros.
3. `probar_packs`, `probar_licencias`, `probar_objetos_agarre`, `probar_objetos_accesorios` y la prueba nueva en verde;
   sin campos nuevos en `pack.json`; núcleo, presets, malla y huesos sin cambios.

## 2. Archivos

- Conversor: `scripts/exportar_armas_cc0.py` (Python puro) → `godot/packs/quaternius_armas/` y
  `godot/packs/kaykit_armas/` (`pack.json`, un `.glb` y su `.glb.import` por arma).
- Créditos: las dos filas de F32 en `CREDITOS.md` y `godot/CREDITOS.txt` (iguales) pasan a ser las de los packs;
  la sección de F32 en `assets_3d_codex/plan_assets.md`.
- Prueba nueva: `pruebas/godot/probar_armas_cc0.gd`.
- No se tocan: núcleo (`godot/addons/creador/`), `app/`, `agarres.json`, formato de `pack.json`, límites existentes,
  `godot/packs/quaternius/` y `blender/exportar_quaternius.py` (M63), listado, `PLAN.md`, `CLAUDE.md`.

## 3. Diseño (una frase cada decisión)

1. **De OBJ+MTL, sin Blender:** el OBJ es texto con un material por cara y el MTL da su color; se leen con Python, sin
   abrir `.blend` ni FBX y sin ejecutar nada del paquete.
2. **El `.glb` como el de `claude_objetos`:** una malla, `POSITION` + `NORMAL` + `COLOR_0`, un material, `importer="keep"`.
3. **Zonas:** cada material del OBJ es una zona (código `[r, g, b]` de 0/1; la 0, la de más caras, con el color de la
   pieza) con su color del MTL pasado de lineal a sRGB; nombre en español y material de `materiales.json`.
4. **Ejes (los de M20a y M38b):** agarre en el origen, largo por +Y y filo, hoja o cabeza hacia +Z (los nudillos);
   arcos con el vientre hacia +Z y la cuerda detrás; escudos con la cara hacia +Z y el asa en el origen.
5. **Agarre:** el centro de la sección del arma en un punto de su eje elegido a mano por arma (mango de espadas y
   dagas, parte baja del mango en hachas, martillos, lanza y guadaña), o un punto dado (arcos, escudo celta, bomba).
6. **Escala:** Quaternius, una sola (0,2) para todo el pack, que respeta las proporciones del autor (espada de 1,09 m);
   KayKit, una por arma (son juguetes sin escala común): espada 0,75 m, arco 0,93 m, flecha 0,68 m, blaster 0,45 m,
   bomba 0,21 m, tirachinas 0,33 m.
7. **KayKit, un color:** cada arma trae 3 colores de equipo con la misma malla; se usa la azul y el color de equipo es
   una zona que se recolorea.
8. **Ids sin choques:** distintos de los de los demás packs (p. ej. `hacha_guerra`, `rodela`, `espada_kaykit`), porque
   el id es el nombre del nodo y de sus superficies en el `.glb`.
9. **Categorías:** `espada`, `daga`, `hacha`, `martillo`, `lanza`, `guadana`, `arco`, `flecha`, `escudo`, `blaster`,
   `bomba`, `tirachinas`; las que no están en `agarres.json` usan la postura de defecto (puño), sin tocar el núcleo.
10. **Normales:** las del OBJ; KayKit no las trae: de cara, suavizadas entre caras a menos de 40°.

## 4. Prueba (`probar_armas_cc0.gd`, sin ventana, con el programa entero)

- Los dos packs se leen sin avisos, con 24 y 6 piezas, CC0, ids que no están en otro pack.
- Cada arma: se pone en su agarre de serie; sus códigos `COLOR_0` son los de sus «zonas» (de 2 a 8, materiales que
  existen); su lado mayor, en metros entre `MIN_M` y `MAX_M`; el agarre (origen) dentro de su caja.
- Cada pack pesa como mucho lo medido. Un arma de cada pack sale en el `.glb` con una superficie por zona.
- Control negativo: escala 1 en vez de 0,2 en Quaternius → falla «tamaño»; una zona quitada de `pack.json` → falla «zonas».

## 5. Riesgos

- Los giros y agarres son de partida: en reposo el arma no queda «empuñada» del todo; se ajusta con «Colocar».
- El zip de Quaternius no trae archivo de licencia: vale la línea CC0 de su página (D39, `LICENCIA.txt` de F32).
- Escudos de Quaternius de 40 cm (proporción del autor): más pequeños que los de `claude_escudos`.

## M66b — Puño según el grosor del mango

> Ficha del 2026-12-14 (nivel: medio). Lo pidió el usuario tras probar M66 en el editor: varias armas (sobre todo las
> de KayKit, de mango gordo) atraviesan la palma. Decisión del usuario: no adelgazar las armas; la mano se abre según
> el grosor de cada mango, sin cambiar las mallas.

### 1. Objetivo y «Hecho cuando»

**Objetivo:** que ningún arma de `quaternius_armas` ni de `kaykit_armas` salga por la piel de la mano más que el hacha
de `claude_objetos` (la referencia, que se ve bien; los escudos, con «asa», más que el escudo de `claude_escudos`), con
los dedos tocando el mango.
**Hecho cuando:**
1. `agarres.json` «manos» tiene las posturas `puno_medio`, `puno_ancho` y `bola` (bomba), con sus `giros` en las dos
   manos (la izquierda, en espejo); `puno`, `asa` y `esfera` no cambian.
2. Una pieza puede traer `"postura"` en `pack.json`; `HandGrip.posture_of` la usa antes que la de su categoría si existe
   en la tabla; `PackLibrary` rechaza una que no sea texto.
3. `scripts/exportar_armas_cc0.py` calcula el radio de cada mango y escribe la postura; los `.glb` salen iguales
   (mismo sha256).
4. `probar_armas_cc0` (ampliada), `probar_mano_agarra`, `probar_objetos_agarre`, `probar_objetos_accesorios`,
   `probar_packs` y la autoprueba, en verde.

### 2. Archivos

- `godot/addons/creador/agarres.json`, `godot/addons/creador/hand_grip.gd` (`posture_of`),
  `godot/addons/creador/pack_library.gd` (validar «postura»).
- `scripts/exportar_armas_cc0.py` → `pack.json` de `quaternius_armas` y `kaykit_armas` (los `.glb`, iguales).
- `pruebas/godot/probar_armas_cc0.gd`.
- No se tocan: las mallas, `puno`/`asa`/`esfera` y sus giros, las armas de `claude_*`, el pelo, listado, `PLAN.md`,
  `CLAUDE.md`, límites existentes.

### 3. Diseño (una frase cada decisión)

1. **Medida de «sale por la piel»:** la franja del mango (±5 cm en la pieza) se parte en celdas (6 mm de alto × 15°
   alrededor del eje +Y); en cada celda con piel de la mano, si la piel de más afuera (la que se ve) queda dentro del
   arma, el arma sale ahí. Dentro = rayo que cruza el mango contando vueltas (vale con piezas de varias partes metidas
   unas en otras) con todas las mallas y superficies; la piel, con la pose de ahora (`CharacterBox`, todos los vértices,
   dedos incluidos).
2. **Por qué no otras:** contar piel dentro del arma no sirve: con el hacha de referencia ya hay ~300 vértices dentro
   (las yemas se hunden en el mango y no se ven); y la zona «Manos» de `ZoneRay` es solo la palma (los dedos son «Dedos»).
3. **Rodea:** lo más cerca que llega cada dedo (falanges intermedia y distal) al arma; con «postura», al menos 3 de los
   4 dedos a ≤ 3 mm (el meñique puede quedar fuera, al final del mango o donde se curva).
4. **Posturas por grosor:** `puno` (hasta 20 mm de radio, la de siempre), `puno_medio` (de 20 a 40 mm) y `puno_ancho`
   (más: el arco de KayKit, 60 mm): el giro de `puno` con el mango 17 y 64 mm más lejos de la palma y los grados de
   dedos y pulgar buscados por coordenadas con la medida (`puno_medio`, con 7 armas de 21 a 34 mm a la vez).
5. **Bomba:** postura `bola`: +Y de la pieza (la bola sale de su origen hacia +Y) por la normal de la palma, 32 mm
   fuera de ella, y los dedos abiertos alrededor.
6. **Radio del mango:** en el conversor, mediana en los cortes y = −2 a +2 cm (cada 5 mm, donde apoyan los dedos) de lo
   más lejos del eje que llega el arma a menos de 7 cm de él; los escudos siguen con «asa» (sin «postura») y la bomba
   va por categoría (`POSTURE_BY_CATEGORY`).
7. **Control negativo dentro de la prueba:** la espada de KayKit con «puno» tiene que salir (la medida detecta el fallo).

### 4. Prueba (`probar_armas_cc0.gd`)

- Referencias: hacha, celdas fuera ≤ `OUT_MAX`; escudo redondo de `claude_escudos`, ≤ `OUT_MAX_ASA` (PROVISIONALES,
  sus medidas: 11 y 30).
- Cada arma de los dos packs, sola en su mano: celdas fuera ≤ `OUT_MAX` (`OUT_MAX_ASA` con «asa»); con «postura»,
  ≥ 3 dedos a ≤ 3 mm.
- Control: la espada de KayKit en «puno» supera `OUT_MAX`.
