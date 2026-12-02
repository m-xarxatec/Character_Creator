# Plano de modelado — Casco medieval de rejilla con cresta y ala

> Casco cerrado de acero oscuro de tipo gladiador: cúpula con cresta acanalada, ala ancha caída en campana, rejilla
> perforada delante de los ojos, placas bajas que cierran la cabeza hasta debajo de la barbilla, placas laterales,
> cierres en T, remaches y un medallón con cabeza de león en la frente. Sale de la lámina
> `planos/Lámina de diseño de casco medieval.png` (cinco vistas, seis detalles, despiece, alambre, vistas en gris y
> paleta). El asset parecido ya aprobado es el casco felino v2 (`claude_casco_felino_v2/generar_casco_felino_v2.py`):
> carcasa como superficie implícita alrededor del centro de la cabeza, parches con grosor encima, tiras, tornos y
> barridos; se reutiliza su infraestructura y su forma de trabajar. Se siguen las fases del apartado 7 en orden.
> La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código un casco medieval cerrado, **ceñido a la cabeza** (pared total de 2 cm), en una sola pieza con
cinco zonas de color, rígido con la cabeza.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_casco_medieval/generar_casco_medieval.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_cascos_medievales/` (`casco_medieval.glb` y `pack.json`) |
| Pieza | id `casco_medieval`, nombre «Casco medieval de rejilla» |
| Ranura | `cabeza`, `cubre: ["pelo"]` (quita el peinado sin física de pelo, como el casco felino v2) |
| Licencia | `CC0-1.0`, autor «GameMolde» |

Herramientas que sirven (solo infraestructura, como hace el v2): `claude_casco/generar_casco.py` (cuerpo, `C` centro
de la cabeza, `P0`, `HW`, formas afines de la caja de la cabeza) y `claude_traje/generar_traje.py` (escritura del
`.glb`). Del v2 sirven de ejemplo: `skin_radius` (radio de la piel por casillas de ángulos), `slab` (grosor con canto),
`patch` y `lift` (parches sobre la carcasa), `sd_poly` y `sd_line` (contornos), `strip` y `tube` (tiras y tubos),
`clearance` y `deltas` (comprobación del hueco y formas).

## 1. Ejes, puntos del cuerpo y medidas generales

- Metros; **Y arriba, el personaje mira a +Z, +X es su izquierda**. Se trabaja directamente en los ejes del proyecto
  (no en los de una ficha de Blender, como el v2).
- **Punto de referencia de todo el plano: C, centro de la cabeza** = centro de la esfera mínima que contiene la piel
  de la cabeza (`cs.C`; en el cuerpo base, (0; 1,545; 0,059) en el mundo). Todas las posiciones son (x, y, z)
  respecto a C.
- **Acimut `az`**: ángulo alrededor del eje Y, 0 = delante (+Z), positivo hacia +X (izquierda del personaje),
  ±180° = nuca. **Elevación `el`**: ángulo sobre el plano horizontal que pasa por C.
- Simetría en el plano x = 0: todo es simétrico.

Cabeza medida sobre el cuerpo base (respecto a C):

| Punto de la cabeza | Posición |
| --- | --- |
| Coronilla (lo más alto) | y = +0,115 (z = −0,012) |
| Nuca (lo más atrás) | z = −0,108 (y = +0,040) |
| Frente, sobre las cejas | z = +0,085 (y = +0,030) |
| Ojos | y de −0,005 a +0,020; z = +0,075 |
| Punta de la nariz | z = +0,101 (y = −0,030) |
| Barbilla | z = +0,078 (y = −0,100); su parte de abajo en y = −0,110 |
| Orejas | x = ±0,084; y de −0,045 a +0,013; z de −0,084 a −0,004 |
| Ancho del cráneo sobre las orejas | x = ±0,071 (y = +0,030) |
| Cuello y trapecios | a y = −0,120: x = ±0,062, z de −0,080 a +0,022; a y = −0,140 empiezan los hombros (x = ±0,087) |

Medidas generales del casco:

| Medida | Valor |
| --- | --- |
| Pared total (carcasa + forro + hueco) | 0,020 m en todo el casco |
| Cúpula, exterior | elipsoide de centro (0; +0,010; −0,010) y semiejes x 0,092, y 0,125, z 0,120 (coronilla en y = +0,135, nuca en z = −0,128) |
| Base de la cúpula (cinta y arranque del ala) | plano y = +0,030 |
| Ancho total con el ala y su borde | 0,285 m (x de −0,1425 a +0,1425) |
| Fondo total con el ala y su borde | 0,339 m (z de −0,1795 a +0,1595) |
| Alto total con la cresta | 0,340 m (de y = −0,150, punta de las placas bajas, a y = +0,190, punta de la cresta) |
| Borde inferior de las placas bajas | y = −0,150 en la punta delantera; y = −0,120 en los lados y la nuca |

Holguras (hueco entre la piel y la cara de dentro de lo que la toca):

| Zona | Exterior sobre la piel | Composición |
| --- | --- | --- |
| Cúpula (sobre y = +0,030) | 0,020 | carcasa 0,006 + forro 0,010 + hueco 0,004 |
| Rejilla y placas bajas | 0,020 | placa 0,003 + hueco 0,017 (sin forro: la lámina no lo enseña) |
| Orejas | 0,020 desde el borde de la oreja | la sección del cerramiento se ensancha a x = ±0,104 |
| Borde inferior (cuello y trapecios) | hueco mínimo 0,012 a la piel del cuello | se mide sobre la piel, no solo en la tabla |

Regla de medida: el radio exterior desde C en cada dirección es **el mayor** entre la forma de la tabla (cúpula o
secciones del 4.3) y el radio de la piel + 0,020 (`skin_radius` del v2 con casillas de 3°), suavizado con las
casillas vecinas para que no salgan bultos. La tabla está calculada para que en el cuerpo base mande casi siempre la
forma de la lámina; el máximo con la piel solo protege de las cabezas más grandes.

## 2. Lectura de la referencia

| Panel de la imagen | Para qué sirve |
| --- | --- |
| Fila superior, 1.ª (frontal) | Silueta de frente: poste de la cresta centrado, medallón en la frente, ala simétrica, rejilla con nervio central, placas bajas partidas con dos puntas abajo, cierres en T |
| Fila superior, 2.ª y 3.ª (tres cuartos y lateral) | Curva de la cresta (frente casi vertical, cae hacia la nuca), caída en campana del ala, placas laterales, fila de remaches sobre la cinta |
| Fila superior, 4.ª (lateral trasero) | Placas laterales solapadas sobre las bajas, la cinta y su ribete claro |
| Fila superior, 5.ª (trasera) | La cresta baja por la nuca hasta la cinta; las placas bajas cierran la nuca con una ranura vertical |
| Detalle 1: cresta | Lámina con estrías que salen de la base y marco claro en el borde delantero y en el de arriba |
| Detalles 2 y 3: cinta y medallón | Cinta en relieve con canto claro, remache redondo, medallón con melena en relieve y cabeza de león de frente |
| Detalle 4: rejilla | Agujeros redondos y estrellas de cuatro puntas alternados |
| Detalle 5: cierre | Pletina en T con pasador, sobre la unión de la rejilla y la placa baja |
| Detalle 6: interior del ala | Cara de abajo del ala de color beige (forro) |
| Despiece | Piezas: cresta, cúpula con ala, rejilla, dos placas laterales, dos placas bajas, cuatro remaches, medallón, cierre |
| Alambre | Rejilla moderada; la cúpula y el ala son lisas (pocas filas) |
| Vistas en gris | Volúmenes sin color; confirman la forma |
| Paleta | Cuatro colores: acero oscuro, gris medio, acero claro, beige |

**Estilo**: ilustración de superficie dura, volúmenes lisos y redondeados, cantos claros en relieve que marcan cada
borde. En Godot el aspecto lo da el shader del proyecto; aquí solo cuenta la forma.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona | Seguir al cuerpo |
| --- | --- | --- | --- | --- |
| 1 | cúpula | Carcasa de arriba, de la cinta a la coronilla | carcasa | rígida, `Head` |
| 2 | forro | Cara de dentro de la cúpula | forro | rígida, `Head` |
| 3 | cerramiento bajo | Las dos placas bajas: cierran la cabeza de la cinta a la barbilla, con costura delante, ranura detrás y muesca en V abajo | carcasa | rígida, `Head` |
| 4 | rejilla | Placa delantera perforada con 24 agujeros y nervio central | rejilla (nervio: ribete) | rígida, `Head` |
| 5 | placas laterales | Dos placas trapezoidales a los lados de la rejilla | carcasa | rígida, `Head` |
| 6 | ala | Ala en campana alrededor de la base de la cúpula | carcasa (arriba), forro (abajo) | rígida, `Head` |
| 7 | ribetes | Borde enrollado del ala, cinta de la base de la cúpula y borde enrollado de las placas bajas | ribete | rígida, `Head` |
| 8 | cresta | Lámina acanalada sobre la línea central, con poste delantero y marco | carcasa (marco: ribete) | rígida, `Head` |
| 9 | medallón | Disco con melena y cabeza de león en relieve, en la frente | adornos | rígida, `Head` |
| 10 | remaches | 16 cabezas redondas (cúpula, placas laterales, cierres) | adornos | rígida, `Head` |
| 11 | cierres | Dos pletinas en T con pasador | adornos | rígida, `Head` |

## 4. Especificación de cada parte

Todas las posiciones son respecto a C. «Embebido» = lo que entra cada pieza en la de debajo para que no queden
rendijas: 0,0015 (como `EMBED` del v2).

### 4.1 Cúpula

- **Forma**: casquete del elipsoide exterior del apartado 1, de la base (y = +0,030) a la coronilla. El centro está
  desplazado 0,010 hacia arriba y hacia atrás porque el cráneo sobresale más por ahí.
- **Hueco resultante** en el cuerpo base: coronilla 0,020; sobre la frente 0,023; lados sobre las orejas 0,020;
  nuca 0,0185. A y = +0,100 los lados quedan a 0,014 de la piel con el elipsoide solo: ahí manda el máximo con la
  piel + 0,020 (regla del apartado 1).
- **Construcción**:
  1. Rejilla en ángulos (az, el), paso de 4,5°, de la fila de la base (la intersección con y = +0,030) al polo, con
     tapa de polo en abanico (como `shell_grid` del v2).
  2. Radio en cada dirección: el mayor entre el elipsoide y `skin_radius` + 0,020, suavizado con las casillas vecinas.
  3. Grosor 0,006 hacia dentro con `slab`, pero **sin la cara de dentro** (la tapa el forro): solo cara de fuera y el
     canto de la base, que queda tapado por la cinta.
  4. Se quitan las caras que quedan del todo bajo la cresta y bajo el medallón.
- **Cara de dentro**: no se ve; no se hace.

### 4.2 Forro

- **Forma**: superficie lisa por dentro de la cúpula, a 0,004 de la piel (radio = `skin_radius` + 0,004, sin
  acolchado: la lámina no lo enseña), de y = +0,030 a la coronilla.
- **Construcción**: la misma rejilla en ángulos que la cúpula, una sola cara mirando hacia la cabeza. En la base,
  un borde enrollado (tubo de radio 0,004) que une el forro con la cara de dentro del cerramiento bajo.
- Solo se ve desde abajo por el hueco del cuello; por eso basta una cara.

### 4.3 Cerramiento bajo (las dos placas bajas)

- **Forma**: superficie cerrada alrededor de la cabeza, de y = +0,030 (dentro de la cúpula, embebida 0,003) hasta el
  borde inferior. Cada sección horizontal es una superelipse (exponente 2,3) con su semiancho en x, su frente zf y su
  nuca zb (centro en z = (zf + zb) / 2). Tabla del exterior:

  | y | semiancho x | zf (delante) | zb (nuca) |
  | --- | --- | --- | --- |
  | +0,030 | 0,091 | +0,108 | −0,128 (igual a la cúpula a esa altura) |
  | +0,010 | 0,103 | +0,110 | −0,124 |
  | −0,010 | 0,104 | +0,116 | −0,120 |
  | −0,030 | 0,100 | +0,121 | −0,110 |
  | −0,060 | 0,092 | +0,115 | −0,100 |
  | −0,090 | 0,086 | +0,106 | −0,096 |
  | −0,120 | 0,084 | +0,098 | −0,100 |
  | −0,150 | 0,076 | +0,088 | — (solo existe la parte delantera) |

  Entre filas, interpolación suave (Catmull-Rom por y). Así la cabeza queda dentro con 0,020 en las orejas, la nariz y
  la barbilla, y el casco se estrecha hacia abajo en forma de huevo, como en la lámina.
- **Borde inferior**: y = −0,120 de |az| = 60° a la nuca; de |az| = 60° a az = 0 baja en curva suave (coseno) hasta
  y = −0,150 en la punta delantera.
- **Muesca delantera en V**: en x = 0, de y = −0,150 a y = −0,128; abertura de 0,018 abajo (las dos puntas en
  x = ±0,009) que se cierra en el vértice de arriba. Recortada por su contorno (`sd_poly`), no por la rejilla.
- **Costura delantera**: ranura de 0,002 de ancho y 0,0015 de fondo en x = 0, de y = −0,040 (bajo la rejilla) a la
  muesca.
- **Ranura de la nuca**: abertura de 0,004 de ancho en x = 0 detrás, del borde inferior (y = −0,120) a y = −0,040,
  con el extremo de arriba redondeado.
- **Hueco a la rejilla**: en |az| ≤ 58° y por encima del borde de abajo de la rejilla menos 0,008 (y > −0,048 en el
  centro, y > −0,044 en az = ±58°) el cerramiento no existe: ahí la pared es la rejilla, que solapa 0,008.
- **Construcción**: rejilla en (az, y) de 80 columnas por 34 filas, borde inferior y bordes de la muesca, la ranura y
  el hueco de la rejilla ajustados a su contorno; grosor 0,003 hacia dentro con `slab`, **con cara de dentro** (se ve
  desde abajo y por los agujeros de la rejilla). Se comprueba que la piel no pasa del exterior − 0,015 en ninguna
  sección y que el hueco al cuello en el borde inferior es ≥ 0,012.

### 4.4 Rejilla

- **Forma**: placa curva delante de los ojos, de |az| ≤ 58°, de y = +0,028 (bajo la cinta, embebida en la cúpula) a
  y = −0,040 en el centro (su borde de abajo sube a y = −0,036 en az = ±58°). Va 0,0015 por fuera del cerramiento bajo
  (misma superficie de la tabla del 4.3, desplazada por su normal), y su borde de abajo solapa 0,008 a la placa baja.
- **Agujeros** (24, simétricos): tres filas a y = +0,014, −0,006 y −0,026; cuatro columnas por lado a az = ±9°, ±21°,
  ±33° y ±45°. Alternan en damero: (fila + columna) par → círculo de radio 0,0055; impar → estrella de cuatro puntas
  (puntas arriba, abajo y a los lados) de radio exterior 0,0065 con lados cóncavos (radio interior 0,0028). La fila de
  arriba empieza con círculo en az = ±9°.
- **Nervio central**: tira en relieve en x = 0 de toda la altura de la rejilla, 0,008 de ancho, 0,003 sobre la
  rejilla, con canto redondeado; se prolonga 0,004 sobre la placa baja. Zona ribete.
- **Construcción**: parche con grosor (`patch` del v2) en una rejilla en (az, y) fina (paso 0,0015 en arco), con el
  borde exterior y el de cada agujero ajustados a su contorno (`sd_poly` para las estrellas, distancia al círculo para
  los redondos). Grosor 0,003, con cara de dentro y con las paredes de cada agujero (se ven al mirar de lado). El nervio
  es una tira barrida (`strip`) sobre la superficie.

### 4.5 Placas laterales

- **Forma**: trapecio curvo pegado al cerramiento a cada lado de la rejilla, solapando su borde.
- **Medidas**: de az = ±52° a ±74° arriba y de ±54° a ±72° abajo (0,034 de arco arriba y 0,028 abajo); borde de arriba
  en y = +0,026 (bajo el ala) y borde de abajo inclinado de y = −0,044 (lado de delante) a y = −0,052 (lado de atrás).
  Grosor 0,0025, 0,0015 por fuera de la rejilla y del cerramiento.
- **Construcción**: parche con grosor sobre la superficie del 4.3 (`patch`, contorno con `sd_poly`), canto
  redondeado de 0,001. Cara de dentro no (queda pegada); solo cara de fuera y canto. Dos remaches (4.10).
- Se quitan las caras de la rejilla y del cerramiento que quedan del todo debajo.

### 4.6 Ala

- **Forma**: ala en campana alrededor de la base de la cúpula: cae fuerte junto a la cúpula y se aplana hacia el borde.
- **Medidas**: arranca en la sección de la cúpula a y = +0,030 (x = ±0,091, z de −0,128 a +0,108). Perfil en cada
  acimut, medido en horizontal hacia fuera desde ese arranque: curva Bézier cuadrática de (0; 0) a (0,048; −0,024)
  con control en (0,010; −0,016) (primera cifra: distancia horizontal; segunda: altura). El borde queda en y = +0,006,
  6 mm sobre la línea de los ojos y 0,048 por fuera de la cúpula: x = ±0,139, z = +0,156 delante y −0,176 detrás.
  Grosor 0,003.
- **Construcción**: barrido del perfil por la curva de la base de la cúpula (72 pasos de acimut, 8 pasos de perfil),
  cara de arriba (zona carcasa) y cara de abajo (zona forro) como dos superficies separadas, unidas por el tubo del
  borde (4.7). El arranque, embebido 0,002 en la cúpula; la cinta tapa la unión.

### 4.7 Ribetes

- **Borde del ala**: tubo de radio 0,0035 por el borde exterior del ala (72 pasos, 8 lados). Zona ribete.
- **Cinta de la base de la cúpula**: tira en relieve de y = +0,030 a +0,042 alrededor de toda la cúpula, 0,002 sobre
  ella, cantos redondeados de 0,001. Parche con grosor (`lift` del v2) con los bordes de arriba y abajo nítidos. Zona
  ribete.
- **Borde de las placas bajas**: tubo de radio 0,002 por todo el borde inferior del cerramiento (incluida la muesca en
  V y los dos lados de la ranura de la nuca), centrado en el canto. Zona ribete.

### 4.8 Cresta

- **Forma**: lámina en el plano x = 0, sobre la línea central de la cúpula, con el frente casi vertical y el borde de
  arriba que cae hacia la nuca hasta morir sobre la cinta.
- **Base**: la línea de la cúpula en x = 0, de delante (y = +0,095, z = +0,078) por la coronilla hasta detrás
  (y = +0,045, z = −0,125). Embebida 0,003 en la cúpula.
- **Borde de fuera** (curva por puntos (y, z), Catmull-Rom): (+0,095; +0,082) → (+0,190; +0,084) (frente, el poste) →
  (+0,188; +0,040) → (+0,178; 0,000) → (+0,160; −0,045) → (+0,130; −0,090) → (+0,090; −0,122) → (+0,045; −0,130)
  (punta trasera, sobre la cinta). Alto sobre la cúpula: 0,055 en la coronilla, 0,000 en la punta trasera.
- **Grosor**: 0,008 en la base, 0,006 en el borde de arriba, cantos redondeados.
- **Marco**: barrido de una sección redondeada por el borde delantero y el de arriba: 0,014 de ancho (x) por 0,010 de
  fondo en el poste delantero (de la base a y = +0,190); 0,009 × 0,005 al empezar el borde de arriba, que se estrecha a
  0,007 × 0,004 en la punta trasera. Zona ribete.
- **Estrías**: 6 por cada cara de la lámina, tiras de 0,002 de ancho y 0,0008 de relieve que salen de la base y se
  abren hacia el borde de arriba en abanico (la primera paralela al poste, la última a 0,015 de la punta trasera);
  terminan a 0,004 del marco. Zona carcasa.
- **Construcción**: la lámina, rejilla entre la base y el borde de fuera (24 pasos a lo largo, 6 de alto) extruida
  ±0,004 → ±0,003 en x; el marco, barrido de perfil por curva; las estrías, tiras barridas (`strip`) sobre las dos
  caras. Las caras de la lámina dentro de la cúpula se quitan.

### 4.9 Medallón

- **Posición**: centro sobre la cúpula en x = 0, y = +0,068 (z = +0,096 en la superficie), mirando por la normal de la
  cúpula; queda bajo el poste de la cresta (su borde de arriba en y = +0,083).
- **Forma y medidas**: disco de radio 0,015 y 0,002 de alto (torno con canto redondeado); melena: corona de 14 lóbulos
  en relieve entre radio 0,009 y 0,015, 0,0012 sobre el disco; cabeza de león de frente dentro del radio 0,009, como
  relieve de volúmenes simples: frente y cejas (bulto de 0,012 × 0,004), dos ojos hundidos 0,0008, hocico (bulto de
  0,008 × 0,006, 0,002 de alto) y boca abierta (hueco de 0,005 × 0,003, 0,001 de fondo) bajo el hocico.
- **Construcción**: torno para el disco; la melena y la cabeza, parches con grosor sobre el disco (rejilla polar con
  los contornos ajustados). Zona adornos.

### 4.10 Remaches

- **Forma**: casquete esférico (torno de 10 lados y 4 anillos) sobre la superficie, embebido 0,0005.
- **Cúpula**: 8 de radio 0,004 y 0,0025 de alto, a y = +0,056, en az = ±40°, ±80°, ±120° y ±160°.
- **Placas laterales**: 2 por placa, radio 0,003 y 0,002 de alto, en su eje central a 0,007 del borde de arriba y del
  de abajo.
- **Cierres**: 2 por cierre (4.11), radio 0,0025 y 0,0015 de alto.
- Total 16. Zona adornos. Cara de abajo no se hace.

### 4.11 Cierres

- **Posición**: dos, en az = ±17° (x = ±0,033), sobre la unión de la rejilla con la placa baja.
- **Forma**: pletina en T: brazo vertical de 0,006 de ancho de y = −0,030 a −0,058; travesaño de 0,018 × 0,005
  centrado en y = −0,052; extremos redondeados; 0,0015 de grueso sobre la superficie. Pasador: tubo horizontal de
  radio 0,0018 y 0,010 de largo, centrado en el brazo a y = −0,040 (sobre la línea de unión). Remaches a y = −0,034 y
  en el centro del travesaño.
- **Construcción**: parche con grosor sobre la rejilla y la placa baja (contorno con `sd_poly`), y el pasador como
  tubo. Zona adornos.

## 5. Zonas de color

| Zona | Combinación `COLOR_0` | Piezas que la usan | Color de referencia |
| --- | --- | --- | --- |
| carcasa | (0,0,0) | cúpula, cerramiento bajo, placas laterales, cara de arriba del ala, lámina y estrías de la cresta | `#2C2D31` |
| ribete | r = 1 | borde del ala, cinta, borde de las placas bajas, nervio de la rejilla, marco de la cresta | `#C4C6C9` |
| rejilla | g = 1 | rejilla (placa y paredes de los agujeros) | `#9A9DA1` |
| forro | b = 1 | forro y su borde enrollado, cara de abajo del ala | `#A69882` |
| adornos | r = g = 1 | medallón, remaches, cierres y pasadores | `#6F7075` |

Cada zona es geometría propia (pieza, parche o tira); ningún borde de color está pintado sobre una superficie. La
lámina trae una sola paleta: no hay variantes.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**: todo 100 % `Head` (rígido), como el casco felino v2.
- **Formas**: afines de la caja de la cabeza (escala y desplazamiento por ejes con cada forma del cuerpo), con la
  función de formas de `claude_casco/generar_casco.py` como el v2 (27 formas). Con cada forma se comprueba con
  `clearance` que la piel no atraviesa ni la cúpula ni el cerramiento (hueco ≥ 0,004 en la cúpula y ≥ 0,012 en el
  borde del cuello).
- **Presupuesto** (orientativo; sin caras ocultas):

  | Parte | Triángulos | Vértices |
  | --- | --- | --- |
  | cúpula | 3 000 | 1 600 |
  | forro | 1 800 | 950 |
  | cerramiento bajo (con cara de dentro) | 6 000 | 3 200 |
  | rejilla con 24 agujeros y nervio | 8 000 | 4 500 |
  | placas laterales | 500 | 300 |
  | ala (dos caras) | 2 300 | 1 300 |
  | ribetes | 2 400 | 1 300 |
  | cresta (lámina, marco y estrías) | 3 500 | 2 000 |
  | medallón | 1 500 | 850 |
  | remaches (16) | 1 300 | 750 |
  | cierres | 600 | 350 |
  | **Total** | **31 000** | **17 300** |

  El v2 pesa 9,0 MB con 43 485 triángulos y 27 formas; este debe quedar por debajo. Superficies lisas (cúpula, ala,
  cerramiento) con rejilla gruesa; la rejilla fina solo en la placa perforada y el medallón.

## 7. Fases de trabajo

1. **Medir el cuerpo**: C, piel cerca de la cabeza con su hueco (0,004 en la cabeza, 0,012 en el cuello), radio de la
   piel por casillas (`skin_radius`) y las secciones de la tabla del 4.3 comparadas con la piel + 0,020.
2. **Pieza principal**: cúpula (4.1), forro (4.2) y cerramiento bajo (4.3) con su muesca, costura, ranura y hueco de
   la rejilla.
3. **Partes secundarias**: rejilla con agujeros y nervio (4.4), placas laterales (4.5), ala (4.6) y cresta con marco
   (4.8).
4. **Detalles**: ribetes (4.7), estrías de la cresta, medallón (4.9), remaches (4.10) y cierres (4.11); quitar las
   caras tapadas.
5. **Zonas**: `COLOR_0` de cada parte según el apartado 5.
6. **Pesos y formas**: 100 % `Head` y formas afines de la caja de la cabeza; hueco con cada forma.
7. **Pack**: `casco_medieval.glb` y `pack.json` en `godot/packs/claude_cascos_medievales/` (ranura `cabeza`,
   `cubre: ["pelo"]`, licencia `CC0-1.0`), y su fila en la tabla de `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: reflejos y brillos del acero, el rayado y la textura del forro, el contorno de la ilustración,
  los fondos y marcos de los paneles, el despiece (no se exporta), el alambre ni las vistas en gris.
- **Para más adelante** (fuera del formato de hoy): aspecto metálico (PBR) del acero y textura del forro.
- **Deducido porque no se veía o era ambiguo**:
  - **Medallón**: en la vista frontal está en el centro de la frente, bajo el poste de la cresta; en las vistas de
    tres cuartos parece desplazado hacia un lado. Se pone uno solo, centrado (manda la vista frontal).
  - **Cabeza de león**: no es una marca registrada, pero se modela simplificada como relieve de volúmenes (frente,
    ojos, hocico, boca) y no copia el dibujo de la lámina.
  - **Cierre de la nuca**: la vista trasera enseña las placas bajas cerrando la cabeza con una ranura vertical; se
    deduce que las dos placas bajas rodean la cabeza de delante a la nuca (en el despiece no hay placa trasera).
  - **Forro**: la lámina solo lo enseña bajo el ala (beige). Se pone en la cúpula para cumplir la pared de 2 cm pedida
    (carcasa + forro + hueco); las placas bajas no llevan forro (placa de 3 mm y hueco).
  - **Ceñido**: la lámina dibuja un casco más holgado; por pedido del responsable la cúpula y las placas quedan a
    0,020 de la piel. Por eso las orejas ensanchan el cerramiento hasta x = ±0,104 (con el cráneo sobre las orejas en
    ±0,071, a ras de las orejas no cabe una pared de 2 cm más estrecha). El ala y la cresta conservan su tamaño
    respecto a la cúpula.
  - **Borde inferior**: la lámina lo baja más en la nuca; aquí se queda en y = −0,120 detrás y en los lados, porque a
    y = −0,140 empiezan los trapecios y el casco chocaría con los hombros.
  - **Número de agujeros**: la vista frontal enseña 4 columnas por 3 filas por lado; la de tres cuartos, alguna más.
    Se fijan 24.
  - **Color de la rejilla**: en la lámina es más clara que la cúpula; la paleta no trae ese tono y se toma `#9A9DA1`.
- **Ante cualquier decisión visual no cubierta** (colores, formas, partes nuevas), Claude Code pregunta al usuario
  antes de decidir. Las decisiones técnicas (pasos de rejilla dentro del presupuesto, orden interno, nombres de
  funciones) puede tomarlas libremente.
