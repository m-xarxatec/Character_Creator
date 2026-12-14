# Formato de `datos/` (versión 3)

Una carpeta por especie (`datos/humana/`, …). El núcleo no supone que solo existe la humana.
Lo genera `blender/exportar_datos.py` (paso 2.3), salvo `deslizadores.csv` y `presets/`, que se escriben aparte.
Unidades y ejes de Godot: metros, Y arriba, mirando a +Z.

| Archivo | Qué guarda |
| --- | --- |
| `manifiesto.json` | Versión, especie y lista de archivos con su `sha256` |
| `cuerpo.glb` | Malla base completa en **pose A**, esqueleto, pesos, color `garment` y formas |
| `articulaciones.json` | Dónde está cada hueso en el cuerpo base y cuánto lo mueve cada forma |
| `ojos.json` | Opcional (AC.3b): lazo, bolsa y datos fijos de cada ojo, en el estado anime. Sin él, la especie no tiene capas de ojo |
| `piel.png` | Opcional (SH.8): zonas de la piel sobre las UV de `cuerpo.glb` (abajo). Sin él, la especie no tiene rubor, labios ni pecas |
| `regiones.png`, `maquillaje.png` | Opcionales (PO.2): regiones del cuerpo (pecas por zona) y máscaras del maquillaje de ojos (abajo) |
| `grosor.png` | Opcional (SL.3): finura de la piel, para la translucidez (abajo) |
| `relieve.png` | Opcional (M69a, M69e): surcos de los músculos, surcos naturales y oscuridad natural de la piel (abajo) |
| `cara_sombra.png` | Opcional (D23a): umbrales de la sombra de cara limpia del estilo anime (abajo) |
| `deslizadores.csv` | La tabla del paso 2.1, con la columna `neutro`, las formas de cara (versión 2) y las propias (versión 3) |
| `presets/anime.json` | Preset de personaje nuevo (paso 3.15), en el formato de `godot/addons/creador/preset.gd` |
| `presets/<género>.json` | Presets de género (paso PL.10): `femenino` y `masculino` (el neutro es `anime.json`); mismo formato |

Si el formato cambia de forma incompatible, sube `version`.
Si `datos/` va dentro de un proyecto Godot, `deslizadores.csv` debe importarse como "Keep File (exported as is)": por defecto Godot toma los `.csv` como traducciones.

## `manifiesto.json`

```json
{
  "version": 3,
  "species": "humana",
  "pose": "A",
  "source": "MakeHuman system assets (CC0) con MPFB 2.0.18",
  "vertex_count": 13380,
  "bones": {"deform": ["Root", "Hips", "…"], "sockets": ["socket_hand_r", "socket_hand_l", "socket_back", "socket_hip"]},
  "zonas_solo_pc": ["Ojos", "Nariz", "Boca", "Mandíbula", "Orejas"],
  "files": {"cuerpo.glb": {"sha256": "…"}, "articulaciones.json": {"sha256": "…"}, "deslizadores.csv": {"sha256": "…"}, "presets/anime.json": {"sha256": "…"}}
}
```

Al cargar, el núcleo comprueba `version` y el `sha256` de cada archivo; si no coinciden, no carga.
`zonas_solo_pc` (opcional, paso 9.2): zonas cuyas formas no se cargan en Android.

## `cuerpo.glb`

- La malla base de MakeHuman sin proxy (13.380 vértices) y con los pies en el suelo.
- 56 huesos humanoides (paso 9.3: `LeftEye`, `RightEye` y `Jaw`, hijos de `Head`, en los cubos de articulación de MakeHuman; los ojos sin pesos; M6: `Jaw` en `joint-mouth`, con los pesos de mandíbula del rig `default` de MakeHuman sacados de `Head`: la boca se abre girándolo) + 4 **huesos de anclaje** sin peso: `socket_hand_r` / `socket_hand_l` (hijos de la mano), `socket_back` (hijo de `UpperChest`) y `socket_hip` (hijo de `Hips`). Al ser huesos, se reajustan como los demás. Al exportar el personaje (paso 3.6) pasan a ser nodos vacíos, como pide `CLAUDE.md`.
- Color por vértice `garment` (ver más abajo).
- Formas (*blend shapes*): `<id>_decr` e `<id>_incr`, con `<id>` del CSV. Si `lados` = 2, hay una por lado: `<id>_incr_l`, `<id>_incr_r`.
  Un deslizador Forma sin `decr` (**de un lado**) tiene una sola forma, que se llama como su `<id>`.
  Los deslizadores Proporción y Por crear no tienen formas (desde la versión 3 no queda ninguno Por crear).
- **Formas de cara** (paso 3.14): `cuenca_plana`, `boca_anime`, `mandibula_anime`, `menton_anime` y `nariz_anime`, de un lado
  (ver más abajo). F62: **correcciones** `cuenca_plana*<forma>` (de las formas de MPFB que mueven la bolsa del ojo
  distinto que su borde: hoy 9): con la cuenca anime, la bolsa y la piel del ojo siguen al borde. Peso: el producto.
- **Rasgos de cara** (paso 9.2): 20 deslizadores de las zonas Ojos, Nariz, Boca, Mandíbula y Orejas, con targets de MakeHuman. Izquierda y derecha van unidas en una forma (`l-x+r-x`, `lados` = 1).
- **Ojos** (M7): `eye_size_*`, `eye_tall_*` y `eye_corner_*` son propias (`cara_anime.OWN_EYE`): tamaño ×1,35,
  alto ×0,50 (con los párpados tapando el ojo, `_lid_cover`) e inclinación ±22°; `eye_spacing_incr`, el target entero.
- **Formas propias** (paso 6.1): `shoulder_height_*`, `buttocks_height_*`, `buttocks_roundness_*` y `alisado` (ver más abajo).
- **Correcciones** de macros combinadas: nombres de formas de macro unidos por `*`, p. ej. `muscle_incr*weight_incr` (ver más abajo).

### Formas que suman varios targets

Una forma puede ser la suma de varios targets (`a+b` en el CSV) **solo si van siempre en la misma proporción**,
es decir, si un único deslizador los mueve a la vez y con el mismo peso. Ejemplo: `arm_length` = brazo + antebrazo.
Si algún día hay que moverlos por separado, se guardan como formas distintas.

## Deslizadores Global (macros)

En MakeHuman, sexo, edad, músculo, peso, altura, proporciones, pecho y etnia son **macros**: no son una forma, sino
muchos cuerpos combinados (p. ej. `universal-female-young-maxmuscle-maxweight`). El peso de cada cuerpo es el
producto de lo que aporta cada macro, así que el músculo se ve distinto según el peso o el sexo.

**Cómo se guardan aquí:** cada macro de la tabla son dos formas medidas desde el cuerpo neutro
(todas las macros en su valor por defecto, 0,5):

- `<id>_decr` = cuerpo con esa macro a 0 − cuerpo neutro.
- `<id>_incr` = cuerpo con esa macro a 1 − cuerpo neutro.

**Cómo calcula Godot los pesos** (valor del deslizador `v` de 0 a 1; `n` = su columna `neutro`, 0,5 en las macros):

```
peso(<id>_decr) = max(0, (n − v) / n)          con n = 0,5: max(0, 1 − 2·v)
peso(<id>_incr) = max(0, (v − n) / (1 − n))    con n = 0,5: max(0, 2·v − 1)
peso(<id>)      = el de <id>_incr               (forma de un lado; con n = 0, peso = v)
```

El neutro **se lee de la tabla**: el código no supone 0,5. En los Proporción, el neutro da escala 1.

- Los deslizadores Forma con targets usan la misma regla con sus formas `_decr` e `_incr`: todos van de 0 a 1 y se manejan igual.
- **Alcance** (2026-11-25): una celda de targets puede acabar en `@<factor>` (de 1 a 1,3), p. ej. `nose-scale-horiz-incr@1.3`: esa forma sale al 130 % de lo que mide MPFB. Solo cambia `cuerpo.glb`; el deslizador sigue yendo de 0 a 1.
- Si solo se mueve **una** macro, el resultado es igual al de MakeHuman, porque entre 0 y 0,5 y entre 0,5 y 1 MakeHuman también mezcla en línea recta.
- Si se mueven **varias**, sumar no basta: en MakeHuman, mucho músculo y mucho peso juntos dan un cuerpo que no es
  "el musculado + el gordo". Ese extra se guarda como **forma de corrección**.

### Formas de corrección (regla del producto)

Una corrección es lo que una combinación de macros extremas (cada una a 0 o a 1) añade a la suma de sus partes.
Se llama con sus partes unidas por `*` y **su peso es el producto de los pesos de sus partes**:

```
peso(muscle_incr*weight_incr) = peso(muscle_incr) × peso(weight_incr)
```

Ejemplo: músculo al 100 % (peso 1) y peso al 75 % (peso 0,5) → la corrección entra al 50 %. Si cualquiera de sus
partes está en su valor neutro (peso 0), la corrección no entra. Hay correcciones de 2, 3 y 4 macros.

- El conversor mide las 243 esquinas (cada macro a 0, 0,5 o 1) y solo guarda las correcciones de más de 0,5 mm.
- MPFB descarta cada combinación de macros con peso < 0,01, y eso da saltos de hasta ~3 mm (sobre todo en el pecho).
  El conversor mide sin ese descarte, así que las formas siguen la mezcla de MakeHuman de forma continua.
- Godot no necesita saber nada de MakeHuman: le basta con multiplicar.
- Las macros que no están en la tabla se quedan en su valor por defecto: **edad** 0,5 (joven; más edades en X.17), **altura** 0,5 (la altura se cambia con la escala del hueso `Root`, que es Proporción), proporciones y etnia.

## Formas de cara (paso 3.14)

Filas de `deslizadores.csv` con zona `Cara`, tipo Forma, `decr` vacío, `incr` = `cara:<forma>` y neutro 0:
0 = cara de MakeHuman, 1 = la forma entera. **Sin deslizadores visibles en el MVP** (la interfaz no muestra la zona `Cara`).

- Las calcula `blender/cara_anime.py` (zonas en `blender/cara_anime_zonas.json`) deformando la cabeza neutra; el conversor
  llama a `feature_shapes()`. Son datos **CC0** (ver `README.md`).
- Se aplican en orden sobre el resultado de la anterior: la suma de las 5 a 1 es la cara entera. `nariz_anime` va la última, para que a 0 deje la nariz de MakeHuman sin escalones.
- Se miden sobre el cuerpo neutro y se suman tal cual con macros extremas (comprobado en la maqueta del 3.13a-4).
- No mueven huesos: no salen en `articulaciones.json`.
- Un preset sin estas claves las deja en 0.

## Formas propias (pasos 6.1 y 6.2)

Filas de tipo Forma con `incr` = `propia:<forma>` (y `decr` = `propia:<forma>` si tienen dos sentidos).

- Las calcula `blender/formas_propias.py` (zonas en `blender/formas_propias_zonas.json`) deformando el cuerpo neutro;
  el conversor llama a `own_shapes()`. Son datos **CC0** (script propio sobre malla CC0).
- `shoulder_height` (±3 cm) es la única que **mueve huesos**: la cola del hombro y todo el brazo (sale en `articulaciones.json`).
- `alisado` (zona `Base`, de un lado, neutro 0, oculta en la interfaz) quita el relieve de pecho y entrepierna. Lleva
  **correcciones** `alisado*<esquina>` sobre las 5 macros (`gender`, `muscle`, `weight`, `breast_volume`,
  `breast_firmness`; paso PL.0b), calculadas como las de las macros: el alisado se mide también sobre cada esquina,
  así que sigue al cuerpo. Sin ellas, el alisado fijo del neutro hundía el pezón de los cuerpos que ya lo traen más
  plano. Donde un triángulo se daría la vuelta, el alisado se queda a medias (PL.0c). Su peso es el producto de sus partes.
- El preset `anime.json` lleva `alisado` = 1 («sin detalle anatómico» desde el primer momento). Un preset sin la clave la deja en 0.

- Paso 9.8b (D58): el color por vértice `garment` lleva en el **verde** el interior de la boca: 0 en la bolsa, 1 en el
  resto (antes repetía la prenda). Los shaders lo pintan de `mouth_color` y el `.glb` lo oscurece (RGB `MOUTH_DARK`).
- Paso 9.6: la bolsa interior de la boca (los vértices de la zona `mouth` que no se ven de frente) no se aplasta en
  `boca_anime` y `nariz_anime`: sigue a los labios (`cara_anime.mouth_bag`). Lo que se ve no cambia.

### Formas de expresión (paso 9.7.1)

- Prefijo `expr_` + nombre de VRM 1.0: `expr_happy`, `expr_angry`, `expr_sad`, `expr_surprised`, `expr_blinkLeft` y
  `expr_blinkRight` (VRM `blink` = las dos). **No son deslizadores:** no están en `deslizadores.csv`, no se guardan en el
  preset y en el editor valen 0 salvo al probarlas. Van al final de las formas (no cambian las de antes).
- Paso 9.8: las visemas de VRM `expr_aa`, `expr_ih`, `expr_ou`, `expr_ee` y `expr_oh`, detrás. Abren la boca.
- M5: al final, las correcciones de las que mueven los párpados (`happy`, `sad`, `surprised`, `blinkLeft`,
  `blinkRight`): `expr_<nombre>*<forma de ojo>` para las 10 formas de Ojos (`eye_tall_*`, `eye_size_*`,
  `eye_corner_*`, `eye_position_*`, `eye_spacing_*`), con la regla del producto: el ojo se cierra o se entorna igual en
  sus extremos.
- Las escribe `blender/expresiones.py` con las recetas de `blender/expresiones.json` (versión 2): unidades ARKit de
  faceunits01 y visemes02 (CC0, en `blender/faceunits01/` y `blender/visemes02/`; no mueven el lazo del ojo), párpados
  propios (`cara_anime.EyeFit.lid_delta`), giro de `Jaw` horneado (D69) y boca propia (ancho, morro, comisuras).
  No mueven huesos. Al exportar no se hornean: salen como formas del `.glb` con su nombre VRM (D31, paso 9.7.3).

## `ojos.json` (paso AC.3b)

Lo escribe `blender/cara_anime.py` (`eye_data`) tras exportar `cuerpo.glb`. Si existe, va en el manifiesto. `version` propia: 1.

```json
{"version": 1, "l": {"lazo": [0], "esquinas": [0, 20], "arco_superior": [20], "arco_inferior": [20], "bolsa": [0],
  "uv": [[0.0, 0.0]], "altura": [0.0], "elevacion": [0.0], "centro": [0.0, 0.0, 0.0], "normal": [0.0, 0.0, 1.0]}, "r": {}}
```

- `lazo`: 36 índices de vértice del `.glb`. `esquinas`, `arco_superior` y `arco_inferior`: posiciones dentro de `lazo`.
- `bolsa`: índices del `.glb`, con los repetidos de las costuras (412 por ojo; sus triángulos son 730). `uv`, `altura` y `elevacion` van con cada índice de `bolsa`.
- `uv`: posición anime (x, y) menos `centro`, en metros. `altura`: de 0 (párpado de abajo) a 1 (de arriba). `elevacion`: metros en +Z hasta la membrana del lazo.
- `normal`: la de estilo (`StyleNormals`), media del lazo en el estado anime.
- Si cambia el número de vértices del `.glb` (14.517), cambian estos índices.
- AC.6a: `tira_superior` (línea de arriba, con 3 columnas de cola para las pestañas), `tira_inferior` (línea de abajo) y
  `pliegue`: `{"ids": [[a, b, c]], "bary": [[x, y, z]], "offset": [[x, y, z]], "uv": [[u, fila]], "filas": n, "largo": m}`.
  Cada vértice = mezcla baricéntrica de los vértices `ids` del `.glb` + `offset` (metros), y sigue a sus formas y huesos.
  Van por columnas (de la esquina interior a la exterior) y, en cada columna, `filas` vértices. `uv`: u por longitud de
  arco (1 en la esquina exterior), fila en metros (+ hacia fuera). `largo`: metros del arco. Apoyadas en la piel (fuera)
  o en el blanco (dentro), 0,12 mm por encima; sin superficie, rectas (`ids` repetido y `offset` hasta el punto).
- AC.6c: `ceja` (opcional; sin ella no hay cejas), banda sobre la frente con el mismo formato: 32 columnas (de dentro
  afuera) × 15 filas (de abajo arriba). `uv`: u de 0 a 1; fila = metros sobre la base de la banda. `largo`: ancho de la
  banda en metros. Caja desde el marco del ojo: de 8 mm antes de la esquina interior a 12 mm después de la exterior, y de
  2 a 28 mm sobre lo alto del lazo; apoyada siempre en la piel, 0,12 mm por encima. La derecha es el reflejo de la izquierda.

`cuerpo.glb` lleva en `TEXCOORD_1` (x) la máscara del contorno, por vértice: 1 en bolsa, lazo y anillos 1–5; 0,5 en el anillo 6; 0 en el resto.

## `presets/`

Presets **completos** (todas las claves de `valores` escritas), que no se aplican encima de otro.
Los de serie siguen en la versión 3 del preset (sin `ojos`): se leen con los ojos de serie. El editor guarda la 4 (F63,
D70: añade `"ojos": {"l": {…}, "r": {…}}`, el estilo de cada ojo; claves y rangos en `eye_style.gd`). Cabecera de `preset.gd`.
`anime.json`: cuerpo neutro, las 4 formas de cara a 1, `nariz_anime` a 0, `alisado` a 1, colores por defecto de `BodyMaterial`
(piel gris) y prenda visible. **El editor lo carga al crear un personaje nuevo** (`SpeciesData.preset_text()`).
Es la base de los futuros botones de estilo (`realista.json`, `chibi.json`…). Añadir uno es un archivo más en `files`.

Presets de género (pasos PL.1 y PL.10): `femenino.json` y `masculino.json` son `anime.json` con otro cuerpo (cara,
`alisado`, colores, prenda y acabado iguales); sin más cuerpos de serie. `nombre` es el que verá quien los elija. Cada una va en `TEMPLATES` de `exportar_datos.py`.

Miniaturas (paso PL.2): `presets/<id>.png`, 256 × 256 con fondo transparente, una por preset; las hace
`pruebas/godot/generar_miniaturas.gd` (con ventana; volver a lanzarlo si cambia un preset). Van con `importer="keep"`
(viajan tal cual; se leen con `Image.load_from_file`) y no están en el manifiesto.

## `articulaciones.json`

MPFB coloca cada hueso en el centro de unos cubos auxiliares que se borran en el paso 1.3. Las formas mueven esos
cubos siempre igual, así que basta con guardar la posición base y cuánto la mueve cada forma al 100 % (valores de ejemplo):

```json
{
  "bones": {
    "LeftUpperArm": {
      "parent": "LeftShoulder",
      "head": [0.18, 1.39, -0.02],
      "tail": [0.43, 1.18, -0.05],
      "deltas": {"arm_length_incr": {"head": [0, 0, 0], "tail": [0.031, -0.026, 0.0]}}
    }
  }
}
```

- Se guardan **posiciones** (cabeza y cola), no orientaciones. Posición = base + Σ (peso de la forma × su delta). Solo se guardan las formas que mueven ese hueso.
- La **orientación la recalcula Godot** como MPFB, que mantiene fijo el giro de cada hueso sobre su eje (*roll*):
  `nueva = R(ref → dir_nueva) · R(ref → dir_base)⁻¹ · base`, donde `dir` = cola − cabeza,
  `R(a → b)` es el giro mínimo de `a` a `b` y `ref` = (0, 0, −1) en Godot (el +Y de Blender). Probado contra MPFB: error 0,000°.
- Los anclajes también se guardan aquí: la mano, entre la muñeca y el nudillo del dedo corazón; la espalda y la cadera, en un vértice fijo de la piel + 2 cm.
- Los deslizadores Proporción se aplican después, escalando el hueso por igual en todas direcciones.

## `animaciones/` (paso 5.1)

Carpeta aparte de las especies: un juego de animaciones vale para todas las que comparten esqueleto.
`humanoide.json` (versión 1 propia) y su `.glb`, que se abre tal cual (sin importador de Godot):

```json
{
  "version": 1,
  "file": "UAL1_Standard.glb",
  "sha256": "…",
  "hips": "Hips",
  "clips": [{"id": "caminar", "nombre": "Caminar", "animation": "Walk_Loop"}],
  "bones": {"Hips": "pelvis", "LeftUpperArm": "upperarm_l"}
}
```

- `clips`: lo que ofrece el editor, en ese orden. Añadir un clip = añadir una línea (`animation` es su nombre en el `.glb`).
- `bones`: hueso del personaje → hueso del `.glb`. Los que no estén en el personaje se ignoran.
- `poses` (paso 5.2): poses fijas, `{"id", "nombre", "bones": {hueso: [x, y, z]}}`. Giros en grados sobre los ejes del
  personaje (X a su izquierda, Y arriba, Z al frente), desde la pose T; el giro de un hueso arrastra a sus hijos y se
  suma al de ellos. `feet`: los huesos que se apoyan en el suelo (`static_pose.gd` baja la cadera hasta que tocan).
- El reposo del `.glb` debe ser una **pose T**: es la referencia (`pose_retarget.gd`). `hips` es el único hueso que se desplaza.
- `limites.json` (paso F22, versión 1): límites al posar de la especie humana (`joint_limits.gd`). `limites`: filas
  `{"huesos": [nombre sin lado], "lados": 1|2, "giro": "x"|"y"|"z", "x": [mín, máx], "y": […], "z": […]}`, en grados,
  con los mismos ejes que `poses`, para el lado izquierdo (el derecho en espejo: x, −y, −z). `giro` es el eje del hueso.

## Pesos de los huesos

Se quitan los pesos del lado contrario a más de 5 cm del centro, antes del recorte a 4 influencias
(`blender/poner_rig.py`; MakeHuman trae unos pocos, de hasta 0,005, en dedos de los pies, piernas y mano).

## Pesos de los huesos en Godot

`cuerpo.glb` guarda los pesos en 32 bits, pero Godot los guarda en la malla en **16 bits** (múltiplos de 1/65535).
Por eso los 4 pesos de un vértice pueden sumar 1 ± 0,00005 y el horneado en CPU los divide por su suma.
Explica la diferencia con MPFB al doblar un hueso (codo a 90°: máx. 0,006 mm), no la del horneado de Godot (0,02 mm), que sigue sin causa conocida.

## Pose

Se guarda en **pose A** porque los targets de MakeHuman están hechos sobre ella: si se guardara en pose T, los cambios de largo de los brazos saldrían torcidos.
En el editor, el núcleo gira los brazos a pose T como una pose del esqueleto (en vivo, en la tarjeta gráfica).
En el paso 3.6 se preparan dos salidas para comparar: **pose T horneada** y **pose A con la corrección de silueta del importador de Godot**. Se decide en la Fase 5.

## Prenda base

Es **color por vértice**, no una textura: el atributo `garment` vale 1 en la prenda y 0 en la piel, con un degradado de unos 6 cm (unas 2 aristas).
El shader corta en 0,5, así que en la malla completa el borde sale recto.
En una malla ligera (proxy) las aristas son mucho más largas y el borde saldría dentado: allí haría falta una máscara en textura.

## Malla ligera (proxy): se deja para después

`cuerpo_ligero.glb` (con las mismas formas y nombres) no entra en la versión 1 por estos motivos:

- `CLAUDE.md` pide la malla completa sin proxy, e `GameMolde listado de tareas.md` deja el proxy ligero para después del MVP.
- La prenda pintada por vértice saldría dentada en el proxy (ver arriba).
- Añadirlo después no rompe nada: es un archivo más en `files`.

## `piel.png` (paso SH.8)

PNG RGBA de 1024 × 1024 sobre `TEXCOORD_0` de `cuerpo.glb`, valores lineales (no es un color). Lo genera `blender/generar_zonas_piel.py` desde la geometría (sin pintar a mano) y hay que volver a generarlo si cambian las UV o la forma base. Su `.import` es `importer="keep"`: viaja tal cual dentro del `.pck` y el núcleo lo lee con `Image.load_png_from_buffer`.

| Canal | Qué guarda |
| --- | --- |
| R | Rubor: mejillas, punta de la nariz y de las orejas, hombros, codos, rodillas y nudillos (0–1) |
| G | Cercanía para las pecas: 1 en la nariz y las mejillas, baja con la distancia; 0 = nunca (ojos, labios, palmas, plantas) |
| B | Labios (0–1) |
| A | Fuera de la cara (SH.4): 0 en la cara, 1 en el resto; al revés para que, sin textura, todo cuente como fuera de la cara |

## `regiones.png`, `maquillaje.png`, `grosor.png` y `relieve.png` (pasos PO.2, SL.3 y M69a)

Opcionales, como `piel.png`: PNG RGBA de 1024 × 1024 sobre `TEXCOORD_0`, del mismo generador (`blender/generar_zonas_piel.py`; `relieve.png`, de `blender/generar_relieve.py`) y con el mismo `.import` (`keep`). Sin ellos no hay pecas por zona, maquillaje de ojos, brillos de cara ni translucidez.

| Archivo | Canal | Qué es |
| --- | --- | --- |
| `regiones.png` | R | Región × 25, sin mezclar (se lee sin filtro): 1 cara, 2 nariz y mejillas, 3 cuello, 4 hombros, 5 pecho y vientre, 6 espalda, 7 brazos, 8 manos, 9 piernas y pies; 0 = ninguna. A = 255 |
| `regiones.png` | G, B | M69a (`blender/generar_relieve.py`), × 25, sin mezclar: G = zona de músculo (1 pecho, 2 abdomen, 3 espalda, 4 hombros, 5 brazos, 6 glúteos, 7 muslos, 8 gemelos); B = tipo de surco (1 bajo el pecho y entre los pechos, 2 nalgas, 3 axilas, 4 ingles, 5 ombligo y línea del vientre, 6 clavículas, hueco del cuello y columna); 0 = ninguna |
| `relieve.png` | R | M69a, lineal, con filtro: surco muscular (0 liso … 1 hondo), concavidad del mapa de normales de Superhero (Quaternius, CC0) llevada a nuestras UV; 0 en cabeza, cuello, manos y pies |
| `relieve.png` | G, B, A | G = surco natural (0–1, bandas gaussianas desde puntos de referencia); B = oscuridad natural (M69e, 0–1: solo la raja de las nalgas, banda gaussiana de 12 mm, 1 a media raja; oscurece fijo, sin luz, con «Surcos» y su zona, que es la de las nalgas); A = 255 |
| `maquillaje.png` | R, G, B | Párpado móvil, bajo el ojo y rabillo: rampa de 1 junto al ojo a 0 lejos (el shader la recorta con el difuminado); 0 dentro del ojo |
| `maquillaje.png` | A | Brillos de cara (SL.3): manchas en la punta de la nariz, los pómulos y el labio de abajo (0–1) |
| `grosor.png` | R | Finura (SL.3): 1 − grosor / 2,5 cm (1 = piel muy fina, deja pasar luz; 0 = 2,5 cm o más), media de 7 rayos hacia dentro. G y B = 0, A = 255 |

## `cara_sombra.png` (paso D23a)

Opcional, como `piel.png` (1024 × 1024 RGBA sobre `TEXCOORD_0`, lineal, con filtro, `.import` `keep`); de `blender/generar_cara_sombra.py`, desde la cara neutra. Sin él, la cara se sombrea como hoy.

| Canal | Qué guarda |
| --- | --- |
| R | Umbral con la luz desde la **derecha** del personaje: el ángulo horizontal de la luz desde el que el punto queda en sombra, / 90° (0 = de frente, 1 = de lado); 1 = nunca; fuera de la cara, 1 |
| G | Lo mismo con la luz desde la **izquierda** (dos canales: las UV de la cara no son simétricas) |
| B, A | B = 0, A = 255 |

- **Sistema de la cabeza**: el del hueso `Head` (el de `hair_head`, `body_view.head_of`): +X = izquierda del personaje, +Y arriba, +Z delante. Con `Lh` = la dirección hacia la luz en ese sistema (sin la altura): ángulo = `atan(abs(Lh.x), Lh.z) / (PI / 2)`; canal R si `Lh.x < 0`, G si `Lh.x > 0`; > 1 = luz por detrás. En sombra si ángulo > umbral.
- **Cómo sale**: la normal del elipsoide de la cara de `StyleNormals` (misma caja, `FACE_DEPTH` y `temple_blend`; la prueba compara las constantes) con `N · L < 0`, más la sombra real de la nariz (rayos hacia la luz contra sus triángulos), simplificada en cada grado (cierre y suavizado). Sin saltos: un punto en sombra sigue en sombra con los ángulos siguientes. Lo que no se ve de frente (fosas, bolsa de los ojos) no recibe la sombra de la nariz.
- **En un juego** (ficha D23 §7): el shader necesita `hair_head` (mundo → cabeza) cada fotograma; si nadie lo pone, la sombra se queda fija al girar la cabeza (D29).
