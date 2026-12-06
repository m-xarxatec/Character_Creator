# Plano de modelado — Brazos robóticos naranjas (antebrazo y mano articulada)

> Par de prótesis robóticas que se llevan sobre el antebrazo y la mano. Cada una tiene un **caparazón** liso de color
> naranja que va del codo a la muñeca, con el codo en punta, una línea de panel y tornillos. Debajo asoma una **muñeca**
> gris oscura con rótulas. La **mano** lleva placas en el dorso y en los nudillos, la **palma** es gris oscura y los
> **dedos** son segmentos naranjas con articulaciones grises de rótula. Sale de la lámina
> `planos/Lámina técnica de brazos robóticos futuristas.png` (ocho vistas de giro y cuatro detalles: muñeca, antebrazo
> visto desde dentro, dedo doblado en tres posturas y palma). Assets parecidos ya aprobados: los **guanteletes
> medievales** (`claude_guanteletes_medievales/`: una placa rígida por falange con su hueso, puño medido con
> `ArmRadius`) y los de **dragón** (`claude_guanteletes/`: superficie guía de la mano, `hand_frame`, escritura con un
> hueso por vértice). La **armadura de hombros** (`claude_armadura_hombro/`) es el ejemplo de mapa del cuerpo
> «en bloque» por placa. Las fases del apartado 7 se siguen en orden. La revisión visual la hace el usuario en el
> programa.

## 0. Objetivo y entregables

Generar por código un par de brazos robóticos ceñidos, del codo a la punta de los dedos. Las placas son rígidas con su
hueso, así que los dedos, la muñeca y el codo se articulan. Todo va en una sola pieza con cuatro zonas de color.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_brazos_roboticos/generar_brazos_roboticos.py` (`~/.venvs/gamemolde_assets/bin/python`, numpy + scipy) |
| Pack | `godot/packs/claude_brazos_roboticos/` (`brazos_roboticos.glb`, `brazos_roboticos.glb.import`, `brazos_roboticos.mapa`, `pack.json`) |
| Pieza | id `brazos_roboticos`, nombre «Brazos robóticos» |
| Ranura | `accesorio`, `cubre: []` (como los dos guanteletes: va encima de la ropa ajustada y no quita nada) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`; pesos rígidos por hueso y formas con mapa del cuerpo (`guia_assets_con_mapa.md`) |
| Licencia | `CC0-1.0`, autor «GameMolde»; fila en `CREDITOS.md` y `godot/CREDITOS.txt`; tamaño en `CLAUDE_MAX_BYTES` de `probar_packs.gd` (PROVISIONAL) |

Herramientas que sirven (se importan, no se copian):
- `claude_guanteletes/generar_guanteletes.py`: `hand_frame`, `FINGERS`, `select_region` y `build_shell` (piel de la
  mano copiada e hinchada; aquí solo como **superficie guía**, no se exporta tal cual) y `write` (huesos por vértice).
- `claude_guanteletes_medievales/generar_guanteletes_medievales.py`: `ArmRadius` (elipse que envuelve el antebrazo por
  t), `segments`, `finger_plate` (placa rígida por falange) y `smooth_grid`.
- `claude_casco_medieval/generar_casco_medieval.py`: `patch` (parche con grosor y el borde llevado a su contorno) y
  `rivet`.
- `claude_armadura_hombro/generar_armadura_hombro.py`: `anchors` y `mask_of` (mapa en bloque por placa).
- `claude_traje/generar_traje.py`: `sweep` (tiras y tubos) y `card`.
- `claude_bodysuits/cortes.py`: `sud`, `tr`, `sud.nearest_skin`, `sud.ARM`, `sud.main_bone`, `sud.joint_pos`.
- `herramientas/mapa.py`: `write_map`.

## 1. Ejes, puntos del cuerpo y medidas generales

- Metros; **Y arriba, el personaje mira a +Z, +X es su izquierda**. **Simétrico en x = 0**: se construye el brazo
  izquierdo (+x) y el derecho es su espejo (x → −x, huesos `Left*` → `Right*`). Las anclas del mapa se buscan en la
  piel de cada lado por separado.
- El cuerpo base está en pose A, con el codo doblado 43° hacia delante. Las medidas del antebrazo se dan respecto a:
  - **E** = articulación `LeftLowerArm` (codo) y **W** = articulación `LeftHand` (muñeca);
  - **eje `d`** = de E a W (unitario), largo `L`;
  - **`t`** = 0 en E y 1 en W; **`s`** = t · L (puede ser negativo: por encima del codo);
  - **`a`** = ángulo alrededor de `d`: 0° = lado del **dorso** de la mano (eje `e1` de `hand_frame` llevado
    perpendicular a `d`), +90° = lado del **pulgar**, 180° = lado de la **palma**, −90° = lado del **meñique**.
- Las medidas de la mano se dan respecto a **W** y al **eje `h`** = de W al nudillo del medio (`hand_dir`). `h` es la
  distancia a lo largo de ese eje. El dorso es +`e1` y la palma, −`e1`.
- Los dedos se miden respecto a su hueso: del inicio de la falange al de la siguiente (la última, hasta la punta de la
  piel). El **eje de flexión** de cada articulación es perpendicular al dedo y al dorso.
- **Pliegue del codo** `c` = la parte de (E → hombro) perpendicular a `d`. En el cuerpo base vale (−0,43; 0,54; 0,73),
  hacia delante, arriba y adentro. El **olécranon** (la punta del codo) está en −`c`.

El generador vuelve a medir todos estos puntos sobre el cuerpo; no copia los números. Puntos del cuerpo base (medidos en
`cuerpo.glb`):

| Punto | Posición (x; y; z) o medida |
| --- | --- |
| Hombro, articulación `LeftUpperArm` | (0,170; 1,320; 0,019) |
| E, codo (`LeftLowerArm`) | (0,331; 1,140; 0,020) |
| W, muñeca (`LeftHand`) | (0,453; 1,016; 0,183) |
| Eje `d` del antebrazo; largo `L` | (0,511; −0,520; 0,684); 0,238 |
| Eje `h` de la mano | (0,430; −0,504; 0,749) |
| Nudillo del medio (`LeftMiddleProximal`) | (0,497; 0,964; 0,260), h = 0,103 |
| Punta del dedo medio | h = 0,182 |
| Radio de la piel del antebrazo (mayor / menor) | t = 0: 0,045 / 0,030; t = 0,25: 0,042 / 0,033; t = 0,55: 0,031 / 0,028; t = 0,80: 0,027 / 0,022; t = 1: 0,026 / 0,017 |
| Ancho de la mano en los nudillos (índice a meñique, entre ejes) | 0,066 |
| Media anchura de un dedo (piel) | 0,0080–0,0095 (meñique 0,0070) |

Largo de las falanges en el cuerpo base (de articulación a articulación; la última, hasta la punta de la piel):

| Dedo | Proximal | Intermedia | Distal |
| --- | --- | --- | --- |
| Pulgar (`Metacarpal`, `Proximal`, `Distal`) | 0,031 | 0,036 | 0,030 |
| Índice | 0,026 | 0,023 | 0,027 |
| Medio | 0,034 | 0,028 | 0,026 |
| Anular | 0,030 | 0,025 | 0,027 |
| Meñique | 0,021 | 0,016 | 0,021 |

Medidas generales (de un brazo):

| Medida | Valor |
| --- | --- |
| Largo total | Del olécranon (s = −0,030) a la punta del dedo medio + 0,003: 0,45 |
| Caparazón del antebrazo | De s = −0,030 (olécranon) a t = 0,96 (boca de la muñeca) |
| Hueco de la muñeca a la vista | De t = 0,96 a h = 0,006 (≈ 0,016) |
| Grosor del caparazón | 0,003 |
| Grosor de las placas de la mano | 0,0025 |
| Grosor de los segmentos de los dedos | Macizos (cerrados), sin cara de dentro |

### Holguras (cara de dentro a la piel)

| Zona | Holgura | Qué cabe debajo |
| --- | --- | --- |
| Caparazón, codo (s = −0,030 a 0) | 0,012 | Manga ceñida de 3 mm con 9 mm libres |
| Caparazón, t = 0,25 | 0,010 | Ídem |
| Caparazón, t = 0,55 (lo más estrecho) | 0,006 | Tela ceñida de hasta 4 mm (bodysuits, malla, mono) |
| Caparazón, t = 0,80 | 0,008 | Ídem |
| Caparazón, boca de la muñeca (t = 0,96) | 0,018 (campana) | El manguito gris de la muñeca y un puño de canalé |
| Manguito de la muñeca | 0,004 | Nada (es la piel de la muñeca hinchada) |
| Placas del dorso de la mano | 0,006 | Guante fino de 2 mm |
| Palma | 0,0035 | Nada |
| Segmentos de los dedos | Dorso 0,003, lados 0,0025, palma 0,002 (los lados, nunca más de 0,45 × el hueco con el dedo de al lado) | Nada |
| Articulaciones de los dedos | Radio del cilindro = media altura de la piel en la articulación + 0,0015 | Nada |

**Reparto del movimiento**:

| Parte | Hueso | Por qué |
| --- | --- | --- |
| Caparazón, rótulas del codo, banda del puño, línea y tornillos del antebrazo | `LeftLowerArm` | Una sola pieza dura que gira con el antebrazo |
| Manguito de la muñeca | Piel (pesos copiados de `LowerArm` y `Hand`) | Se dobla con la muñeca y llena el hueco entre caparazón y mano |
| Rótulas de la muñeca, placas de la base, del dorso, de los nudillos y del canto, tornillos de la mano | `LeftHand` | Placas del dorso |
| Palma | Piel (pesos copiados de la palma) | Se ahueca al cerrar la mano |
| Placa del pulgar | `LeftThumbMetacarpal` | Sigue a la base del pulgar |
| Segmentos de los dedos | El hueso de su falange | Articulados |
| Articulación entre dos falanges | El hueso de la falange **siguiente** (gira sobre su propio eje: no se mueve al doblar) | |

El codo queda abierto por el lado del pliegue (corte del caparazón a s = +0,035 en `c`) para doblarlo hasta 100° sin que
el brazo entre en el caparazón. La boca de la muñeca (campana de 0,018) deja girar la mano ±40° sin que el manguito
toque el borde.

## 2. Lectura de la referencia

| Panel de la imagen | Para qué sirve |
| --- | --- |
| Fila 1, vistas 1–2 (dorso y palma, brazo izquierdo y derecho) | Silueta del caparazón: ancho en el codo, estrecho a media altura, campana en la muñeca. Línea de panel curva por el lado y banda del puño |
| Fila 1, vistas 3–4 (frente) | Línea de panel recta por el centro del dorso; placas de la mano en capas (base con esquinas en chaflán, dorso, nudillos); tornillo junto a la muñeca |
| Fila 1, vistas 5–6 (perfil) | Codo en punta (olécranon) con la boca de arriba en bisel; rótulas oscuras a los lados del codo; grosor de la mano; dedos ligeramente doblados |
| Fila 1, vistas 7–8 (3/4) | Curva del caparazón; placa del pulgar; dedos con articulaciones grises |
| Detalle 1 (muñeca) | Boca del caparazón con su banda y tornillo; cilindro gris de la muñeca con rótula; placas gruesas del dorso en chaflán; tornillos de la mano |
| Detalle 2 (antebrazo, lado de dentro) | Línea de panel, tornillos a los lados; la banda del puño es un escalón sobre el caparazón |
| Detalle 3 (dedo en tres posturas) | Segmentos naranjas cerrados con los extremos redondeados; articulaciones grises con tapa redonda a cada lado; punta redondeada |
| Detalle 4 (palma) | Palma gris oscura con líneas; borde naranja en el canto del meñique y la base; dedos naranjas también por la palma |

Estilo: ciencia ficción limpia, superficies lisas y redondeadas, poco detalle, contraste naranja y gris oscuro. Las
rayas, los arañazos y el desgaste de la ilustración no se modelan.

## 3. Lista de partes

Por brazo (el otro es su espejo):

| N.º | Nombre | Descripción | Zona de color | Rígida (hueso) o sigue a la piel |
| --- | --- | --- | --- | --- |
| 1 | caparazón | Tubo liso del codo a la muñeca, de sección elíptica, con codo en punta | (0,0,0) naranja | Rígida, `LeftLowerArm` |
| 2 | interior del caparazón | Cara de dentro, solo en los 0,025 junto a cada boca | r gris | Rígida, `LeftLowerArm` |
| 3 | banda del puño | Escalón de 0,0015 sobre el caparazón, de la línea en U a la boca | (0,0,0) naranja | Rígida, `LeftLowerArm` |
| 4 | línea de panel | Dos tiras finas: una recta por el dorso y una curva por el lado del pulgar | b líneas | Rígida, `LeftLowerArm` |
| 5 | rótulas del codo | Dos discos con aro a los lados del codo | r gris | Rígida, `LeftLowerArm` |
| 6 | tornillos | Cabeza redonda con aro: 4 en el antebrazo y 4 en la mano | g tornillos | Rígida (la de su placa) |
| 7 | manguito de la muñeca | Piel de la muñeca hinchada, cilindro gris | r gris | Sigue a la piel |
| 8 | rótulas de la muñeca | Disco con tapa a cada lado de la muñeca (pulgar y meñique) | r gris | Rígida, `LeftHand` |
| 9 | placa de la base | Placa ancha del dorso junto a la muñeca, con las esquinas en chaflán | (0,0,0) naranja | Rígida, `LeftHand` |
| 10 | placa del dorso | Placa central con el borde de abajo en V | (0,0,0) naranja | Rígida, `LeftHand` |
| 11 | placas de los nudillos | 4 placas hexagonales, una sobre cada nudillo | (0,0,0) naranja | Rígida, `LeftHand` |
| 12 | placa del canto | Del canto del meñique a la base de la palma | (0,0,0) naranja | Rígida, `LeftHand` |
| 13 | placa del pulgar | Sobre la base del pulgar (eminencia tenar) | (0,0,0) naranja | Rígida, `LeftThumbMetacarpal` |
| 14 | palma | Piel de la palma hinchada, con 2 líneas en relieve | r gris | Sigue a la piel |
| 15 | segmentos de los dedos | 14 segmentos cerrados: 2 del pulgar (`Proximal`, `Distal`) y 3 por dedo | (0,0,0) naranja | Rígida, hueso de su falange |
| 16 | articulaciones de los dedos | 14 cilindros con tapa: 2 del pulgar y 3 por dedo (nudillo, medio y punta) | r gris | Rígida, hueso de la falange siguiente |

## 4. Especificación de cada parte

### 4.1 Caparazón (1) e interior (2)

- **Forma**: tubo de sección elíptica alrededor de `d`, de s = −0,030 a t = 0,96. Los semiejes de la elipse salen de
  `ArmRadius` (la elipse que envuelve la piel en cada rodaja, con el eje mayor en `e1`) más la holgura de la tabla del
  1, interpolada en suave (smoothstep) entre las estaciones s = −0,030, 0, t = 0,25, 0,55, 0,80 y 0,96. Los radios
  resultantes se alisan con un máximo de 5 rodajas y 6 pasadas de media que nunca bajan del valor medido (como
  `ArmRadius._smooth`). Por encima del codo (s < 0), la rodaja incluye la piel del brazo que entra en ella.
- Semiejes de fuera esperados en el cuerpo base: codo 0,060 / 0,045; t = 0,25: 0,055 / 0,046; t = 0,55: 0,040 / 0,037;
  t = 0,80: 0,038 / 0,033; boca: 0,047 / 0,038. Así se ven el bulbo del codo, el estrechamiento y la campana de la
  lámina (relación entre el ancho del codo y el de la cintura: 1,5).
- **Boca del codo**: corte por un plano que pasa por s = −0,030 en el lado −`c` (olécranon) y por s = +0,035 en el lado
  `c` (pliegue). El borde se redondea con un radio de 0,004 en planta y queda en punta suave sobre el olécranon (la
  «capucha» de la vista de perfil).
- **Boca de la muñeca**: plana, perpendicular a `d`, en t = 0,96.
- **Construcción**: rejilla en (t, a) de 48 × 44 (48 alrededor; filas más juntas cerca de las bocas), superficie
  paramétrica medida sobre el cuerpo. Se recorta la boca del codo sobre la rejilla y se cierra con su borde ajustado al
  plano. Grosor de 0,003 con un canto redondeado de 4 segmentos en cada boca.
- **Interior (2)**: cara de dentro solo en los 0,025 junto a cada boca, que es lo que se ve por ellas. Más adentro no
  se hace.

### 4.2 Banda del puño (3)

- Escalón sobre el caparazón entre la **línea en U** y la boca de la muñeca. La línea en U va en t = 0,82 en a = ±90° y
  sube a t = 0,77 en a = 0° (dorso) y en a = 180° (palma), con la curva t = 0,795 − 0,025·cos(2a).
- **Construcción**: parche con grosor (`patch`) sobre el caparazón, 0,0015 hacia fuera, con el borde de arriba ajustado
  a la línea en U y un canto en chaflán de 45°. Abajo se une con el canto de la boca (lo envuelve, sin hueco).

### 4.3 Línea de panel (4)

- **Línea del dorso**: de s = −0,020 a la línea en U, por a = 0°.
- **Línea del lado**: nace en la línea del dorso en t = 0,10, baja en curva por el lado del pulgar hasta a = +80° en
  t = 0,45 y sigue por a = +80° hasta la línea en U (la curva de las vistas 1–2).
- **Construcción**: tiras finas barridas sobre la superficie del caparazón (`sweep` de un perfil rectangular de
  0,0012 × 0,0004), apoyadas con rayos desde el eje `d`, con 2 mm de bajada en cada extremo.

### 4.4 Rótulas del codo (5)

- Eje de la rótula = eje de flexión del codo (normal(`c` × `d`)). Una a cada lado del codo, centrada en la línea que
  pasa por E y sobre la cara de fuera del caparazón.
- Disco de radio 0,013 que sale 0,003, con un aro de 0,016 de radio y 0,0015 de alto alrededor y un hundido central de
  0,006 de radio y 0,001 de hondo.
- **Construcción**: torno de un perfil (aro, disco y hundido) alrededor del eje, 24 lados. La base entra 0,001 en el
  caparazón (no hace falta cara de abajo).

### 4.5 Tornillos (6)

- Cabeza de 0,004 de radio y 0,0012 de alto, con un aro de 0,0055 de radio y 0,0005 de alto; hueco hexagonal de 0,0015
  de radio y 0,0006 de hondo. Torno de 16 lados, con la base metida 0,0005 en su placa.
- **Antebrazo** (sobre el caparazón o la banda): (t = 0,62; a = +100°), (t = 0,62; a = −100°), (t = 0,88; a = +60°) y
  (t = 0,88; a = −60°).
- **Mano**: dos en la placa de la base (en sus esquinas de arriba: h = 0,012, a 0,028 a cada lado del eje), uno en la
  placa del pulgar (en su centro) y uno en la placa del canto (en su centro).

### 4.6 Manguito de la muñeca (7)

- La piel de t = 0,88 a h = 0,020 copiada, recortada e hinchada 0,004 por su normal, alisada (3 pasadas). Es de una
  cara: los dos bordes quedan dentro del caparazón y bajo la placa de la base.
- Dos anillos en relieve de 0,0015 × 0,003 en t = 0,975 y en h = 0,000 (tiras barridas sobre el manguito), como el
  cilindro con rebordes del detalle 1.

### 4.7 Rótulas de la muñeca (8)

- En W, a cada lado de la muñeca (lados del pulgar y del meñique), sobre el manguito. Eje = eje de flexión de la
  muñeca (perpendicular a `h` y a `e1`).
- Disco de radio 0,009 que sale 0,004 del manguito, con una tapa abombada de 0,006 de radio. Torno de 20 lados.

### 4.8 Placas de la mano (9–13)

Todas son parches con grosor (0,0025) sobre la **superficie guía**: la piel de la mano copiada e hinchada 0,006 en el
dorso y 0,0035 en la palma (`build_shell` de los guanteletes de dragón, que no se exporta). El borde de cada parche se
ajusta a su contorno, con un canto en chaflán de 45° y 0,0008. Rejilla en (h, ancho) con paso de 0,003. Para que se lea
el solape, la que va encima sube 0,0025 sobre la de debajo.

| Placa | Contorno (h; ancho medido sobre la superficie desde el eje del dorso) | Capa |
| --- | --- | --- |
| Base (9) | h = 0,006 a 0,040; ancho ±0,040 (envuelve los lados hasta la palma por el meñique y hasta la base del pulgar por el otro lado); las esquinas de abajo en chaflán de 0,008 | 1 |
| Dorso (10) | h = 0,034 a 0,085; ancho ±0,030 arriba y ±0,034 abajo; el borde de abajo en V con la punta en h = 0,090 en el eje y los lados en h = 0,080 | 2 (encima de la base) |
| Nudillos (11) | Hexágono de 0,018 de ancho y 0,016 de alto, centrado sobre la articulación `Proximal` de cada dedo, 0,004 hacia la muñeca | 3 (encima del dorso) |
| Canto (12) | Por el lado del meñique, de h = 0,010 a 0,075, desde el borde de la placa de la base hasta 0,022 dentro de la palma | 1 |
| Pulgar (13) | Óvalo de 0,034 × 0,024 sobre el hueso `ThumbMetacarpal`, del dorso al lado de la palma | 1 |

### 4.9 Palma (14)

- La piel de la palma (pesos de `Hand` ≥ 0,5 y normal hacia −`e1`), de h = 0,000 a la base de los dedos, copiada,
  recortada e hinchada 0,0035 y con 0,002 de grosor. Por los lados entra 0,005 bajo las placas del canto, del pulgar y
  de la base; esos bordes no se ven y no llevan canto. El borde de los dedos sí se ve y lleva canto redondeado.
- **Dos líneas en relieve** (tiras barridas de 0,0012 × 0,0004, zona r): una de la base del índice en arco hasta el
  centro de la muñeca y otra paralela al canto del meñique, a 0,015 de él (las líneas del detalle 4).

### 4.10 Segmentos de los dedos (15)

- Un segmento por falange (pulgar: `Proximal` y `Distal`; dedos: `Proximal`, `Intermediate` y `Distal`), con el
  método de `finger_plate` de los guanteletes medievales, pero **cerrado** alrededor del dedo (360°).
- **Sección**: superelipse (exponente 3) con media anchura = media anchura de la piel + 0,0025 (con el tope de 0,45 ×
  el hueco al dedo de al lado), media altura hacia el dorso = la de la piel + 0,003 y hacia la palma = la de la piel +
  0,002. Se mide en 3 rodajas por falange y se toma la mayor.
- **Largo**: el de la falange menos el hueco de la articulación, que es 0,25 × el largo de la falange (entre 0,004 y
  0,007) y se reparte a cada lado. El segmento distal llega a la punta de la piel + 0,003 y se cierra en cúpula.
- **Extremos**: redondeados (radio = 0,4 × la media altura) y en **bisel de 25° hacia la palma**, para que dos segmentos
  vecinos no choquen al doblar el dedo hasta 90° (detalle 3).
- **Construcción**: rejilla de 20 alrededor × 10 a lo largo, más las tapas. Macizo y sin cara de dentro.

### 4.11 Articulaciones de los dedos (16)

- En cada articulación (nudillo, media y punta; en el pulgar, base de la `Proximal` y de la `Distal`), un **cilindro**
  con el eje en el eje de flexión. Radio = media altura de la piel en la articulación + 0,0015 (queda dentro de la
  silueta de los segmentos, como en la lámina). Largo = ancho de la piel en ese punto + 0,001.
- **Tapas**: un disco a cada extremo de radio 0,65 × el radio del cilindro, que sale 0,0015, con el borde redondeado.
  Son las tapas redondas del detalle 3.
- **Construcción**: tubo de 16 lados cerrado por las tapas (torno del perfil cilindro + tapa).

## 5. Zonas de color

| Zona | Combinación `COLOR_0` | Piezas que la usan | Color de referencia |
| --- | --- | --- | --- |
| naranja | (0,0,0) | caparazón, banda del puño, placas de la mano, segmentos de los dedos | `#D0643F` |
| gris | r = 1 (1,0,0) | interior del caparazón, rótulas del codo y de la muñeca, manguito, palma y sus líneas, articulaciones de los dedos | `#4B4B50` |
| tornillos | g = 1 (0,1,0) | tornillos | `#2F2F33` |
| líneas | b = 1 (0,0,1) | líneas de panel del antebrazo | `#5A2E22` |

Color principal del `pack.json` (hoy lo pinta todo): el naranja, `[0.82, 0.39, 0.25]`. La lámina no trae variantes de
color.

## 6. Seguir al cuerpo y presupuesto

**Pesos**: todo rígido al hueso de la tabla «Reparto del movimiento» (1 influencia, peso 1), salvo el manguito y la
palma, que copian los pesos de la piel más cercana (`sud.nearest_skin`, 8 vecinos, máscara del brazo de su lado).
Máximo 4 influencias que suman 1.

**Formas** (mapa del cuerpo, `guia_assets_con_mapa.md`; sin formas propias):
- **Caparazón, interior, banda del puño, línea de panel, manguito y palma**: anclas **por vértice** a la piel cercana
  (8 vecinos). La máscara del caparazón es la piel con peso de `LowerArm` o `UpperArm`, la del manguito es
  `LowerArm` + `Hand` y la de la palma, `Hand`. Así el caparazón engorda con el antebrazo (Grasa, Complexión) y no lo
  atraviesa.
- **Placas de la mano, placa del pulgar, segmentos, articulaciones, rótulas y tornillos**: **en bloque**. Cada pieza
  tiene un solo juego de anclas (las 8 de la piel más cercana a su centro, con la máscara de su hueso), así que se
  mueve entera sin deformarse, como las placas de la armadura de hombros (`anchors`, `mask_of`). Los tornillos usan el
  juego de anclas de su placa.
- Umbrales: forma ≥ 0,5 mm (`umbral_previo` 0,0005), como los otros assets con mapa.

**Presupuesto** (orientativo, el par; sin caras ocultas):

| Parte | Triángulos | Vértices |
| --- | --- | --- |
| Caparazón + cantos + interior junto a las bocas | 2 × 6 000 | 2 × 3 300 |
| Banda del puño | 2 × 1 400 | 2 × 800 |
| Líneas de panel | 2 × 600 | 2 × 350 |
| Rótulas del codo y de la muñeca | 2 × 800 | 2 × 450 |
| Tornillos (8 por brazo) | 2 × 900 | 2 × 500 |
| Manguito con anillos | 2 × 1 500 | 2 × 800 |
| Placas de la mano (base, dorso, 4 nudillos, canto, pulgar) | 2 × 4 000 | 2 × 2 300 |
| Palma con líneas | 2 × 1 600 | 2 × 900 |
| Segmentos de los dedos (14) | 2 × 6 200 | 2 × 3 200 |
| Articulaciones de los dedos (14) | 2 × 3 000 | 2 × 1 600 |
| **Total** | **≈ 52 000** | **≈ 28 400** |

Tamaño esperado: `.glb` de unos 2,5 MB y `.mapa` de unos 2 MB. Si crece, se sube el límite en `probar_packs.gd`; no se
quita detalle.

## 7. Fases de trabajo

1. **Medir el cuerpo**: E, W, `d`, `L`, `c`, `hand_frame`, `h`; articulaciones y largos de todas las falanges; radio
   de la piel del antebrazo por t y por `a` (`ArmRadius`); media anchura y media altura de cada dedo por rodaja; hueco
   entre dedos vecinos; superficie guía de la mano (`build_shell` con 0,006 de dorso y 0,0035 de palma).
2. **Caparazón**: rejilla, holguras de la tabla, boca del codo en bisel, boca de la muñeca, grosor, cantos e interior
   junto a las bocas.
3. **Muñeca**: manguito con sus dos anillos y rótulas de la muñeca.
4. **Mano**: placas de la base, del dorso, de los nudillos, del canto y del pulgar (en ese orden de capas); palma con
   sus líneas.
5. **Dedos**: segmentos cerrados con bisel y articulaciones con tapas, dedo a dedo.
6. **Detalles**: banda del puño, líneas de panel, rótulas del codo y tornillos.
7. **Espejo**: el brazo derecho por reflexión (x → −x, huesos `Left*` → `Right*`, caras invertidas).
8. **Zonas**: `COLOR_0` de la tabla del 5 (cada zona es su propia geometría).
9. **Pesos y formas**: hueso por pieza; pesos de piel en manguito y palma; anclas por vértice o en bloque; mapa del
   cuerpo (`write_map`).
10. **Pack**: `brazos_roboticos.glb` con su `.import` y su `.mapa`, `pack.json` (ranura `accesorio`, `cubre: []`,
    `sigue_al_cuerpo: true`, licencia `CC0-1.0`), créditos, tamaño en `probar_packs.gd` y una fila en la tabla de
    `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: reflejos, brillos, sombras, fondo, marcos de los paneles, arañazos, manchas y desgaste. El acabado
  mate o metálico y la diferencia de brillo entre el naranja y el gris quedan para más adelante, cuando haya materiales.
- **La piel sigue debajo**: el formato no oculta el brazo del personaje. No se ve porque queda dentro con holgura, pero
  una manga ancha sí asoma (ver la convivencia).
- **Convivencia con otros assets**:
  - **Hombro**: el brazo robótico **no cubre el hombro ni el brazo**; empieza 3 cm por encima del codo. La armadura de
    hombros (`claude_armadura_hombro/`, `accesorio`) acaba en t = 0,58 del brazo, unos 10 cm más arriba, así que se
    llevan juntas sin tocarse.
  - **Mano**: **sí cubre la mano entera** y el antebrazo, lo mismo que los guanteletes de dragón
    (`claude_guanteletes/`) y los medievales (`claude_guanteletes_medievales/`). Los tres van en `accesorio`, la única
    ranura que admite varias piezas, y el editor deja ponerlos juntos, pero se atraviesan. Hay que llevar solo uno. Hoy
    no hay ranura de manos que lo impida (se apunta como idea en `GameMolde listado de tareas.md`: una ranura `manos` o `brazos` para estos
    tres).
  - **Ropa**: cabe debajo la ropa ceñida (bodysuits, malla, mono, top) con hasta 4 mm en el antebrazo. Las mangas
    anchas o largas (sudadera, chaquetas, bomber, mono largo, traje EVA) atraviesan el caparazón. Las mangas de esas
    prendas no se recortan (pertenecen a otros assets).
- **Deducido porque no se ve**: el número exacto de tornillos de la cara de dentro (2 por lado); el interior de las
  bocas (gris, como el hueco oscuro de la boca del codo); la forma de la placa del pulgar por la palma (se cierra en
  óvalo); los segmentos son cerrados también por la palma (en el detalle 4 los dedos se ven naranjas por ese lado).
- **Ambiguo y decidido aquí**:
  - Si la pieza larga es todo el brazo o solo el antebrazo. Por las proporciones (el caparazón mide 1,45 veces la mano,
    como un antebrazo; un brazo entero mediría 2,5) y porque no hay codo a media altura, es **el antebrazo**. El bulbo
    de arriba es el codo, con la rótula a cada lado.
  - Las líneas de panel grabadas se hacen como **tiras finas en relieve de otro color** (una ranura no se puede hacer
    con parches). La línea en U del puño es el **escalón** de la banda, no una tira.
  - Los dedos de la lámina están algo doblados; se modelan en la **postura del cuerpo** (los dobla la animación).
- **Lo que no cabe**: un codo tan ancho como el de la lámina con el caparazón cerrado por delante chocaría con el brazo
  al doblarlo. Por eso el pliegue queda abierto (corte a s = +0,035) y el bulbo solo se ve completo de perfil y por
  detrás.
- Sin logotipos ni marcas en la imagen: nada que sustituir.
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes de
  decidir. Las decisiones técnicas puede tomarlas libremente.

### Decidido por defecto (el usuario no respondió antes de generar la ficha)

1. **Alcance**: antebrazo y mano (del codo a la punta de los dedos), sin brazo ni hombro.
2. **Ranura `accesorio`, `cubre: []`**: no quita la ropa ajustada ni otros accesorios. No se combina con los
   guanteletes (lo decide quien viste al personaje).
3. **Ceñido**: holgura de 6 a 12 mm en el antebrazo (18 en la boca de la muñeca), 6 mm en el dorso de la mano y de 2 a
   3 mm en los dedos. Del tamaño de un brazo real, no más grande, a diferencia de los guanteletes.
4. **Placas rígidas por hueso** (articuladas) con **mapa del cuerpo**: en bloque las placas pequeñas y por vértice el
   caparazón, el manguito y la palma, para que sigan a la Grasa y a la Complexión sin que la piel atraviese.
5. **Par simétrico** en una sola pieza (las dos vistas de la lámina son espejo una de otra).
6. **Cuatro zonas**: naranja, gris (articulaciones y palma), tornillos y líneas de panel.
7. **Codo abierto por el pliegue**, para que el brazo se doble sin atravesarlo.
8. **Líneas de panel en relieve** en vez de grabadas.
9. **Dedos en la postura del cuerpo**, no en la de la lámina.
