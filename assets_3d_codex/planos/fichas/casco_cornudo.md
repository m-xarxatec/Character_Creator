# Plano de modelado — Casco cornudo medieval

> Casco cerrado de acero oscuro con dos cuernos grandes curvados hacia arriba y hacia dentro: cúpula lisa, frontal en
> punta que sobresale sobre los ojos con arista central, rejilla de agujeros redondos en forma de escudo que baja hasta
> debajo de la barbilla, placas laterales con filigrana de volutas que enmarcan la rejilla y sostienen los cuernos,
> falda de la nuca acampanada, gola en V sobre los hombros con banda de remaches, tira central y florón en la nuca.
> Sale de la lámina `planos/Tablero de referencia para casco cornudo medieval.png` (seis vistas, siete detalles,
> despiece, alambre, vistas en gris y paleta). Assets parecidos: el casco medieval de rejilla
> (`claude_casco_medieval/generar_casco_medieval.py`, ficha `assets_3d_codex/planos/fichas/casco_medieval.md`), del que se reutilizan
> la cúpula, el cerramiento bajo por secciones, los parches con agujeros, los barridos, los tornos y los remaches, y el
> casco felino v2 (aprobado), del que salen las herramientas genéricas. La gola copia la piel como el traje EVA
> (`claude_eva/`). Se siguen las fases del apartado 7 en orden. La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código un casco cornudo medieval **ceñido a la cabeza** (pared total de 2 cm), con gola, en una sola
pieza con cinco zonas de color: rígido con la cabeza salvo la gola, que sigue a la piel del cuello y los hombros.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_casco_cornudo/generar_casco_cornudo.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_cascos_cornudos/` (`casco_cornudo.glb` y `pack.json`) |
| Pieza | id `casco_cornudo`, nombre «Casco cornudo medieval» |
| Ranura | `cabeza`, `cubre: ["pelo"]` (quita el peinado sin física de pelo, como el casco medieval y el felino v2) |
| Licencia | `CC0-1.0`, autor «GameMolde» |

Herramientas que sirven:

- `claude_casco_medieval/generar_casco_medieval.py`: piel cerca del casco y `bins_field` (radio de la piel por
  casillas), cúpula `DOME`/`dome_r` (elipsoide desde `D0`, nunca a menos de piel + 0,020), cerramiento bajo
  `LOW`/`low_point` con su `TABLE` de secciones superelípticas, `patch` (parches con grosor y agujeros sobre una
  superficie), `frame_low`, `bottom_band`, `band`, `liner`, `rivet`, `crest_curve` con `tube`, `clearance`, `deltas` y
  `main` (escritura del pack).
- `claude_casco_felino_v2/generar_casco_felino_v2.py`: `slab`, `sd_poly`, `sd_line`, `tube`, `catmull`, `smooth`,
  `mirror`.
- `claude_casco/generar_casco.py` (C, `P0`, `HW`, `lathe`, formas afines de la caja de la cabeza) y
  `claude_traje/generar_traje.py` (escritura del `.glb`).
- `claude_eva/`: piel copiada, recortada e hinchada con pesos y formas tomados de la piel (para la gola).

## 1. Ejes, puntos del cuerpo y medidas generales

- Metros; **Y arriba, el personaje mira a +Z, +X es su izquierda**.
- **Punto de referencia: C, centro de la cabeza** (`cs.C`; en el cuerpo base, (0; 1,545; 0,059) en el mundo). Todas
  las posiciones son (x, y, z) respecto a C.
- **Acimut `az`**: ángulo alrededor del eje Y, 0 = delante (+Z), positivo hacia +X, ±180° = nuca. En la gola, el
  acimut se mide alrededor del eje vertical del cuello, x = 0, z = −0,030.
- **Arco**: distancia sobre la superficie; para pasar acimut a metros se usa `R_REF` = 0,105 como en el medieval.
- Simetría en el plano x = 0: todo es simétrico (cada cuerno es el espejo del otro).

Cabeza medida sobre el cuerpo base (respecto a C):

| Punto | Posición |
| --- | --- |
| Coronilla | y = +0,115 (z = −0,012) |
| Nuca | z = −0,108 (y = +0,040) |
| Frente, sobre las cejas | z = +0,085 (y = +0,030) |
| Ojos | y de −0,005 a +0,020; z = +0,075 |
| Punta de la nariz | z = +0,101 (y = −0,030) |
| Barbilla | z = +0,078 (y = −0,100); su parte de abajo en y = −0,110 |
| Orejas | x = ±0,084; y de −0,045 a +0,013; z de −0,084 a −0,004 |
| Ancho del cráneo sobre las orejas | x = ±0,071 (y = +0,030) |
| Cuello | a y = −0,120: x = ±0,062, z de −0,080 a +0,022 |
| Hombros | empiezan en y = −0,140 (x = ±0,087); su parte de arriba baja a y = −0,168 en x = ±0,145 |

Medidas generales del casco:

| Medida | Valor |
| --- | --- |
| Pared total de la cabeza (carcasa + hueco hasta la cara de dentro) | 0,020 m |
| Cúpula, exterior | el elipsoide del medieval: centro (0; +0,010; −0,010), semiejes x 0,092, y 0,125, z 0,120 |
| Base de la cúpula | plano y = +0,030 |
| Borde inferior del casco | y = −0,120 en los lados y la nuca; baja hasta y = −0,140 en la punta de la rejilla (x = 0) |
| Raíz de cada cuerno | (±0,082; +0,075; −0,005), az = ±93,6° |
| Punta de cada cuerno | (±0,126; +0,302; −0,058) |
| Ancho total con los cuernos | 0,352 m (x de −0,176 a +0,176) |
| Alto total | 0,518 m (de y = −0,215, punta de la gola, a y = +0,303, punta de los cuernos) |
| Gola | de y = −0,100 (dentro del casco) a y = −0,215 delante y −0,168 sobre los hombros; ancho x = ±0,150 |

Holguras (hueco entre la piel y la cara de dentro de lo que la toca):

| Zona | Exterior sobre la piel | Composición |
| --- | --- | --- |
| Cúpula (sobre y = +0,030) | 0,020 | carcasa 0,006 + hueco 0,014; la cara de dentro (4.2) va a 0,004 de la piel y tapa el hueco |
| Cerramiento bajo y rejilla | 0,020 | placa 0,003 + hueco 0,017, como el medieval |
| Orejas | 0,020 desde el borde de la oreja | secciones de la tabla del 4.3 (x = ±0,104 a la altura de las orejas) |
| Borde inferior del casco | hueco ≥ 0,014 a la piel del cuello | ≥ 0,005 a la cara de fuera de la gola |
| Gola | 0,009 | hueco 0,006 + placa 0,003 |

Regla de medida (la misma del medieval): el radio exterior desde C en cada dirección es el mayor entre la forma de la
tabla (cúpula o secciones) y la piel + 0,020, suavizado con las casillas vecinas.

## 2. Lectura de la referencia

| Panel de la imagen | Para qué sirve |
| --- | --- |
| Fila superior, 1.ª (frontal) | Silueta: cuernos en media luna (salen de las sienes, se abren y vuelven hacia dentro), frontal con punta en V sobre la nariz, rejilla en escudo con punta abajo, placas laterales que la enmarcan, gola en V |
| Fila superior, 2.ª y 6.ª (tres cuartos) | Vuelo del frontal sobre los ojos, volumen de las placas laterales, raíz de los cuernos sobre las placas |
| Fila superior, 3.ª y 5.ª (lateral) | Borde trasero festoneado de las placas laterales, inclinación de los cuernos hacia atrás, falda de la nuca |
| Fila superior, 4.ª (trasera) | Tira central con florón, cinta de la base con remaches, falda acampanada con banda de remaches, gola ancha |
| Detalle 1: cuerno | Cono curvo liso que se afila hasta una punta fina |
| Detalle 2: frontal | Borde de arriba del frontal en relieve claro y la punta que sobresale |
| Detalle 3: rejilla | Agujeros redondos en tresbolillo |
| Detalle 4: placa lateral | Filigrana de volutas y tallos en relieve |
| Detalle 5: gola | Banda clara con remaches que dobla en V delante |
| Detalle 6: nuca | Cinta horizontal y tira central que acaba en un florón |
| Detalle 7 | Textura del acero: no se modela |
| Despiece | Piezas: dos cuernos, cúpula con frontal, rejilla, dos placas laterales, gola, remaches |
| Alambre | Cúpula, frontal y gola lisas (rejilla gruesa); cuernos con anillos regulares |
| Vistas en gris | Volúmenes sin color; confirman la forma y la curva de los cuernos |
| Paleta | Cuatro colores: casi negro, gris medio, plata, bronce |

**Estilo**: superficie dura de fantasía medieval, volúmenes limpios, cantos claros en relieve que marcan cada borde y
filigrana en relieve. En Godot el aspecto lo da el shader del proyecto; aquí solo cuenta la forma.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona | Seguir al cuerpo |
| --- | --- | --- | --- | --- |
| 1 | cúpula | Carcasa de arriba, de la base a la coronilla | carcasa | rígida, `Head` |
| 2 | cara de dentro | Superficie interior de la cúpula, a 0,004 de la piel | carcasa | rígida, `Head` |
| 3 | cerramiento bajo | Cierra la cabeza de la base de la cúpula al borde inferior, con falda acampanada en la nuca | carcasa | rígida, `Head` |
| 4 | rejilla | Placa en escudo con unos 70 agujeros redondos delante de la cara | rejilla | rígida, `Head` |
| 5 | frontal | Placa sobre la frente con punta en V, vuelo sobre los ojos y arista central | carcasa | rígida, `Head` |
| 6 | placas laterales | Dos placas con borde trasero festoneado que enmarcan la rejilla y suben hasta la raíz de los cuernos | carcasa | rígida, `Head` |
| 7 | filigrana | Bordes, tallos y volutas en relieve de las placas laterales | adornos | rígida, `Head` |
| 8 | cuernos | Dos cuernos cónicos curvos | cuernos | rígida, `Head` |
| 9 | ribetes | Borde enrollado del vuelo del frontal, borde de arriba del frontal, tira central, cinta trasera, banda de la falda y borde inferior | ribete | rígida, `Head` |
| 10 | florón y remate | Florón de la nuca y remate de la frente | adornos | rígida, `Head` |
| 11 | gola | Placa sobre el cuello y los hombros con punta en V delante | carcasa | sigue a la piel |
| 12 | banda de la gola | Banda en relieve por el borde de abajo de la gola | ribete | sigue a la piel |
| 13 | remaches | 40 cabezas redondas | adornos | rígidos (`Head`) los 16 del casco; los 24 de la gola siguen a la piel |

## 4. Especificación de cada parte

Todas las posiciones son respecto a C. «Embebido» = lo que entra cada pieza en la de debajo: 0,0015 (`EMBED`).
Los contornos en (az, y) se recortan con `sd_poly` como en el medieval.

### 4.1 Cúpula

- **Forma**: la del medieval sin cambios: casquete del elipsoide exterior, de y = +0,030 a la coronilla, nunca a menos
  de piel + 0,020 (`dome_r`).
- **Construcción**: rejilla en ángulos de 4,5° con tapa de polo en abanico (`dome_grid`); grosor 0,006 con `slab`, sin
  cara de dentro. Se quitan las caras que quedan del todo bajo el frontal, la tira central, el florón, la parte alta de
  las placas laterales y la base de los cuernos.
- **Cara de dentro**: no se ve; la hace la parte 2.

### 4.2 Cara de dentro

- Como el forro del medieval (`liner`): superficie a 0,004 de la piel (`skin_radius` + 0,004), de y = +0,030 a la
  coronilla, una sola cara mirando a la cabeza, con su borde enrollado (tubo de radio 0,004) que la une con la cara de
  dentro del cerramiento. **Zona carcasa** (la lámina no enseña forro de otro color).

### 4.3 Cerramiento bajo

- **Secciones**: las superelipses del medieval (exponente 2,3, interpolación por y) con su tabla, cambiando solo la
  última fila:

  | y | semiancho x | zf (delante) | zb (nuca) |
  | --- | --- | --- | --- |
  | +0,030 | 0,091 | +0,108 | −0,128 |
  | +0,010 | 0,103 | +0,110 | −0,124 |
  | −0,010 | 0,104 | +0,116 | −0,120 |
  | −0,030 | 0,100 | +0,121 | −0,110 |
  | −0,060 | 0,092 | +0,115 | −0,100 |
  | −0,090 | 0,086 | +0,106 | −0,096 |
  | −0,120 | 0,084 | +0,098 | −0,100 |
  | −0,140 | 0,080 | +0,092 | — (solo la parte delantera) |

- **Borde inferior** `y_bottom(az)`: y = −0,120 de |az| = 60° a la nuca; para |az| < 60°,
  y = −0,140 + 0,020 · (|az| / 60°)^0,6 (punta en x = 0, y = −0,140; −0,1324 en az = ±12°).
- **Falda de la nuca**: de y = −0,095 al borde (y = −0,120), la sección se abre hacia fuera hasta 0,008 en el borde
  (suavizado en S); a pleno en |az| ≥ 90°, de 0 a pleno entre |az| = 70° y 90°, nada delante de 70°.
- **Hueco de la rejilla**: dentro del contorno de la rejilla (4.4) reducido 0,006 el cerramiento no existe.
- **Construcción**: rejilla en (az, y) de 80 columnas por 34 filas con el borde inferior y el hueco de la rejilla
  ajustados a su contorno (`frame_low`, `patch` con región); grosor 0,003 con `slab`, **con cara de dentro** (se ve
  desde abajo y por los agujeros de la rejilla). Sin muesca, sin costura y sin ranura de la nuca (la lámina no las
  tiene).

### 4.4 Rejilla

- **Forma**: escudo curvo delante de la cara, 0,0015 por fuera del cerramiento (misma superficie desplazada por su
  normal). Contorno de la mitad izquierda (az, y), espejo en la derecha:
  (0°; +0,026) → (40°; +0,026) → (42°; −0,020) → (36°; −0,070) → (24°; −0,105) → (10°; −0,128) → (0°; −0,140).
  El borde de arriba queda bajo el vuelo del frontal; los lados, bajo las placas laterales (solapan 0,006); la punta
  llega al borde inferior y la cubre su ribete.
- **Agujeros**: redondos, radio 0,0045, en tresbolillo: filas cada 0,010 en y empezando en y = +0,016; en cada fila,
  centros cada 0,0115 de arco, las filas pares con un centro en x = 0 y las impares desplazadas media separación. Solo
  se hace el agujero cuyo borde queda a ≥ 0,004 del contorno y a ≥ 0,003 de la zona que tapan el frontal y las placas
  laterales. En el cuerpo base salen unos 70.
- **Construcción**: `patch` sobre la superficie del cerramiento con rejilla en (az, y) de paso 0,002, el contorno y
  cada agujero ajustados (distancia al círculo, 12 lados por agujero). Grosor 0,003, con cara de dentro y con las
  paredes de cada agujero (se ven de lado).

### 4.5 Frontal

- **Contorno** (az, y), mitad izquierda:
  - Borde de abajo (el vuelo): y = +0,004 en az = 0 (punta en V sobre la nariz), recta hasta y = +0,024 en
    |az| = 28°, y = +0,024 hasta |az| = 75°.
  - Lado: |az| = 75°, de y = +0,024 a y = +0,070.
  - Borde de arriba (Catmull-Rom): (75°; +0,070) → (50°; +0,088) → (25°; +0,104) → (0°; +0,112).
- **Altura sobre la superficie de debajo** (la cúpula por encima de y = +0,030 y el cerramiento por debajo): con `s` de
  0 en el borde de arriba a 1 en el de abajo, h = 0,0015 + 0,0145 · s²; el vuelo sobresale 0,016 sobre los ojos. Entre
  |az| = 60° y 75° el vuelo baja en línea recta hasta 0,004.
- **Arista central**: en x = 0, de la punta en V al borde de arriba, se añaden 0,004 · (1 − |arco| / 0,030) (cero a
  0,030 de arco del centro), para el canto vivo de la lámina.
- **Construcción**: `patch` con grosor 0,003 sobre la envolvente cúpula/cerramiento, cara de fuera y cantos. El hueco
  bajo el vuelo se cierra con una tira barrida del borde de abajo hasta la superficie de debajo (zona carcasa); así no
  se ve la rendija. Cara de dentro no (queda pegada).

### 4.6 Placas laterales

- **Contorno** (az, y) de la placa izquierda, espejo en la derecha:
  - Delante (sobre el borde de la rejilla): (36°; +0,028) → (36°; −0,020) → (30°; −0,070) → (18°; −0,105) →
    (4°; −0,136).
  - Abajo: sigue `y_bottom(az)` + 0,004 de (4°) a (80°).
  - Atrás, borde festoneado de tres lóbulos (Catmull-Rom): (80°; −0,116) → (84°; −0,085) → (98°; −0,065) →
    (96°; −0,040) → (106°; −0,020) → (100°; +0,005) → (108°; +0,020) → (102°; +0,050).
  - Arriba, lóbulo bajo la raíz del cuerno: (102°; +0,050) → (93°; +0,058) → (80°; +0,052) → (76°; +0,030), y bajo
    el vuelo del frontal hasta (36°; +0,028).
- **Altura**: 0,0015 sobre la rejilla, el cerramiento y la cúpula (la envolvente de las tres); grosor 0,0025; canto
  redondeado de 0,001. Por arriba entra bajo el vuelo del frontal; por el lóbulo de arriba entra bajo la base del cuerno.
- **Construcción**: `patch` con contorno `sd_poly`; cara de fuera y canto, sin cara de dentro. Se quitan las caras de
  la rejilla, el cerramiento y la cúpula que quedan del todo debajo.

### 4.7 Filigrana (sobre cada placa lateral)

- **Borde**: tira de 0,003 de ancho y 0,0012 de relieve a 0,003 por dentro de todo el contorno de la placa.
- **Volutas**: cuatro espirales de 1,5 vueltas (del radio exterior a un cuarto de él), tubo de radio 0,0013 que muere
  en la placa en el extremo de dentro. Centros (az, y) y radio exterior: (90°; +0,038) 0,009; (62°; +0,006) 0,011;
  (78°; −0,050) 0,010; (48°; −0,092) 0,008. Giran alternando el sentido (la primera hacia delante).
- **Tallo**: tira de 0,0025 de ancho y 0,0012 de relieve por una curva Catmull-Rom que pasa por el arranque exterior de
  cada voluta, en orden, y acaba en (8°; −0,128).
- **Construcción**: tiras y tubos barridos sobre la placa (`strip`, `tube`), embebidos la mitad de su alto. Zona
  adornos.

### 4.8 Cuernos

- **Curva del eje** del cuerno izquierdo (x, y, z), Catmull-Rom; el derecho, espejo en x:

  | Punto | x | y | z |
  | --- | --- | --- | --- |
  | P0 (raíz, dentro de la cúpula) | +0,082 | +0,075 | −0,005 |
  | P1 | +0,112 | +0,090 | −0,010 |
  | P2 | +0,140 | +0,118 | −0,016 |
  | P3 | +0,158 | +0,158 | −0,024 |
  | P4 (lo más abierto) | +0,164 | +0,200 | −0,034 |
  | P5 | +0,158 | +0,240 | −0,044 |
  | P6 | +0,144 | +0,276 | −0,052 |
  | P7 (punta) | +0,126 | +0,302 | −0,058 |

  Largo del eje: 0,276 m. Sale casi en horizontal hacia fuera, sube, y la punta vuelve hacia dentro y hacia atrás.
- **Radio** por fracción del largo (interpolado suave): 0 → 0,020; 0,15 → 0,0185; 0,35 → 0,0155; 0,55 → 0,0120;
  0,75 → 0,0080; 0,90 → 0,0045; 1,0 → 0,0008, cerrado con una tapa redondeada.
- **Raíz**: P0 queda 0,008 por dentro de la cara de fuera de la cúpula; el disco del extremo no se hace (queda dentro)
  y su borde queda ≥ 0,006 por fuera de la cara de dentro (4.2).
- **Construcción**: `tube` por la curva con marcos de transporte paralelo (sin giro), 48 anillos de 16 lados, más
  densos donde la curva dobla. Sección redonda.

### 4.9 Ribetes

- **Borde del vuelo**: tubo de radio 0,0025 por el borde de abajo del frontal, de |az| = 75° a 75° pasando por la
  punta en V.
- **Borde de arriba del frontal**: tira de 0,007 de ancho y 0,0015 de relieve por el lado y el borde de arriba del
  frontal (sin el borde de abajo), cantos redondeados de 0,001.
- **Tira central**: tira de 0,010 de ancho y 0,0025 de relieve en x = 0, del remate de la frente (y = +0,112) por la
  coronilla hasta la nuca en y = +0,074 (arriba del florón).
- **Cinta trasera**: tira en relieve de y = +0,026 a +0,040 sobre la cúpula y el cerramiento, de az = ±100° por la
  nuca, 0,002 de relieve (`band` del medieval recortada en acimut).
- **Banda de la falda**: tira de y = −0,120 a −0,108 sobre la falda, de az = ±80° por la nuca, 0,002 de relieve.
- **Borde inferior**: tubo de radio 0,002 por todo el borde inferior del casco (cerramiento, placas laterales y punta
  de la rejilla), centrado en el canto (`bottom_band`).
- Todas, tiras barridas o `lift` sobre la superficie de debajo. Zona ribete.

### 4.10 Florón y remate

- **Florón de la nuca**: en x = 0, de y = +0,074 a +0,042 sobre la nuca (encima de la cinta trasera). Hoja central en
  rombo alargado con la punta abajo, 0,010 de ancho y 0,032 de alto; travesaño de 0,024 × 0,004 en y = +0,068; dos
  volutas de radio 0,007 centradas en (±0,011; +0,058) que se enrollan hacia fuera y arriba. Parche de 0,0015
  (hoja y travesaño) y tubo de radio 0,0013 (volutas).
- **Remate de la frente**: en x = 0, centrado en y = +0,112 sobre el borde de arriba del frontal: tres lóbulos
  redondos de radio 0,005 en (0; +0,119) y (±0,008; +0,112) y una gota con la punta abajo hasta y = +0,100; 0,0015
  sobre el ribete. Parche con grosor.
- Zona adornos.

### 4.11 Gola

- **Forma**: placa sobre el cuello y los hombros, desde y = −0,100 (dentro del casco) hasta el borde de abajo.
- **Borde de abajo** `y_edge(az)` (acimut alrededor del eje del cuello), interpolado suave:

  | az | 0° | 20° | 45° | 70° | 90° | 120° | 150° | 180° |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | y | −0,215 | −0,205 | −0,185 | −0,172 | −0,168 | −0,175 | −0,188 | −0,192 |

  Además se corta a 0,150 de radio horizontal desde el eje del cuello (sobre los hombros). La punta delantera hace la V.
- **Construcción**: piel copiada del cuello, los hombros y la parte de arriba del pecho y la espalda, recortada entre
  y = −0,100 y el borde de abajo (borde ajustado a su contorno), hinchada 0,006 por la normal y alisada con tres pasadas
  para que no marque clavículas; grosor 0,003 con `slab`, cara de fuera y canto de abajo, sin cara de dentro (pegada a
  la piel). El borde de arriba queda tapado por el casco.

### 4.12 Banda de la gola

- Tira de 0,012 de ancho y 0,002 de relieve por el borde de abajo de la gola (dobla en la V delante), cantos
  redondeados de 0,001. Zona ribete.

### 4.13 Remaches

- Casquetes esféricos (`rivet`, torno de 10 lados y 4 anillos), embebidos 0,0005, sin cara de abajo. Zona adornos.
- **Cinta trasera**: 7, radio 0,0035 y 0,002 de alto, en y = +0,033 y az = ±115°, ±140°, ±160° y 180°.
- **Banda de la falda**: 7, radio 0,0035 y 0,002 de alto, en y = −0,114 y az = ±100°, ±130°, ±155° y 180°.
- **Tira central**: 2, radio 0,003 y 0,002 de alto, en la nuca a y = +0,105 y +0,088.
- **Gola**: 24, radio 0,0035 y 0,002 de alto, en el centro de la banda cada 0,035 de largo, simétricos, uno en la
  punta en V y uno en la nuca.

## 5. Zonas de color

| Zona | Combinación `COLOR_0` | Piezas que la usan | Color de referencia |
| --- | --- | --- | --- |
| carcasa | (0,0,0) | cúpula, cara de dentro, cerramiento bajo, frontal (con el cierre del vuelo), placas laterales, gola | `#5D6065` |
| ribete | r = 1 | borde del vuelo, borde de arriba del frontal, tira central, cinta trasera, banda de la falda, borde inferior, banda de la gola | `#B9B7B1` |
| rejilla | g = 1 | rejilla (placa y paredes de los agujeros) | `#3B3D41` |
| cuernos | b = 1 | los dos cuernos | `#1D1F23` |
| adornos | r = g = 1 | filigrana, florón, remate y remaches | `#8D806D` |

Cada zona es geometría propia (pieza, parche, tira o tubo). La lámina trae una sola paleta: no hay variantes.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**: todo 100 % `Head` salvo la gola, su banda y sus 24 remaches, que toman los pesos de la piel más cercana
  (`Neck`, `UpperChest`, `LeftShoulder`, `RightShoulder`…; máximo 4 influencias que suman 1), como el traje EVA.
- **Formas**: lo rígido, afines de la caja de la cabeza (las del medieval, `deltas`); la gola, el desplazamiento de su
  piel de origen (por índice, más su hinchado), con los mismos nombres de forma. No lleva `.mapa`: la pieza mezcla formas
  afines y de piel, y las afines quedan fuera del mapa (guía del mapa del cuerpo). Con cada forma se comprueba con
  `clearance` que la piel no atraviesa la cúpula ni el cerramiento, y que entre el borde inferior del casco y la gola
  quedan ≥ 0,005 en reposo.
- **Presupuesto** (orientativo; sin caras ocultas):

  | Parte | Triángulos | Vértices |
  | --- | --- | --- |
  | cúpula | 3 000 | 1 600 |
  | cara de dentro | 1 800 | 950 |
  | cerramiento bajo (con cara de dentro) | 5 500 | 2 900 |
  | rejilla con unos 70 agujeros | 13 000 | 7 000 |
  | frontal (con arista y cierre del vuelo) | 3 500 | 1 900 |
  | placas laterales | 1 200 | 700 |
  | filigrana | 5 500 | 3 000 |
  | cuernos (2) | 3 100 | 1 600 |
  | ribetes | 3 000 | 1 700 |
  | florón y remate | 1 200 | 700 |
  | gola | 3 500 | 1 900 |
  | banda de la gola | 800 | 450 |
  | remaches (40) | 3 200 | 2 000 |
  | **Total** | **48 300** | **26 300** |

  El medieval pesa 11,0 MB con 53 092 triángulos; este debe quedar parecido. Superficies lisas (cúpula, cerramiento,
  gola, cuernos) con rejilla gruesa; rejilla fina solo en la placa perforada y en la filigrana.

## 7. Fases de trabajo

1. **Medir el cuerpo**: C, piel cerca del casco y radio de la piel por casillas (como el medieval); piel del cuello,
   los hombros y la parte alta del pecho y la espalda para la gola, con su eje del cuello.
2. **Pieza principal**: cúpula (4.1), cara de dentro (4.2) y cerramiento bajo con la falda y el hueco de la rejilla
   (4.3).
3. **Partes secundarias**: rejilla con sus agujeros (4.4), frontal (4.5), placas laterales (4.6), cuernos (4.8) y gola
   (4.11).
4. **Detalles**: filigrana (4.7), ribetes (4.9), florón y remate (4.10), banda de la gola (4.12) y remaches (4.13);
   quitar las caras tapadas.
5. **Zonas**: `COLOR_0` de cada parte según el apartado 5.
6. **Pesos y formas**: `Head` y formas afines para lo rígido; pesos y formas de la piel para la gola.
7. **Pack**: `casco_cornudo.glb` y `pack.json` en `godot/packs/claude_cascos_cornudos/` (ranura `cabeza`,
   `cubre: ["pelo"]`, licencia `CC0-1.0`), y su fila en la tabla de `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: el martillado y el rayado del acero, reflejos y brillos, el maniquí y su peana, los fondos y
  marcos de los paneles, el despiece, el alambre ni las vistas en gris.
- **Para más adelante** (fuera del formato de hoy): aspecto metálico (PBR) del acero y de los cuernos, y el oscuro de
  dentro de los agujeros.
- **Deducido porque no se veía o era ambiguo**:
  - **Gola que sigue a la piel**: el contexto pedía el casco rígido con `Head`, pero la lámina pone la gola sobre los
    hombros; rígida, chocaría con los hombros en cuanto gire la cabeza. Se hace siguiendo la piel y entra bajo el borde
    del casco, como una gola de verdad. Si el usuario la prefiere rígida, la alternativa es quitarla y dejar el casco
    hasta el borde inferior; eso se le pregunta antes de construirla.
  - **Proporciones**: la lámina dibuja la cabeza más alta que la real. Al ceñir a 0,020 de la piel, lo vertical se
    acorta; los cuernos se miden con la escala del ancho del casco (más fiable) y salen de 0,276 m de eje, con la punta
    0,187 sobre la coronilla.
  - **Raíz de los cuernos**: se ve sobre la sien, encima de las placas laterales; se fija en az = ±93,6°, y = +0,075, y
    sin anillo en la base (la lámina no lo enseña claro).
  - **Inclinación de los cuernos hacia atrás**: en los laterales la punta parece ir hacia atrás, pero la perspectiva
    confunde; se fija en 0,053 de la raíz a la punta.
  - **Número de agujeros**: la vista frontal enseña unas 11 filas por 7 u 8 columnas; se fija la malla en tresbolillo
    del 4.4 (unos 70).
  - **Remate de la frente y florón**: en la frontal hay un adorno pequeño donde acaba la tira central y en la trasera
    un florón; se simplifican en volúmenes (lóbulos, hoja y volutas) sin copiar el dibujo.
  - **Filigrana**: la lámina trae muchas volutas finas; se reducen a cuatro volutas, un tallo y el borde por placa.
  - **Cara de dentro**: la lámina no enseña forro; la cara de dentro de la cúpula va en la zona carcasa.
  - **Color de la rejilla**: la paleta no lo trae; se toma `#3B3D41`, más oscuro que la carcasa como en las vistas.
  - **Sin logotipos ni marcas**: la lámina no trae ninguno.
- **Ante cualquier decisión visual no cubierta** (colores, formas, partes nuevas), Claude Code pregunta al usuario
  antes de decidir. Las decisiones técnicas (pasos de rejilla dentro del presupuesto, orden interno, nombres de
  funciones) puede tomarlas libremente.
