# Plano de modelado — Vestido blanco y negro con peto de cuello alto, volantes de hombro y mangas abullonadas sueltas

> Conjunto blanco y negro de una pieza: **peto negro** sin mangas de cuello mao con abertura en ojiva en el pecho y dos
> faldones en punta, **espalda corta**, **volantes blancos de hombro**, **falda blanca** de talle alto con dos paneles
> ribeteados y **costados abiertos con cordones cruzados**, y **mangas negras sueltas abullonadas** con puño fruncido,
> volante negro y volante blanco. Sale de `planos/vestido  mangas 2.png` (cinco vistas, despiece y ocho detalles).
> Pariente aprobado: `claude_vestido_mangas/generar_vestido_mangas.py` (ficha `vestido_mangas.md`). Sirven además el
> qipao (`claude_vestido/generar_vestido.py`: cuello mao, sisas, envolvente, formas del pecho), el bolero
> (`claude_bolero_luna/generar_bolero_luna.py`: piel recortada, rayos, tubo cerrado) y las tiras sobre la piel del top
> blanco (`claude_bodysuits/generar_top_arnes.py`). Se siguen las fases del apartado 7 en orden. La revisión visual la
> hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código el conjunto completo en **una sola pieza** con cinco zonas de color, que sigue a la piel con mapa
del cuerpo, con 28 000 vértices como máximo.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_vestido_mangas_2/generar_vestido_mangas_2.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_vestido_mangas_2/` (`vestido_mangas_2.glb`, `.glb.import`, `.mapa`, `pack.json`) |
| Pieza | id `vestido_mangas_2`, nombre «Vestido blanco y negro con mangas abullonadas» |
| Ranura | `ropa_torso`, `cubre: ["ropa_piernas"]` (como el pariente) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`, con `.mapa`; formas del pecho propias (`FORMAS_PROPIAS`) |
| Licencia | `CC0-1.0`, autor «GameMolde»; fila en `CREDITOS.md` y `godot/CREDITOS.txt`; tamaño en `CLAUDE_MAX_BYTES` (PROVISIONAL) |

Qué es igual y qué cambia respecto a `vestido_mangas`:

| Parte | Igual o cambia |
| --- | --- |
| Envolvente del tronco y las piernas (`env`, `CAIDA`, `HANG`, `HOLD`), eje largo del brazo (`LongAxis`, `lax_at`), `skin_radius`, `arm_tris`, `turn`, `split`, `bell_weights`, escritura del `.glb` y del mapa | **Igual** |
| Puño fruncido de arriba (`cuff`) | Mismo método; **cambian** las medidas: t = 0,50–0,66, 22 frunces, holgura 0,006 |
| Manga | **Cambia**: no es campana; es globo que se recoge en una cintura fruncida y acaba en volante negro y volante blanco |
| Corpiño palabra de honor, vivo del escote, costuras de princesa | **No están**: los sustituyen peto, espalda corta y cuello mao |
| Falda larga, negra, con cuatro aberturas y tiras de costado | **Cambia**: blanca, de y = 1,140 a 0,550, dos paneles, una abertura por lado con punta en ojiva, sin tiras, con ribete negro |
| Cuello mao, sisas con vivo, volantes de hombro, cordones cruzados | **Nuevo** |
| Zonas de color | **Cambia**: cinco (antes cuatro), dos blancas y tres negras |

## 1. Ejes, puntos del cuerpo y medidas generales

- Metros; **Y arriba, mira a +Z, +X es su izquierda**. Todo es simétrico en x = 0.
- **Acimut `phi`** alrededor del eje vertical (x = 0, z = 0,03): 0° delante, ±90° costados, 180° detrás.
- **`t` del brazo**: 0 en `LeftUpperArm`, 1 en `LeftLowerArm`, 2 en `LeftHand`; largos 0,242 y 0,238.
  **Ángulo `a`** alrededor del brazo, como en el pariente.
- **Ángulo `θ` de la sisa**: alrededor del centro de la sisa en el plano (z, y): 0° arriba, positivo hacia delante.
- **Escala de la lámina**: 0,0021 m por píxel en las cinco vistas (hombro en y = 1,385; bajo del pecho en 1,145).
- Pose A, antebrazo hacia delante, piernas abiertas.

Puntos medidos en `cuerpo.glb` (el generador los vuelve a medir):

| Punto | Valor |
| --- | --- |
| `LeftUpperArm` / `LeftLowerArm` / `LeftHand` | (0,170; 1,320; 0,019) / (0,331; 1,140; 0,020) / (0,453; 1,016; 0,183) |
| `Neck` / `Head` / `Hips` | (0; 1,414; 0,005) / (0; 1,515; 0,044) / (0; 0,874; 0,013) |
| Cuello a y = 1,41 / 1,43 / 1,45 (radio desde z = 0,03, a 90°) | 0,053–0,075 / 0,050–0,059 / 0,051 |
| Cuello detrás (180°) a y = 1,41 / 1,46 | 0,058 / 0,045 |
| Mentón (punto más bajo) | (0; 1,443; 0,107); mandíbula a 45°: y = 1,445, radio 0,053 |
| Hombro en x = 0,15 | y = 1,382 |
| Unión brazo-tronco (anillo) | x 0,132–0,196; y 1,236–1,384; z −0,046–0,098 |
| Punta del pecho / bajo del pecho | (±0,070; 1,209; 0,152) / y = 1,150 |
| Tronco a y = 1,14 / 1,05 (cintura) | media anchura 0,131 / 0,127; z −0,045–0,141 / −0,038–0,136 |
| Cadera a y = 0,85 / muslo a y = 0,79 | media anchura 0,166 / 0,180; z a y = 0,85: −0,081–0,118 |
| Entrepierna | y = 0,771 |
| Radio del brazo a t = 0,5 / 0,7 | 0,045 (máx. 0,053) / 0,042 (máx. 0,048) |
| Mano desde el eje a t = 2,0 / 2,17 / 2,25 | 0,028 / 0,075 / 0,094 (pulgar) |

Medidas generales:

| Medida | Valor |
| --- | --- |
| Cuello: costura con el peto y la espalda | delante y = 1,378; costados 1,405; detrás 1,410 |
| Cuello: borde de arriba | detrás y = 1,462; costados 1,452; esquinas redondas de delante (phi = ±35°) 1,434; escote en pico del centro 1,420 |
| Peto y espalda: ancho de hombros (borde de la sisa) | x = ±0,148 en y = 1,385 |
| Abertura en ojiva: punta | x = 0, y = 1,333 |
| Faldones del peto: esquinas / punta | y = 0,971 / y = 0,948 |
| Espalda: bajo | y = 1,176 (recto) |
| Falda: cinta de arriba | y = 1,129 a 1,140, en todo el contorno |
| Falda: punta de la abertura lateral | phi = ±90°, y = 1,050 |
| Falda: bajo de delante | centro y = 0,550; esquinas 0,562 (curva) |
| Falda: bajo de detrás | centro y = 0,566; esquinas 0,570 |
| Ribetes de la falda / cordones | 0,011 / 0,008 de ancho |
| Manga: largo del arranque al filo del volante blanco | t = 0,50 a 2,30 (0,429 sobre el eje) |
| Grosor de la tela | 0,002 (volantes 0,0012) |

Holguras (cara de dentro a la piel):

| Zona | Holgura |
| --- | --- |
| Hombros, pecho y espalda | 0,004 |
| Faldones por debajo de y = 1,145 | 0,010 a la piel y 0,004 a la cara de fuera de la falda |
| Cuello | 0,006 a 0,010 a la piel del cuello; ≥ 0,008 al mentón y a la mandíbula |
| Sisa | 0,004 a la piel; tira de debajo del brazo 0,003 |
| Volante de hombro | ≥ 0,010 a la piel del hombro y del brazo, salvo los 0,010 junto a la sisa |
| Falda y cinta de arriba | 0,004 (cintura) → 0,006 (cadera, y ≤ 0,86) a la envolvente |
| Cordones | 0,0015 a la piel de la cadera o a la envolvente |
| Puño fruncido de arriba | 0,006 |
| Globo | ≥ 0,008 a la piel; ≥ 0,020 a la falda y al peto |
| Volantes del puño | ≥ 0,008 a la piel de la muñeca y de la mano |

## 2. Lectura de la referencia

| Panel | Para qué sirve |
| --- | --- |
| Fila 1, vista 1 (frente) | Anchos, alturas, ojiva, faldones, perfil de la manga, volantes |
| Fila 1, vista 2 (tres cuartos delante) | Abertura entre peto y costado, tira bajo el brazo, cordones, punta de la abertura lateral |
| Fila 1, vista 3 (perfil) | Sisa en elipse, anchura del volante, caída del faldón pegado a la falda, cordones |
| Fila 1, vistas 4 y 5 (detrás) | Espalda corta, cinta de la falda, panel de detrás, cordones |
| Fila 2, peto y espalda | Contornos completos, costuras, cuello, pespunte de la sisa |
| Fila 2, volantes | Volante con banda; silueta de abanico |
| Fila 2, falda delante y detrás | Contorno del panel, ribete en todo el borde, panel de detrás más corto |
| Fila 2, mangas | Globo simétrico, frunces y volantes |
| Detalles 1 a 3 | Cuello (esquinas redondas, canto), volante en la sisa, ojiva con pespunte paralelo al borde |
| Detalles 4 a 6 | Cordones planos cruzados, esquina del ribete a inglete, cintura fruncida con volante doble |
| Detalles 7 y 8 | Telas negra y blanca: solo color |

**Estilo**: tela lisa mate, bicolor, líneas limpias; volumen solo en volantes y mangas.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona de color | Rígida o sigue a la piel |
| --- | --- | --- | --- | --- |
| 1 | peto | Delantero sin mangas con ojiva central y dos faldones en punta | corpiño | Sigue a la piel |
| 2 | espalda | Pieza corta de hombro a hombro, bajo recto, unida al peto por hombros y bajo el brazo | corpiño | Sigue a la piel |
| 3 | cuello | Cuello mao con abertura delante y esquinas redondas | corpiño | Sigue a la piel |
| 4 | vivos de sisa | Cordón negro alrededor de cada sisa | corpiño | Sigue a la piel |
| 5 | costuras | Central de delante y de detrás, base del cuello, pespuntes de ojiva, sisa y bajo de la espalda | corpiño | Sigue a la piel |
| 6 | volantes de hombro | Abanico fruncido blanco en cada sisa | volantes | Sigue a la piel (base de cada columna) |
| 7 | falda | Paneles de delante y de detrás, unidos por arriba | falda | Sigue a la piel |
| 8 | costuras de la falda | Laterales (cinta a punta de abertura) y centrales tenues | falda | Sigue a la piel |
| 9 | cinta de arriba | Ribete horizontal de la cintura | ribetes | Sigue a la piel |
| 10 | ribetes de la falda | Bordes de las aberturas y bajos | ribetes | Sigue a la piel |
| 11 | cordones | Tres cruces y un cordón horizontal por lado | ribetes | Sigue a la piel |
| 12 | puños fruncidos | Banda elástica en lo alto de cada manga | mangas | Sigue a la piel |
| 13 | globos | Manga abullonada | mangas | Sigue al brazo por `t` |
| 14 | volantes negros | Bajo la cintura fruncida | mangas | Sigue al brazo por `t` |
| 15 | volantes blancos | Asoman bajo los negros | volantes | Sigue al brazo por `t` |

## 4. Especificación de cada parte

### 4.1 Peto y espalda (partes 1 y 2)

- **Método**: piel del tronco copiada (sin brazos ni cabeza) de y = 0,94 a y = 1,42, recortada con `tr.clip` por los
  contornos de abajo, separada 0,004 por la normal y alisada; por debajo de y = 1,24 cada vértice va al mayor entre
  piel + holgura y la envolvente con caída (`CAIDA`), para que el faldón baje recto desde el pecho. Los faldones van
  por encima de la falda (holguras del apartado 1).
- **Ojiva y borde interior** (|x| a cada altura): 0 en y = 1,333; 0,022 en 1,310; 0,043 en 1,282; 0,060 en 1,257;
  0,060 en 1,210; 0,055 en 1,140; 0,050 en 1,050; 0,045 en 0,971. Punta superior con radio 0,006; lados en curva suave.
- **Borde exterior del faldón**: del vértice de la abertura de costado (x = ±0,135, y = 1,240) en curva a |x| = 0,128
  en y = 1,200; 0,122 en 1,145; 0,114 en 1,060; 0,099 en 0,971.
- **Punta**: de (±0,099; 0,971) y (±0,045; 0,971) a (±0,067; 0,948); picos de radio 0,002. Ancho abajo 0,054; en
  y = 1,140, 0,067.
- **Sisa**: elipse en el plano (z, y) de centro (0,015; 1,304), semiejes 0,057 (z) y 0,079 (y), de y = 1,225 a
  1,383; el borde está en x = ±0,148 arriba, ±0,139 a y = 1,36 y ±0,155 abajo.
- **Tira bajo el brazo**: une el peto con la espalda, ancho 0,028, del vértice de la abertura de costado (y = 1,240,
  delante) a la costura lateral (phi = ±90°, y = 1,225 a 1,190). Abertura de costado entre la tira, el faldón y la
  cinta de la falda: piel a la vista.
- **Espalda**: de la costura del cuello y el hombro al bajo recto en y = 1,176, de costura lateral a costura lateral;
  contorno de la sisa igual que delante; costura lateral de y = 1,225 a 1,190 y de ahí al bajo en diagonal.
- **Grosor**: dos caras y canto (0,002) en los faldones y la tira; una cara con vuelta interior de 0,015 en el resto
  de los bordes (ojiva, sisa, bajo de la espalda). El interior no se ve en el resto y no se hace.

### 4.2 Cuello (parte 3)

- **Método**: superficie paramétrica como el cuello del qipao (rejilla en `phi` × altura): 72 columnas × 7 filas, dos
  caras con canto superior redondo de 0,003 y grosor 0,002. Base sobre la costura del apartado 1, con 0,003 de tela
  hacia abajo metida bajo el peto.
- Radio desde (0, z = 0,03) a 90°: 0,072 en la base (y = 1,405) y 0,057 arriba (y = 1,452); a 180°: 0,066 abajo y
  0,055 arriba; a 0°: 0,054 abajo y 0,062 arriba (borde libre bajo el mentón).
- Borde de arriba: alturas de la tabla, curva suave; delante, esquinas redondeadas de radio 0,018 que bajan al pico
  central en y = 1,420; de ahí a la costura, los dos bordes se tocan en x = 0 con ranura de 0,0015.

### 4.3 Vivos de sisa y costuras (partes 4 y 5)

- **Vivo**: tubo cerrado por el contorno de la sisa, radio 0,0025, 8 lados, 64 tramos, 0,001 por fuera de la tela.
- **Costuras**: tiras barridas, ancho 0,0025, alto 0,0006: central de delante (x = 0, de y = 1,378 a 1,333); central
  de detrás (x = 0, de 1,410 a 1,178); base del cuello en todo el contorno; pespunte paralelo a la ojiva a 0,006 del
  borde, de la punta hasta y = 1,257; pespunte de la sisa a 0,007 del borde; pespunte del bajo de la espalda a 0,006.

### 4.4 Volantes de hombro (parte 6)

- **Método**: superficie paramétrica (`θ` × radio) que nace bajo el vivo de la sisa; 96 columnas × 8 filas, dos caras
  (0,0012), canto simple. El arco va de θ = −125° (detrás, y = 1,255) a θ = +125° (delante, y = 1,260).
- **Largo radial** según θ: 0,094 a 0°; 0,100 a ±45°; 0,085 a ±80°; 0,045 a ±110°; 0,012 a ±125° (termina en punta).
- **Dirección**: hacia fuera (+X en la izquierda) y arriba, abierta en embudo: a θ = 0° el filo está en
  (0,224; 1,424); el punto más ancho, x = 0,245 a y = 1,360; de perfil el filo ocupa z de −0,070 a 0,100 y sube hasta
  y = 1,432. La banda de dentro (blanca, ancho 0,030 en el despiece) queda tapada por la sisa: no se hace.
- **Ondas**: 9 lóbulos en el filo, amplitud 0,012 perpendicular a la superficie, fuerza 0 en la base y entera en el
  filo; **frunces**: 22 pliegues finos, alto 0,0015, en los 0,030 de la base, que se apagan.

### 4.5 Falda (partes 7 y 8)

- **Método**: rejilla `phi` × altura sobre la envolvente del pariente (NA = 112), de y = 1,140 al bajo, recortada con
  `tr.clip`; `TAB_Y` de 0,53 a 1,43. Entre y = 1,129 y 1,050 es un tubo cerrado; desde la punta (phi = ±90°,
  y = 1,050, aguda en ojiva con radio 0,004) se abren los dos costados enteros. Bajo y = 0,80 los paneles caen rectos.
- **Media anchura en x de cada panel** (borde exterior del ribete):

  | y | Delante | Detrás |
  | --- | --- | --- |
  | 1,050 | 0,127 (punta) | 0,127 (punta) |
  | 1,010 | 0,116 | 0,104 |
  | 0,970 | 0,110 | 0,097 |
  | 0,900 | 0,112 | 0,102 |
  | 0,800 | 0,117 | 0,112 |
  | 0,550 / 0,570 (bajo) | 0,122 | 0,115 |

- **Bajo**: curva de delante y de detrás de la tabla del apartado 1; esquinas vivas.
- **Grosor**: una cara en la parte cerrada con vuelta de 0,015 arriba; dos caras y canto (0,002) por debajo de
  y = 1,050.
- **Costuras**: laterales de y = 1,129 a 1,050 (ancho 0,0015, alto 0,0004); centrales de delante (y = 1,129 a 1,000)
  y de detrás (1,129 a 1,000), mismas medidas.

### 4.6 Cinta de arriba, ribetes y cordones (partes 9, 10 y 11)

- **Cinta de arriba**: tira plana barrida a y = 1,129–1,140, ancho 0,011, alto 0,0015 sobre la tela, canto visto,
  96 columnas, cerrada en anillo; delante pasa por debajo de los faldones.
- **Ribetes**: tira plana de 0,011 × 0,0012 que abraza el canto por fuera, por los bordes de las aberturas (de la
  punta a las esquinas, los dos paneles) y por los bajos; esquinas a inglete a 45° (detalle 5). Por dentro, 0,004.
- **Cordones**: cintas planas de 0,008 × 0,0015, barridas como curvas sobre la piel de la cadera. Se apoyan bajo el
  ribete. Puntos de anclaje, iguales en el borde de delante y en el de detrás, por lado: y = 1,013, 0,950, 0,862 y
  0,785. Seis diagonales: 1,013 ↔ 0,950, 0,950 ↔ 0,862 y 0,862 ↔ 0,785 en los dos sentidos; cada par cruza en
  phi = ±90°, a y = 0,985, 0,915 y 0,838. En cada cruce la de delante-arriba pasa por fuera (+0,0018). Un cordón
  horizontal en y = 0,785 de borde a borde. 18 secciones por cinta, 4 lados; la cara apoyada en la piel no se hace.

### 4.7 Mangas (partes 12 a 15)

Dos mangas simétricas, sueltas: entre la sisa y el puño se ve la piel del hombro y del brazo. Radios desde el eje
suave; ningún valor se alisa después.

- **Puño fruncido** (12): `cuff` del pariente, t = 0,50 a 0,66 (0,039), 72 × 9; 22 frunces de 0,0025; borde de arriba
  ondulado 0,003; radio visto ≈ 0,055; vuelta interior 0,010.
- **Globo** (13): barrido circular, 56 lados × 26 secciones, una cara (los dos extremos quedan tapados):

  | t | Fracción del largo (puño a cintura) | Radio |
  | --- | --- | --- |
  | 0,66 | 0,11 | 0,055 |
  | 0,80 | 0,21 | 0,060 |
  | 1,00 | 0,35 | 0,075 |
  | 1,22 | 0,50 | 0,090 |
  | 1,44 | 0,65 | 0,105 |
  | 1,56 | 0,74 | 0,107 |
  | 1,73 | 0,85 | 0,098 |
  | 1,85 | 0,93 | 0,080 |
  | 1,95 | 1,00 | 0,062 |

  Pliegues: 10 suaves (0,003) que nacen en el puño y se apagan en t = 1,00; 14 (0,004) que nacen en la cintura y
  suben hasta t = 1,73. El lado del costado se aplasta lo necesario para la holgura de 0,020.
- **Cintura fruncida** (t = 1,95): 14 frunces, alto 0,002; es la unión del globo con el volante negro, sin cinta vista.
- **Volante negro** (14): de t = 1,95 a 2,11 (0,039), radio 0,062 → 0,080, 14 ondas en el filo (amplitud 0,006);
  84 × 5, una cara con vuelta interior de 0,008.
- **Volante blanco** (15): nace bajo el negro en t = 2,06 (radio 0,070) y llega a t = 2,30, asomando 0,045; radio del
  filo 0,101, 12 ondas (amplitud 0,010, desfasadas media onda del negro); 84 × 5 por cara, dos caras y canto simple.
  El radio de cada volante es al menos piel + 0,008 (pulgar).

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| falda | (0, 0, 0) | falda y sus costuras | `#e5e4e7` |
| mangas | r (1, 0, 0) | puños fruncidos, globos, volantes negros | `#1f1f20` |
| volantes | g (0, 1, 0) | volantes de hombro y volantes blancos del puño | `#e8e7ea` |
| corpiño | b (0, 0, 1) | peto, espalda, cuello, vivos de sisa, costuras | `#222222` |
| ribetes | r+g (1, 1, 0) | cinta de arriba, ribetes de la falda, cordones | `#1a1919` |

Colores medidos en la lámina. La lámina no trae variantes.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**: peto, espalda, cuello, vivos, costuras, falda, ribetes y cordones, de la piel más cercana
  (`weights_and_shapes`; el cuello con la piel de cuello y hombros, sin cabeza); la falda bajo la entrepierna reparte
  la franja central con `Hips`. El volante de hombro toma en cada columna los pesos de su punto de la sisa. El puño
  fruncido, de la piel del brazo. Globo y volantes, por `t`: `LeftUpperArm` hasta 0,85, mezcla con `LeftLowerArm`
  hasta 1,15, `LeftLowerArm` hasta 1,90 y hasta 0,3 de `LeftHand` en t = 2,30 (y los derechos en la otra manga).
- **Formas**: mapa con `sud.nearest_skin(..., 8, máscara)`; tronco y piernas sin brazos ni pies; el volante de hombro
  usa las anclas de su base; globo y volantes, anillo de piel a la misma `t` (tope 1,95). Formas del pecho propias,
  con cuelgue, en el peto y la falda.

| Parte | Vértices | Triángulos |
| --- | --- | --- |
| Peto y espalda | 5 200 | 9 800 |
| Cuello | 1 300 | 2 400 |
| Vivos de sisa | 1 000 | 2 000 |
| Costuras (todas) | 700 | 1 000 |
| Volantes de hombro (dos) | 3 300 | 6 200 |
| Falda | 4 600 | 8 800 |
| Cinta y ribetes | 2 000 | 3 400 |
| Cordones | 1 100 | 1 800 |
| Puños fruncidos (dos) | 1 300 | 2 500 |
| Globos (dos) | 2 900 | 5 600 |
| Volantes negros (dos) | 1 300 | 2 400 |
| Volantes blancos (dos) | 1 800 | 3 300 |
| **Total** | **26 500 (máximo 28 000)** | **49 200** |

## 7. Fases de trabajo

1. **Medir el cuerpo**: puntos del apartado 1, envolvente, sisa y eje largo de cada brazo.
2. **Pieza principal**: peto y espalda (4.1) y falda (4.5).
3. **Partes secundarias**: cuello (4.2), puños, globos y volantes del puño (4.7).
4. **Volantes de hombro** (4.4).
5. **Detalles**: vivos y costuras (4.3), cinta, ribetes y cordones (4.6).
6. **Zonas**: marcar `COLOR_0` según el apartado 5.
7. **Pesos y formas**: apartado 6, `mapa.write_map` y formas del pecho propias.
8. **Pack**: `.glb`, `.glb.import`, `.mapa`, `pack.json` y filas de créditos, tamaño y `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: trama y brillo de las telas, sombras, maniquí, fondos y marcos. No hay logotipos.
- **No se ve**, con la medida más probable:
  - Cierre de la prenda: no se ve; sin cierre.
  - Interior de peto y falda: no se ve; mismo color por las dos caras.
  - Unión del volante con la sisa: no se ve la banda al vestirlo; nace 0,002 por dentro del vivo.
  - Panel de la falda bajo los faldones: no se ve; continuo.
  - Extremos de los cordones: no se ven; metidos 0,005 bajo el ribete.
  - Brazo y mano dentro de la manga: no se ven.
- **Lo que no cabe tal cual**:
  - Delante, el cuello de la lámina llega a y = 1,449 y chocaría con el mentón (1,443): las esquinas quedan en 1,434.
  - La manga de la lámina mide 0,690 (puño 0,038, globo 0,568, volante negro 0,039, volante blanco 0,046), colgando
    de un maniquí sin brazos a la vista; sobre el brazo real la cintura fruncida caería en t = 3,04, pasada la punta
    de los dedos (2,75). Se acorta solo el largo del globo (cintura en t = 1,95, la muñeca); radios, puño y volantes
    conservan sus medidas y la mano asoma.
  - El radio del puño de arriba en la lámina es 0,048; el brazo mide hasta 0,053: se usa 0,055.
- **Ambiguo en la lámina**:
  - Cordones: las vistas dan tres cruces por lado y el despiece dibuja cuatro lazadas; se siguen las vistas. El
    cordón horizontal se ve en las vistas 2 y 3, no en la 1, la 4 ni el despiece; va incluido.
  - Franja entre el bajo de la espalda (1,176) y la cinta de la falda: gris claro en las vistas 4 y 5, piel en la 2 y
    vacía en el despiece; es piel.
  - Largo de detrás: casi igual al de delante en la vista 5 y más corto en el despiece; se usa 0,566–0,570.
- Ante cualquier decisión visual no cubierta, Claude Code pregunta al usuario antes de decidir. Las decisiones técnicas
  puede tomarlas libremente.
