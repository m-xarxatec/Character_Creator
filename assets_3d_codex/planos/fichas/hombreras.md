# Plano de modelado — Bolero negro de cuello alto con mangas abullonadas y dije de luna

> Bolero (capa corta) de tela negra que cubre los hombros y la parte alta de la espalda, abierto delante en una V
> invertida estrecha, con **cuello alto** cerrado por una **correa con hebilla rectangular y dos broches** dorados, un
> **dije de luna** que cuelga de la hebilla y **mangas cortas abullonadas** recogidas en un **puño** sobre el codo. Sale
> de la lámina `planos/hombreras.png` (vistas de frente, lateral, espalda y 3/4; tres detalles; plano técnico;
> especificaciones; paleta; dije y herrajes). **Aunque el archivo se llama «hombreras», la imagen no es una armadura**:
> es una prenda de tela (lo dice su propia ficha: «Bolero / Capa corta», «Tela satinada»); el plano modela lo que se ve.
> El asset parecido ya aprobado es la **chaqueta corta de la armadura modular**
> (`claude_armadura_modular/generar_chaqueta.py`: bolero abierto delante, la piel recortada, separada y alisada, con
> grosor, collarín, correas y hebillas). Las mangas globo salen del **top blanco** (`claude_bodysuits/generar_top_arnes.py`,
> `GLOBE`, `shape`) y del **jersey rosa** (`generar_jersey_rosa.py`, puño), el cuello alto del **bodysuit negro y
> dorado** (`generar_bodysuit_dorado.py`, cuello bajo la barbilla con hueco mínimo a la cabeza) y del **bomber**
> (`claude_bomber/generar_bomber.py`, `collar`, rayos al cuello); los herrajes, de las hebillas de la chaqueta de la
> armadura y de los tornos y tubos del top blanco (`torus`). Se siguen las fases del apartado 7 en orden.
> La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código un bolero negro ceñido al tronco, con mangas abullonadas que no entren en el costado, cuello alto
con herrajes dorados y dije de luna, en **una sola pieza** con cuatro zonas de color, que sigue a la piel con mapa del
cuerpo.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_bolero_luna/generar_bolero_luna.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_bolero_luna/` (`bolero_luna.glb`, `bolero_luna.glb.import`, `bolero_luna.mapa`, `pack.json`) |
| Pieza | id `bolero_luna`, nombre «Bolero negro con luna» |
| Ranura | `ropa_exterior`, `cubre: []` (como la chaqueta de la armadura: se pone encima de la ropa del tronco; quita la sudadera u otra prenda exterior por ocupar la misma ranura) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`, con `.mapa` (receta de `guia_assets_con_mapa.md`) |
| Licencia | `CC0-1.0`, autor «GameMolde»; fila en `CREDITOS.md` y `godot/CREDITOS.txt`; tamaño en `CLAUDE_MAX_BYTES` de `probar_packs.gd` (PROVISIONAL) |

Herramientas que sirven (se importan, no se copian): `claude_bodysuits/cortes.py` (`cut_skin`, `neck_round`, `sleeve`,
`build`), `generar_bikini` vía `cortes` (`bk.on_skin`, `bk.push_out`), `claude_sudadera` vía `cortes` (`sud.taubin`,
`sud.nearest_skin`, `sud.joint_pos`, `sud.bone_weight`), `generar_top_arnes.py` (`axis`, `GLOBE`/`shape`, `torus`,
`smooth_line`), `generar_bodysuit_dorado.py` (cuello alto bajo la barbilla), `claude_armadura_modular/zonas.py`
(cortar la malla por la línea de una zona) y `herramientas/mapa.py` (`write_map`).

## 1. Ejes, puntos del cuerpo y medidas generales

- Metros; **Y arriba, el personaje mira a +Z, +X es su izquierda**. Simetría en x = 0, **salvo la correa del cuello,
  la hebilla, los broches y el dije** (cierre a un lado, como la imagen).
- El cuerpo de `cuerpo.glb` tiene los brazos en pose A (el brazo baja unos 48° desde la horizontal): todas las medidas
  del brazo se dan **a lo largo del eje del brazo**, no en coordenadas del mundo.
- **`t` del brazo**: 0 en la articulación `LeftUpperArm` (hombro), 1 en `LeftLowerArm` (codo); largo del brazo
  L = 0,242 m. **Ángulo `a` alrededor del brazo**: 0 = fuera y arriba, ±180° = hacia el costado (lado de la axila),
  positivo hacia delante (el mismo criterio que `STRIP_ANG` del top blanco).
- **Acimut `phi` alrededor del eje del tronco**: 0 = delante, 180° = detrás (`ta.phi_of`).

Puntos del cuerpo base (medidos en `cuerpo.glb`; el generador los vuelve a medir, no los copia):

| Punto | Posición (x; y; z) |
| --- | --- |
| Articulación `Neck` | (0; 1,414; 0,005) |
| Articulación `Head` | (0; 1,515; 0,044) |
| Parte de abajo de la barbilla | y = 1,428 (z > 0,06) |
| Base del cuello delante (hueco del esternón) | (0; 1,400; 0,070) |
| Base del cuello detrás | (0; 1,435; −0,030) |
| Media anchura del cuello | 0,053 a y = 1,44; 0,042 a y = 1,47 |
| Articulación `LeftShoulder` (inicio de la clavícula) | (0,023; 1,343; 0,022) |
| Línea del hombro (lo más alto de la piel) | y = 1,394 en x = 0,10; 1,372 en x = 0,16; 1,362 en x = 0,19 |
| Acromion (borde del hombro) | x = 0,200; y = 1,360 |
| Articulación `LeftUpperArm` (hombro) | (0,170; 1,320; 0,019) |
| Articulación `LeftLowerArm` (codo) | (0,331; 1,140; 0,020) |
| Radio de la piel del brazo (desde su eje) | t = 0,1: 0,059 medio (0,077 máx., deltoides); t = 0,3: 0,048; t = 0,5–0,9: 0,041 |
| Media anchura del tronco | y = 1,34: 0,132; y = 1,28: 0,157; y = 1,20: 0,146 |
| Alto del cuerpo base | 1,659 |

Medidas generales del bolero:

| Medida | Valor |
| --- | --- |
| Bajo detrás | recto en y = 1,150 (a la altura del bajo del pecho) |
| Bajo delante (pico de cada delantero) | y = 1,130, en \|x\| = 0,110 |
| Abertura delante (media anchura por altura) | y = 1,400: 0,012; 1,330: 0,045; 1,250: 0,080; 1,130: 0,110 |
| Grosor de la tela | 0,002 |
| Cuello alto: alto | 0,040 delante, 0,055 detrás |
| Manga: fin del abullonado | t = 0,64 |
| Puño | t = 0,62 a 0,78 (0,039 m de ancho); acaba 5,3 cm sobre el codo |

Holguras (hueco de la cara de dentro a la piel):

| Zona | Holgura |
| --- | --- |
| Tronco delante y en el costado | 0,008 (alisada: no marca el pecho) |
| Espalda | 0,008 en los omóplatos; entre ellos la tela va tensa (alisada), sin meterse en el surco de la columna |
| Hombro, por encima de la línea del hombro (copa de la manga) | 0,015 en la costura del hombro, creciendo a 0,030 sobre el acromion (manga de hombro alto) |
| Manga abullonada, lado de fuera (a = 0 ± 90°) | 0,030–0,045 (ver tabla del 4.2) |
| Manga abullonada, lado del costado (a = ±180°) | 0,012–0,015: nunca a menos de 0,015 de la piel del tronco en la pose A |
| Cuello alto | 0,006 a la piel del cuello en la base; 0,010 arriba; **≥ 0,008 a la piel de la cabeza** (barbilla y mandíbula) |
| Puño | 0,008 a la piel del brazo |
| Dije | ≥ 0,005 a la piel del pecho |

## 2. Lectura de la referencia

| Panel | Para qué sirve |
| --- | --- |
| FRENTE | Abertura en V invertida estrecha bajo el cuello; delanteros que bajan hasta el bajo del pecho; volumen de las mangas; posición de la hebilla, los broches y el dije |
| LATERAL | Hombro alto de la manga, abullonado hacia fuera y atrás, puño justo sobre el codo; alto del cuello |
| ESPALDA | Espalda lisa y recta hasta el bajo; cuello más alto detrás; costura central (más clara en el plano técnico) |
| 3/4 | Cómo el delantero se separa del pecho y llega al costado; la correa del cuello rodea hacia la izquierda del personaje |
| DETALLES (cuello) | Correa con extremo redondeado, hebilla rectangular vertical, dos broches de cúpula, dije colgado bajo la hebilla |
| DETALLES (manga) | Pliegues de fruncido sobre el puño; puño liso |
| DETALLES (tela) | Textura de la tela: **no se modela** |
| PLANO TÉCNICO | Líneas limpias: costura vertical en el centro de la espalda, pliegues de la copa de la manga y del final de la manga, puño |
| ESPECIFICACIONES / PALETA | Tipo, cuello, mangas, cierre; color único negro |
| Dije decorativo / Herrajes dorados | Forma de la luna y de su asa (asa oscura); hebilla con rodillos en los extremos; broche de cúpula con reborde |

**Estilo**: prenda de tela lisa, siluetas limpias y redondeadas, pocos pliegues y muy marcados solo en las mangas;
herrajes pequeños y pulidos. Encaja con el estilo anime del programa sin detalle de tejido.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona de color | Rígida o sigue a la piel |
| --- | --- | --- | --- | --- |
| 1 | cuerpo del bolero | Espalda, hombros y dos delanteros, abierto delante, con grosor | tela | Sigue a la piel |
| 2 | mangas | Mangas abullonadas que nacen del cuerpo (misma malla), con fruncido en la copa y abajo | tela | Sigue a la piel |
| 3 | puños | Banda lisa alrededor del brazo, sobre el final de la manga | puños | Sigue a la piel |
| 4 | costura de la espalda | Tira fina vertical del cuello al bajo | tela | Sigue a la piel |
| 5 | cuello alto | Banda vertical cerrada alrededor del cuello, con grosor y borde redondeado | tela | Sigue a la piel |
| 6 | correa del cuello | Lengüeta sobre el cuello, de la hebilla hacia la izquierda, con extremo redondeado | correa | Sigue a la piel (con el cuello) |
| 7 | hebilla | Marco rectangular vertical con rodillos arriba y abajo | herrajes | Rígida, con los pesos de su punto de anclaje en el cuello |
| 8 | broches | Dos broches de cúpula con reborde | herrajes | Rígidos, cada uno con su punto de anclaje |
| 9 | asa del dije | Tapita oscura que sujeta la luna | correa | Rígida, con el dije |
| 10 | anilla del dije | Anilla que une la hebilla con el asa | herrajes | Rígida, con el dije |
| 11 | luna | Media luna con canto redondeado | herrajes | Rígida, con los pesos del punto de anclaje de la hebilla |

## 4. Especificación de cada parte

### 4.1 Cuerpo del bolero (parte 1)

- **Método**: piel copiada, recortada e hinchada, como `generar_chaqueta.py` de la armadura modular.
  1. Recortar la piel con `ct.cut_skin` en la franja y = 1,10–1,55 con cuatro cortes: escote (`ct.neck_round` con el
     plano de la base del cuello y = 1,425 − 0,35·z, elipse de media anchura 0,062 × 0,058 centrada en z = 0,020; pasa
     por la base delante y detrás de la tabla del 1); mangas (`ct.sleeve` de cada lado en t = 0,70, dentro del puño);
     abertura delante (quitar donde \|x\| es menor que la media anchura de la tabla de la abertura, interpolada en y,
     solo para phi < 90°); bajo (detrás y = 1,150; delante y = 1,130 en el pico de \|x\| = 0,110, subiendo en línea
     suave hasta y = 1,150 en el costado, phi = 90°).
  2. `bk.on_skin` y `bk.push_out` con la holgura del tronco (0,008); alisar con `sud.taubin` 12 pasadas con los bordes
     quietos (los bordes no hacen dientes).
  3. Espalda tensa: entre phi = 140° y 180°, y = 1,20–1,40, quitar la componente hacia dentro (que la tela no siga el
     surco de la columna) y volver a alisar esa zona.
  4. Bordes de la abertura y del bajo: alisados sobre su plano como en la chaqueta cyberpunk (un solo borde continuo de
     la base del cuello al pico y del pico al bajo de la espalda).
  5. Grosor 0,002 hacia fuera con canto en los bordes. **Cara de dentro**: sí se hace (se ve por la abertura delante y
     por el bajo suelto); es la misma zona tela.
- **Altura sobre la superficie de debajo**: la piel (o la prenda del tronco): 0,008.

### 4.2 Mangas (parte 2)

- **Método**: la misma malla del 4.1 (la manga sale de la piel del brazo, sin costura en la sisa) y desplazamiento
  alisado desde el eje del brazo, como `GLOBE` y `shape` del top blanco.
- Radio de la cara de fuera de la manga, medido **desde el eje del brazo** (`ta.axis`), lado de fuera (a = 0):

| t | Radio desde el eje | Holgura a la piel |
| --- | --- | --- |
| 0,00 (costura del hombro) | piel + 0,015 | 0,015 |
| 0,12 | 0,095 | ≈ 0,030 (sobre el deltoides) |
| 0,30 | 0,092 | 0,044 |
| 0,45 | 0,088 | 0,047 |
| 0,56 | 0,075 | 0,034 |
| 0,62 | piel + 0,012 | 0,012 (se mete bajo el puño) |
| 0,70 | piel + 0,006 | 0,006 (borde, oculto por el puño) |

- **Reparto entre fuera y costado** (para no chocar con el tronco al mover el brazo): el desplazamiento sobre la piel
  se multiplica por un factor según `a`: 1,0 en a = 0; 0,85 en a = ±90° (delante y detrás); 0,35 en a = ±180°
  (costado). En la pose A la piel del brazo queda a 0,055 de la del tronco en t = 0,5 (perpendicular al brazo): con
  0,35 la manga deja **≥ 0,015** al tronco. Si en algún punto queda menos, se recorta a ese mínimo (como
  `GLOBE_SIDE` y `TORSO_KD` del top blanco).
- **Copa alta**: en t = 0–0,12 y a = −60°…+60° la manga sube 0,015 sobre el acromion (la tabla ya lo da; la línea del
  hombro del 4.1 pasa a la manga sin escalón).
- **Fruncido de la copa**: 7 pliegues verticales en t = 0,00–0,10, a = −70°…+70°: onda radial de amplitud 0,004
  (crestas y valles) que se apaga en t = 0,12.
- **Fruncido de abajo**: 14 pliegues alrededor de toda la manga en t = 0,52–0,62, amplitud 0,005 que crece hacia el
  puño, más estrechos (onda más corta) en t = 0,62. En el costado (a = ±180°) la amplitud baja a 0,002.
- Rejilla: 48 divisiones alrededor del brazo en t = 0,45–0,64 (para los pliegues); el resto, la de la piel refinada a
  0,008 entre vértices.
- **Cara de dentro**: solo en t = 0,52–0,64 no se ve (está bajo el puño); en el resto se ve poco (por la axila al
  levantar el brazo): se hace con el grosor del 4.1, sin forro aparte.

### 4.3 Puños (partes 3)

- **Forma**: banda cilíndrica lisa alrededor del brazo, sin pliegues, con los dos cantos redondeados.
- **Medidas**: de t = 0,62 a t = 0,78 (0,039 m); radio interior = piel del brazo + 0,008 (≈ 0,049–0,050 desde el eje);
  grosor 0,004; cantos con radio 0,002.
- **Método**: barrido de un perfil rectangular redondeado (0,039 × 0,004) por el anillo que forma la piel a cada t,
  con la distancia medida por rayos desde el eje del brazo (no un radio fijo: el brazo no es redondo). 40 divisiones
  alrededor, 6 a lo ancho.
- **Altura sobre la superficie de debajo**: 0,002 sobre la manga en t = 0,62–0,70 (la tapa); sobre la piel en el resto.
- **Cara de dentro**: se ve por la boca del puño (abajo): se hace el interior hasta 0,010 hacia dentro; el resto del
  interior, no.

### 4.4 Costura de la espalda (parte 4)

- Tira fina barrida sobre la superficie del 4.1 por el centro de la espalda (x = 0), de la base del cuello detrás
  (y = 1,435) al bajo (y = 1,150): ancho 0,0015, alto 0,0008, perfil de media caña. Misma zona tela. Se apoya con
  rayos sobre la tela ya alisada (no sobre la piel), para que no se hunda.

### 4.5 Cuello alto (parte 5)

- **Forma**: banda vertical cerrada (sin abertura: la correa tapa el cierre), ligeramente abierta hacia arriba,
  con grosor y borde de arriba redondeado.
- **Medidas**: base = la línea del escote del 4.1 (delante y = 1,400, detrás y = 1,435). Borde de arriba en el plano
  y = 1,470 − 0,35·z (delante, z ≈ 0,075: y = 1,444; detrás, z ≈ −0,035: y = 1,482). Alto: 0,044 delante y 0,047
  detrás con ese plano; **la imagen pide 0,055 detrás**: subir solo detrás hasta y = 1,490 (de phi = 120° a 180°, en
  curva suave). Hueco a la piel del cuello: 0,006 en la base, 0,010 arriba. Grosor 0,0025.
- **Lo que no cabe**: con un cuello de 5 cm delante el borde chocaría con la barbilla (su parte de abajo está a
  y = 1,428, delante del cuello). Se hace como el cuello del bodysuit negro y dorado: donde la piel de la cabeza
  (barbilla, mandíbula) quede a menos de 0,008 del borde, el borde baja hasta dejar 0,008. Delante queda así más bajo
  que en la imagen (≈ 4 cm).
- **Método**: rayos desde el eje del cuello (el de `Neck` a `Head`) a la piel, como el cuello del bomber, en 64
  direcciones alrededor y 8 filas de alto; sumar el hueco; alisar alrededor (3 pasadas). Grosor hacia fuera; borde de
  arriba con un medio tubo de radio 0,00125 (cordón) que une la cara de fuera con la de dentro.
- **Cara de dentro**: sí se ve (por arriba): se hace, zona tela.
- **Unión con el cuerpo del bolero**: la base del cuello se suelda al borde del escote del 4.1 (mismos vértices), sin
  escalón.

### 4.6 Correa del cuello (parte 6)

- **Forma**: lengüeta plana sobre la cara de fuera del cuello, de la hebilla hacia la izquierda del personaje (+X),
  con el extremo libre redondeado (semicírculo).
- **Medidas**: alto 0,020, centrada a 0,018 sobre la base del cuello delante (ocupa de 0,008 a 0,028); largo, medido
  sobre el cuello, de x = −0,018 (bajo la hebilla) hasta un arco de 0,060 hacia +X; extremo con radio 0,010. Grosor
  0,0015.
- **Método**: parche con grosor sobre la superficie del cuello: rejilla en (arco, alto) sobre la cara de fuera del 4.5,
  con el borde ajustado al contorno (rectángulo con un extremo redondeado), levantada 0,0005 y con canto. Se corta la
  malla por su contorno (bordes nítidos, `zonas.py` o pieza en relieve).
- **Altura sobre la superficie de debajo**: 0,0005 sobre el cuello (más su grosor).
- **Cara de dentro**: no se ve (pegada al cuello): no se hace.

### 4.7 Hebilla (parte 7)

- **Forma**: marco rectangular vertical con un rodillo en cada extremo corto (arriba y abajo), como el panel
  «Herrajes dorados» girado 90°.
- **Medidas**: exterior 0,009 de ancho × 0,024 de alto; sección de las barras largas 0,0025 × 0,0025 con aristas
  redondeadas; rodillos: cilindros horizontales de radio 0,0020 y largo 0,011 en cada extremo; tapitas de 0,0005 en
  los extremos de los rodillos.
- **Posición**: centro en x = −0,012, a 0,018 sobre la base del cuello delante (y ≈ 1,418), sobre la cara de fuera del
  cuello + 0,0015 (encima de la correa).
- **Orientación**: plana sobre el cuello, con el eje largo vertical; su normal, la del cuello en ese punto.
- **Método**: barrido de un perfil cuadrado redondeado por el rectángulo de esquinas redondeadas (radio 0,002) y dos
  tubos cerrados para los rodillos. 
- **Cara de dentro**: la de detrás del marco toca la correa: no se hace la parte que queda pegada.

### 4.8 Broches (partes 8)

- **Forma**: cúpula baja con reborde plano alrededor (panel de herrajes).
- **Medidas**: reborde de radio 0,0055 y alto 0,0008; cúpula de radio 0,0045 y alto 0,0022.
- **Posición**: centrados en la altura de la correa (0,018 sobre la base del cuello delante). Broche 1: sobre la
  correa, a un arco de 0,030 a +X desde la hebilla. Broche 2: sobre el cuello, justo pasado el extremo de la correa, a
  un arco de 0,072 (la imagen lo pone fuera de la lengüeta).
- **Método**: torno (perfil del reborde y la cúpula girado 24 pasos), apoyado sobre la superficie de debajo con su
  normal.
- **Cara de dentro**: no se ve: no se hace la base.

### 4.9 Dije: anilla, asa y luna (partes 9, 10 y 11)

- **Anilla**: toro de radio 0,0030 y tubo 0,0007 (`ta.torus`), en un plano vertical perpendicular al cuello, colgada
  del rodillo de abajo de la hebilla (y ≈ 1,406).
- **Asa**: caja de 0,004 × 0,006 × 0,003 con aristas redondeadas, de y = 1,403 a 1,397, con un agujero transversal
  por el que pasa la anilla (bastan dos placas y un puente; el agujero no hace falta hacerlo si la anilla lo tapa).
  Zona correa (en el panel del dije el asa es oscura).
- **Luna**: media luna = círculo exterior de radio 0,015 menos un círculo de radio 0,0125 desplazado 0,007 hacia +X y
  0,002 hacia arriba (abierta hacia la izquierda del personaje, como la imagen). Alto 0,030; grosor 0,0035; canto
  redondeado de radio 0,0012. Punta de arriba unida al asa.
  - **Método**: contorno de la media luna extruido (barrido de un perfil de canto redondeado por el contorno cerrado),
    tapas planas delante y detrás. 64 puntos en el contorno.
  - **Posición**: centro en (−0,012; 1,380; z de la piel del pecho en ese punto + 0,008). Cae entre los delanteros
    (allí la abertura mide ±0,020 a ±0,030), delante de la piel.
  - **Orientación**: plana, mirando a +Z, inclinada como la piel del esternón (que no se meta en ella).
- **Cara de dentro**: la de detrás de la luna sí se ve de lado: se hace.

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| tela | (0, 0, 0) | cuerpo del bolero, mangas, costura de la espalda, cuello alto | `#141414` |
| herrajes | r (1, 0, 0) | hebilla, broches, anilla, luna | `#C9A55A` |
| correa | g (0, 1, 0) | correa del cuello, asa del dije | `#1C1C1C` |
| puños | b (0, 0, 1) | puños | `#141414` |

La imagen trae un único color (negro con dorado): no hay tabla de variantes. Los puños y la correa son zonas aparte
para poder darles otro color más adelante; hoy tienen el mismo negro que la tela.

## 6. Seguir al cuerpo y presupuesto

**Pesos y formas**

- Cuerpo del bolero, mangas, costura, cuello y correa: anclas de la piel con `sud.nearest_skin(puntos, 8, máscara)`
  (máscara: tronco y cuello para el cuerpo y el cuello; brazo del lado para la manga y el puño) y pesos de la piel
  cercana (máximo 4 influencias, suman 1). Formas con el **mapa del cuerpo** (`write_map`, `own=()`): con la altura
  sobre la piel de cada vértice, para que la manga abullonada no crezca con las formas del brazo más de lo debido.
- **Reparto en el hombro y la axila** (que no se rasgue ni entre en el tronco): difuminar los pesos sobre la malla
  (media con los vecinos, 15 pasadas, luego volver a 4 influencias) solo en la copa y la axila (`UpperChest`,
  `LeftShoulder`/`RightShoulder`, `LeftUpperArm`/`RightUpperArm`). El abullonado (t = 0,12–0,62) pesa 100 %
  `UpperArm` en cuanto se pasa de t = 0,15, para que gire con el brazo como un bloque y el lado del costado (con solo
  0,015 de holgura) no se acerque al tronco. La copa (t = 0–0,12) va de 70 % `Shoulder` + 30 % `UpperArm` en la costura
  a 100 % `UpperArm` en t = 0,15. Con el brazo muy pegado al cuerpo (más que la pose A) el lado del costado tocará el
  tronco; sin físicas no se evita del todo (como en el kigurumi, J).
- Puños: los de la piel del brazo en su t (100 % `UpperArm`; el puño acaba 5 cm antes del codo y no se dobla).
- Cuello: pesos de la piel del cuello (mezcla `Neck`/`UpperChest`), sin difuminar.
- **Herrajes rígidos** (hebilla, broches, anilla, asa, luna): cada pieza toma **un solo juego** de pesos y anclas, el
  del punto de la cara de fuera del cuello bajo su centro (la luna, la anilla y el asa usan el de la hebilla). Así
  se mueven como un bloque y no se deforman. Hueso dominante: `Neck`.

**Presupuesto orientativo**

| Parte | Triángulos | Vértices |
| --- | --- | --- |
| Cuerpo del bolero (con grosor) | 9 000 | 4 700 |
| Mangas (las dos, con pliegues) | 8 000 | 4 200 |
| Puños (los dos) | 2 000 | 1 100 |
| Costura de la espalda | 300 | 200 |
| Cuello alto (con cara de dentro y cordón) | 2 000 | 1 100 |
| Correa | 400 | 250 |
| Hebilla | 700 | 400 |
| Broches (los dos) | 400 | 220 |
| Anilla y asa | 400 | 220 |
| Luna | 900 | 500 |
| **Total** | **≈ 24 000** | **≈ 12 900** |

Con mapa del cuerpo el `.glb` no lleva formas: se espera de 1,5 a 3 MB (la chaqueta de la armadura, sin mapa, pesaba
4,7 MB con 96 formas). Superficies lisas con la rejilla de la piel; detalle solo en los pliegues de las mangas; sin
caras ocultas (la manga bajo el puño no lleva cara de dentro; la piel bajo el cuello y bajo los herrajes, nada).

## 7. Fases de trabajo

1. **Medir el cuerpo**: articulaciones de la tabla del 1, eje de cada brazo (`ta.axis`), radio de la piel del brazo
   por t y por `a`, distancia brazo–tronco en la pose A por t, eje y radio del cuello por altura, piel de la cabeza
   (barbilla y mandíbula) cerca del cuello.
2. **Cuerpo del bolero**: recorte de la piel (escote, abertura, bajo, mangas en t = 0,70), holgura, alisado, espalda
   tensa, bordes alisados, grosor.
3. **Mangas**: abullonado con la tabla del 4.2 y el reparto por `a`, copa alta, recorte al mínimo de 0,015 al tronco,
   fruncido de la copa y de abajo.
4. **Cuello alto**: banda por rayos, borde por su plano, subida detrás, bajada donde la cabeza quede a menos de 0,008,
   grosor, cordón de arriba, unión con el escote.
5. **Puños y costura de la espalda**.
6. **Correa y herrajes**: correa en parche, hebilla, broches, anilla, asa y luna, en sus posiciones del 4.6–4.9.
7. **Zonas**: `COLOR_0` de la tabla del 5; bordes nítidos (cada zona es su propia geometría).
8. **Pesos y formas**: anclas de la piel, difuminado en hombro y axila, abullonado a `UpperArm`, herrajes con un solo
   juego de anclas, mapa del cuerpo.
9. **Pack**: `bolero_luna.glb` con su `.import` y `.mapa`, `pack.json` (ranura `ropa_exterior`, `cubre: []`,
   `sigue_al_cuerpo: true`, licencia `CC0-1.0`), créditos y tamaño en `probar_packs.gd`; fila en la tabla de
   `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: la textura y el brillo satinado de la tela («Tela satinada o similar»: para más adelante, cuando
  haya materiales), el brillo metálico de los herrajes (para más adelante), sombras, fondos, marcos de los paneles,
  rótulos ni el dibujo de línea del plano técnico.
- **El nombre del archivo no coincide con la imagen**: «hombreras» hace pensar en armadura, pero la lámina es un
  bolero de tela sin ninguna placa. Se modela el bolero; el generador y el pack se llaman `bolero_luna` (si se quiere
  otro nombre, se cambia en el apartado 0 sin tocar lo demás).
- **Solape con la ronda de armaduras**: la siguiente lámina, «armadura de hombro metálica», ocupa el mismo sitio que
  las mangas abullonadas (sobresalen hasta 0,047 del brazo): si se quieren llevar juntas, la hombrera metálica debe ir
  en `accesorio` y medirse sobre la manga, o sobre la piel y no combinarse con el bolero. Los «brazos robóticos»
  tapan o sustituyen el brazo: chocarán con las mangas y los puños. La «armadura femenina» puede traer cuello alto o
  piezas de hombro; se verá al leerla.
- **Deducido porque no se ve**: la forma exacta del bajo en el costado (se une el pico de delante con el bajo de la
  espalda en curva suave); el interior del bolero (sin forro de otro color: la imagen no lo enseña); si el cuello está
  abierto delante bajo la correa (se hace cerrado); el largo de la correa por detrás de la hebilla (empieza bajo ella).
- **Ambiguo y decidido aquí**: el segundo broche va sobre el cuello, pasado el extremo de la correa (así se ve en el
  detalle); el asa del dije es oscura (zona correa, como el panel del dije); la hebilla es un marco con rodillos (panel
  de herrajes) aunque en el frente parece una barra; el cuello delante queda en ≈ 4 cm en vez de 5 cm para no chocar
  con la barbilla; el pliegue de la copa son 7 pliegues y el de abajo 14 (la imagen enseña de 5 a 8 visibles por cara).
- **Lo que no cabe**: un abullonado igual por todos los lados (como en la vista de frente) entraría en el costado en la
  pose A; por eso el lado del costado lleva solo 0,012–0,015 de holgura. De frente el volumen se ve casi igual porque
  lo que más se ve es el lado de fuera.
- Sin logotipos ni marcas en la imagen: nada que sustituir.
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes
  de decidir. Las decisiones técnicas puede tomarlas libremente.
