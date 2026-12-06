# Plano de modelado — Chaqueta corta negra brillante con forro rojo, cuello alto y capucha

> Chaqueta corta (por encima de la cintura) de tela negra brillante tipo charol, **abierta delante** con una cremallera
> en cada borde, **forro rojo** que asoma por el cuello, el bajo y los puños, **cuello alto abierto** con un ojal
> metálico en cada esquina, **capucha bajada** detrás del cuello, **mangas largas muy fruncidas** que se recogen en un
> puño con el forro vuelto, una cremallera corta en cada puño y **dos cintas negras** que cuelgan del bajo delante. Sale
> de la lámina `planos/Ficha técnica de chaqueta negra brillante.png` (cinco vistas, siete detalles, despiece, plano
> técnico, malla y paleta). Los assets parecidos ya aprobados son la **chaqueta cyberpunk**
> (`claude_chaqueta_cyber/generar_chaqueta_cyber.py`: corta, abierta delante, forro, capucha bajada con forro, mangas
> globo con puño, cremalleras en los bordes, cintas que cuelgan del bajo), que parte de la **chaqueta del traje rosa**
> (`claude_traje/generar_chaqueta.py`: piel copiada e hinchada, `sleeve_end`, `hood`), y el **bomber**
> (`claude_bomber/generar_bomber.py`: capa con grosor y forro de otro color, `collar` por rayos al cuello, `zipper`,
> `front_edges`). Se siguen las fases del apartado 7 en orden. La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código una chaqueta corta negra, abierta delante, con forro rojo, cuello alto, capucha bajada y mangas
fruncidas, en **una sola pieza** con cuatro zonas de color, que sigue a la piel con mapa del cuerpo.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_chaqueta_negra/generar_chaqueta_negra.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_chaqueta_negra/` (`chaqueta_negra.glb`, `chaqueta_negra.glb.import`, `chaqueta_negra.mapa`, `pack.json`) |
| Pieza | id `chaqueta_negra`, nombre «Chaqueta negra con forro rojo» |
| Ranura | `ropa_exterior`, `cubre: []` (como la chaqueta cyberpunk y el bomber: se pone encima de la ropa del tronco; sustituye al bolero, la sudadera u otra prenda exterior por ocupar la misma ranura) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`, con `.mapa` (receta de `guia_assets_con_mapa.md`, `own=()`) |
| Licencia | `CC0-1.0`, autor «GameMolde»; fila en `CREDITOS.md` y `godot/CREDITOS.txt`; tamaño en `CLAUDE_MAX_BYTES` de `probar_packs.gd` (PROVISIONAL) |

Herramientas que sirven (se importan, no se copian): `claude_traje/generar_chaqueta.py` (`build_shell`, `sleeve_end`,
`hood`, `arm_t`, `wrist_plane`), `claude_chaqueta_cyber/generar_chaqueta_cyber.py` (`edge_plane`, `zippers`,
`edge_line`, `hanging`, `front_straps`, `sleeve_frame`, `ribbon`), `claude_bomber/generar_bomber.py` (`layer`,
`collar`, `front_edges`, `zipper`, `line`), `claude_sudadera/generar_sudadera.py` (`sud.taubin`, `sud.nearest_skin`,
`sud.bone_weight`), `claude_bodysuits/generar_top_arnes.py` (`axis`, `torus`), `claude_armadura_modular/zonas.py`
(cortar la malla por la línea de una zona) y `herramientas/mapa.py` (`write_map`).

## 1. Ejes, puntos del cuerpo y medidas generales

- Metros; **Y arriba, el personaje mira a +Z, +X es su izquierda**. Simetría en x = 0, **salvo el cursor de la
  cremallera de delante** (en el borde de +X, como la imagen).
- El cuerpo de `cuerpo.glb` tiene los brazos en pose A (unos 48° bajo la horizontal): las medidas del brazo van **a lo
  largo de su eje**.
- **`t` del brazo**: 0 en `LeftUpperArm` (hombro), 1 en `LeftLowerArm` (codo). **`s` del antebrazo**: 0 en el codo,
  1 en `LeftHand` (muñeca), como `arm_t` de la chaqueta del traje. **Ángulo `a` alrededor del brazo**: 0 = fuera y
  arriba, ±180° = hacia el costado, positivo hacia delante.
- **Acimut `phi` alrededor del eje del tronco**: 0 = delante, 180° = detrás.

Puntos del cuerpo base (medidos en `cuerpo.glb` para el bolero; el generador los vuelve a medir, no los copia):

| Punto | Posición (x; y; z) |
| --- | --- |
| Articulación `Neck` | (0; 1,414; 0,005) |
| Articulación `Head` | (0; 1,515; 0,044) |
| Parte de abajo de la barbilla | y = 1,428 (z > 0,06) |
| Base del cuello delante | (0; 1,400; 0,070) |
| Base del cuello detrás | (0; 1,435; −0,030) |
| Acromion | x = 0,200; y = 1,360 |
| Articulación `LeftUpperArm` | (0,170; 1,320; 0,019) |
| Articulación `LeftLowerArm` (codo) | (0,331; 1,140; 0,020) |
| Articulación `LeftHand` (muñeca) | la mide el generador (antebrazo ≈ 0,24 de largo) |
| Media anchura del tronco | y = 1,34: 0,132; y = 1,28: 0,157; y = 1,20: 0,146 |
| Alto del cuerpo base | 1,659 |

Medidas generales de la chaqueta:

| Medida | Valor |
| --- | --- |
| Bajo de la tela negra detrás | recto en y = 1,070 |
| Bajo de la tela negra delante | y = 1,085 en el borde de la abertura, bajando en línea suave a 1,070 en el costado (phi = 90°) |
| Forro rojo que asoma bajo el bajo | 0,012 por debajo del bajo negro, en todo el contorno |
| Abertura delante (media anchura de cada borde a x = 0) | y = 1,40: 0,030; y = 1,25: 0,038; y = 1,085: 0,045 |
| Grosor de la tela (negra + forro) | 0,003 |
| Cuello alto | 0,060 delante, 0,075 detrás, abierto delante |
| Capucha bajada | cae hasta y = 1,250 en el centro de la espalda |
| Manga | hasta la muñeca (s = 1,00); puño de s = 0,80 a 1,00 |
| Cintas de delante | cuelgan 0,100 bajo el bajo negro |

Holguras (hueco de la cara de dentro a la piel):

| Zona | Holgura |
| --- | --- |
| Tronco delante, costado y espalda | 0,022 (alisada: no marca el pecho ni la columna) |
| Hombro (caído, la costura baja al brazo) | 0,026 |
| Brazo, lado de fuera (a = 0 ± 90°) | t = 0,3: 0,035; codo: 0,045; s = 0,5: 0,055 (ver 4.2) |
| Brazo, lado del costado (a = ±180°) | 0,015; nunca a menos de 0,015 de la piel del tronco en la pose A |
| Puño | 0,010 a la piel de la muñeca |
| Cuello alto | 0,012 a la piel del cuello en la base; abre hacia fuera hasta 0,035 arriba; **≥ 0,010 a la piel de la cabeza** |
| Capucha | ≥ 0,012 a la tela de la espalda y los hombros |

## 2. Lectura de la referencia

| Panel | Para qué sirve |
| --- | --- |
| Vista de frente | Abertura estrecha casi recta; cremallera en cada borde; cursor abajo en el borde de +X; cuello alto rojo por dentro; forro rojo bajo el bajo y en los puños; cintas que cuelgan bajo cada delantero |
| Vista 3/4 | Cuello alto abierto y separado de la barbilla; capucha detrás; un bolsillo de ribete en diagonal bajo el delantero; largo de las cintas |
| Vista lateral | Hombro caído; mangas anchas fruncidas del codo a la muñeca; cremallera corta con tirador en el puño, del lado de atrás |
| Vista de espalda | Capucha bajada que cubre la parte alta de la espalda con el forro rojo en su borde; cremallera vertical en el centro de la espalda, de la capucha al bajo; bajo recto con el forro asomando |
| Vista 3/4 de espalda | Volumen de la capucha; puño con tirador |
| Detalle del cuello | Cuello alto abierto, forro rojo, cremalleras que suben hasta el borde, ojal metálico en cada esquina de arriba |
| Detalle de la cremallera | Dientes y cursor con tirador rectangular |
| Detalle de la esquina | Ojal redondo con reborde; ribete negro en el canto del cuello |
| Detalle del puño | Fruncido del antebrazo; puño liso; forro rojo vuelto en la boca |
| Detalle del bajo | Cinta negra tejida cosida bajo el bajo, forro rojo asomando |
| Detalles de tela (negra, roja) | Brillo y caída del charol y del forro: **no se modela** |
| Despiece | Capucha, cuerpo sin mangas con cremallera, dos mangas, dos cintas: confirma que son **dos** cintas |
| Plano técnico y malla | Líneas limpias: costura del centro de la espalda, bajo recto, volumen de las mangas |
| Paleta | Negro, rojo oscuro, plata, negro tejido |

**Estilo**: prenda urbana oversize de líneas redondeadas, con mucho volumen en las mangas y pliegues marcados solo en
ellas; el brillo es del material (para más adelante), no de la forma. Encaja con el estilo anime del programa sin
detalle de tejido.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona de color | Rígida o sigue a la piel |
| --- | --- | --- | --- | --- |
| 1 | cuerpo de la chaqueta | Espalda, hombros y dos delanteros, abierto delante, con grosor | negro | Sigue a la piel |
| 2 | mangas | Mangas largas anchas que nacen del cuerpo (misma malla), fruncidas del codo a la muñeca | negro | Sigue a la piel |
| 3 | forro | Cara de dentro del cuerpo y de las mangas donde se ve, con el reborde que asoma bajo el bajo | rojo | Sigue a la piel |
| 4 | puños | Banda lisa en la muñeca con el forro vuelto en la boca | negro (banda), rojo (vuelta) | Sigue a la piel |
| 5 | cuello alto | Banda alta abierta delante, negra por fuera y roja por dentro, con ribete negro en el canto | negro, rojo | Sigue a la piel |
| 6 | capucha | Capucha bajada sobre la espalda, negra por fuera, forro rojo en la boca | negro, rojo | Sigue a la piel |
| 7 | cremalleras de delante | Tira de dientes en cada borde de la abertura, del canto del cuello al bajo | metal | Sigue a la piel |
| 8 | cursor de delante | Cursor con tirador rectangular abajo en el borde de +X | metal | Rígido (un juego de anclas) |
| 9 | cremallera de la espalda | Tira de dientes vertical en el centro de la espalda, de la capucha al bajo | metal | Sigue a la piel |
| 10 | cremalleras de los puños | Tira de dientes corta del lado de atrás de cada puño, con cursor y tirador | metal | Sigue a la piel (tira); rígido (cursor) |
| 11 | ojales del cuello | Anillo metálico con reborde en cada esquina de arriba del cuello | metal | Rígidos (un juego de anclas cada uno) |
| 12 | bolsillos | Ribete en diagonal con cremallera estrecha bajo cada delantero | negro (ribete), metal (dientes) | Sigue a la piel |
| 13 | cintas | Dos cintas negras planas que cuelgan del bajo delante | cintas | Rígidas (cada una, un juego de anclas del bajo) |

## 4. Especificación de cada parte

### 4.1 Cuerpo de la chaqueta (parte 1)

- **Método**: piel copiada, recortada e hinchada, como `build_shell` de la chaqueta del traje y de la cyberpunk.
  1. Región: la piel del tronco de y = 1,05 a la base del cuello y la de los brazos hasta la muñeca (`select_region`;
     las mangas siguen en el 4.2).
  2. Hinchar con la holgura del 1 (tronco 0,022; hombro 0,026; cuello 0,012 en el escote) y alisar con `sud.taubin`
     20 pasadas: la tela no marca el pecho, la columna ni los omóplatos.
  3. Abertura delante: quitar donde \|x\| es menor que la media anchura de la tabla del 1 (interpolada en y), solo para
     phi < 90°. Bajo: cortar por la línea del 1 (detrás y = 1,070; delante 1,085 en el borde). El escote, por el plano
     de la base del cuello y = 1,425 − 0,35·z (pasa por la base delante y detrás de la tabla del 1).
  4. Bordes de la abertura y del bajo alisados sobre su plano (`edge_plane` de la cyberpunk): un solo borde continuo
     del escote al bajo de cada lado.
  5. Bajo abombado: en y = 1,07–1,12 la tela se mete 0,006 hacia la piel (la imagen enseña el bajo algo recogido sobre
     el forro), sin bajar de 0,014 de holgura.
  6. Grosor 0,003 hacia dentro con canto en todos los bordes libres. La cara de dentro es el forro (4.3).
- **Altura sobre la superficie de debajo**: la piel (o la prenda del tronco): 0,022.

### 4.2 Mangas (parte 2)

- **Método**: la misma malla del 4.1 (la manga sale de la piel del brazo, sin costura en la sisa), desplazada desde el
  eje del brazo como las mangas globo de la cyberpunk (`OFF_FORE`, `sleeve_end`).
- Holgura del lado de fuera (a = 0), medida sobre la piel:

| Tramo | Holgura |
| --- | --- |
| t = 0,00 (hombro caído) | 0,026 |
| t = 0,30 | 0,035 |
| t = 0,70 | 0,040 |
| t = 1,00 (codo) | 0,045 |
| s = 0,30 | 0,052 |
| s = 0,55 | 0,055 (lo más ancho, en globo) |
| s = 0,72 | 0,040 |
| s = 0,80 | 0,012 (se mete bajo el puño) |

- **Reparto fuera–costado**: la holgura se multiplica por 1,0 en a = 0; 0,85 en a = ±90°; 0,35 en a = ±180°. Si algún
  punto queda a menos de 0,015 de la piel del tronco en la pose A, se recorta a ese mínimo (como el bolero).
- **Fruncido** (la imagen lo marca mucho): pliegues en anillo alrededor de la manga, ondas radiales a lo largo del eje.
  - t = 0,55 a s = 0,78: 11 pliegues; amplitud 0,006 en el brazo, 0,010 en el antebrazo y 0,012 en s = 0,40–0,70.
  - Cada pliegue se inclina ±12° respecto al plano perpendicular al eje, alternando, y su fase varía ±0,15 vueltas
    alrededor del brazo con 3 ondas (los pliegues no son anillos perfectos, como la imagen).
  - En el costado (a = ±180°) la amplitud baja a la mitad.
- Rejilla: 48 divisiones alrededor del brazo y una fila cada 0,006 a lo largo, de t = 0,55 a s = 0,80; el resto, la
  rejilla de la piel refinada a 0,010 entre vértices.
- **Cara de dentro**: solo se ve por la boca del puño (4.4); el resto no se ve: el grosor del 4.1 basta.

### 4.3 Forro (parte 3)

- **Forma**: la cara de dentro de la capa con grosor del 4.1, en su propia zona (roja). No es otra capa: el grosor de
  0,003 da la cara de fuera negra y la de dentro roja; el canto de los bordes es negro.
- **Dónde se hace la cara de dentro**: en el tronco entero (se ve por la abertura y por el bajo) y en las mangas solo
  de s = 0,90 a 1,00 (boca del puño). En el resto de las mangas no se hace.
- **Reborde que asoma bajo el bajo**: tira barrida por la línea del bajo, por dentro de la tela negra: alto 0,016
  (0,004 tapados por la tela + 0,012 que asoman), grosor 0,0025, a 0,002 por dentro de la cara de dentro del 4.1;
  canto de abajo redondeado (radio 0,0012). Va de borde a borde de la abertura, alrededor de toda la cintura. Su cara
  de dentro se ve poco (desde abajo): se hace con el grosor, misma zona.
- **Altura sobre la superficie de debajo**: la de la cara de dentro del 4.1 (0,022 a la piel).

### 4.4 Puños (parte 4)

- **Forma**: banda lisa alrededor de la muñeca, sin pliegues, cantos redondeados; en la boca, el forro rojo vuelto
  hacia fuera forma un rodete.
- **Medidas**: de s = 0,80 a s = 1,00 (≈ 0,048 de ancho); radio interior = piel de la muñeca + 0,010; grosor 0,004;
  cantos con radio 0,002. **Rodete rojo**: medio tubo de radio 0,004 en el borde de la boca (s = 1,00), que sobresale
  0,005 del canto de la banda hacia la mano.
- **Método**: barrido de un perfil rectangular redondeado por el anillo de la piel a cada `s`, con la distancia medida
  por rayos desde el eje del antebrazo (`sleeve_frame` de la cyberpunk); el rodete, un tubo barrido por el anillo del
  borde, cortado por su línea de zona (`zonas.py`). 40 divisiones alrededor, 6 a lo ancho.
- **Altura sobre la superficie de debajo**: 0,002 sobre la manga en s = 0,80–0,84 (la tapa); sobre la piel en el resto.
- **Cara de dentro**: la de la banda se ve por la boca: se hace en rojo hasta 0,012 hacia dentro; el resto, no.

### 4.5 Cuello alto (parte 5)

- **Forma**: banda que nace del escote y sube abriéndose hacia fuera (embudo), **abierta delante** como la imagen
  (las cremalleras suben hasta su canto), con forro rojo por dentro y un ribete negro en el canto de arriba.
- **Medidas**: base = la línea del escote del 4.1. Alto 0,060 en el borde delantero y 0,075 detrás, con el canto en
  curva suave. Abertura delante: cada borde, a 0,032 de x = 0 en la base y a 0,055 arriba (las esquinas se separan de
  la barbilla). Hueco a la piel del cuello: 0,012 en la base, crece a 0,035 arriba. Grosor 0,003.
- **Lo que no cabe**: un cuello de 6 cm pegado delante chocaría con la barbilla (y = 1,428). Al abrir delante y salir
  hacia fuera, la esquina queda a ≥ 0,010 de la cabeza; donde no, el canto baja hasta dejar 0,010 (como el cuello del
  bodysuit dorado). Con la cabeza girada al máximo el canto puede rozar la mandíbula; sin físicas no se evita.
- **Método**: rayos desde el eje del cuello (de `Neck` a `Head`) a la piel, como `collar` del bomber, en 64
  direcciones (sin las que caen en la abertura) y 10 filas de alto; sumar el hueco de cada fila; alisar alrededor
  (3 pasadas). Grosor hacia dentro: cara de fuera negra, cara de dentro roja. **Ribete**: medio tubo de radio 0,0015
  en el canto de arriba y en los dos bordes delanteros del cuello (zona negro), que une las dos caras: el corte de color
  queda en el ribete, nítido.
- **Cara de dentro**: se ve (roja): se hace.
- **Unión con el cuerpo**: la base se suelda al borde del escote del 4.1 (mismos vértices), sin escalón.

### 4.6 Capucha (parte 6)

- **Forma**: capucha bajada, apoyada sobre la parte alta de la espalda, por detrás del cuello alto; la boca mira hacia
  arriba y atrás y enseña el forro rojo en su borde.
- **Medidas**: nace del escote detrás del cuello alto, de phi = 55° a 305° (pasa por detrás). Ancho 0,300 entre sus
  costados a la altura de los hombros; cae hasta y = 1,250 en el centro de la espalda; se separa 0,045 de la tela de la
  espalda en su parte más abombada (y = 1,32). Grosor 0,007 (tela + forro, con volumen).
- **Método**: el de `hood` de la chaqueta del traje y de la cyberpunk (`HOOD_DROP`, `HOOD_THICK`): rejilla de 64 × 15
  sobre la espalda, del arco del escote hacia abajo, con el volumen dado por un perfil abombado; la boca es el borde de
  arriba de la rejilla, enrollado hacia fuera 0,012 para enseñar el forro. Cara de fuera negra; la franja enrollada,
  roja (cortada por su línea, `zonas.py`). Costura central de la capucha: la cremallera de la espalda (4.9) empieza en
  su punto más bajo.
- **Altura sobre la superficie de debajo**: ≥ 0,012 sobre la tela de la espalda y los hombros; ≥ 0,008 sobre la cara
  de fuera del cuello alto (va detrás de él, sin tocarlo).
- **Cara de dentro**: la de debajo de la capucha, pegada a la espalda, no se ve: no se hace (solo la franja del borde).

### 4.7 Cremalleras de delante y cursor (partes 7 y 8)

- **Tira de dientes**: en cada borde de la abertura, del canto del cuello (y ≈ 1,46) al bajo (y = 1,085). Ancho 0,006,
  alto 0,0018, a 0,0005 sobre la cara de fuera, pegada al borde (asoma 0,001 del canto). Dientes: ondas en el perfil
  cada 0,004 (la tira hace dientes con la geometría, no con color). Método: `zippers` de la cyberpunk / `zipper` del
  bomber (tira barrida sobre la superficie, siguiendo el borde alisado).
- **Cursor** (borde de +X, abajo): cuerpo de 0,010 × 0,014 × 0,005 con aristas redondeadas, en y = 1,098; tirador
  rectangular colgante de 0,012 × 0,032 × 0,002 con un agujero rectangular de 0,005 × 0,010 arriba (hecho como marco
  barrido) y canto redondeado, unido al cursor por un eje de radio 0,0012. Cuelga 0,020 bajo el bajo.
- **Cara de dentro**: la del cursor y la de la tira que tocan la tela, no se hacen.

### 4.8 Ojales del cuello (parte 11)

- **Forma**: anillo con reborde (detalle de la esquina).
- **Medidas**: radio exterior 0,0045, interior 0,002, alto 0,0012; el agujero se ve rojo (asoma el forro).
- **Posición**: en la cara de fuera del cuello, a 0,012 del canto de arriba y a 0,012 del borde delantero, en cada
  lado.
- **Método**: torno (perfil del reborde girado 24 pasos), apoyado sobre la superficie con su normal.
- **Cara de dentro**: no se ve: no se hace la base.

### 4.9 Cremallera de la espalda (parte 9)

- Tira de dientes vertical en x = 0, de la punta de abajo de la capucha (y ≈ 1,250) al bajo (y = 1,070), como la de
  delante (ancho 0,006, alto 0,0018, dientes cada 0,004), barrida sobre la tela ya alisada con rayos (que no se hunda).
  Sin cursor (la imagen no lo enseña).

### 4.10 Cremalleras de los puños (parte 10)

- Tira de dientes de ancho 0,004 y alto 0,0015, en a = −150° (lado de atrás y algo hacia fuera, como la vista lateral),
  de s = 0,72 hasta el borde de la boca, sobre la manga y el puño. Cursor de 0,006 × 0,010 × 0,004 en s = 0,98 con
  tirador colgante de 0,007 × 0,020 × 0,0015 que sobresale 0,012 de la boca. El tirador cae a lo largo del brazo (no
  se mueve).

### 4.11 Bolsillos (parte 12)

- **Forma**: ribete fino en diagonal con una cremallera estrecha, en cada delantero (vista 3/4).
- **Medidas**: largo 0,075; de (\|x\| = 0,075; y = 1,155) arriba y por dentro a (\|x\| = 0,125; y = 1,105) abajo y por
  fuera. Ribete: dos labios de 0,004 de ancho y 0,0015 de alto (zona negro) con la tira de dientes de 0,003 entre
  ellos (zona metal). Sin cursor.
- **Método**: tiras finas barridas sobre la superficie del 4.1 (`line` del bomber).
- **Cara de dentro**: no se ve.

### 4.12 Cintas (parte 13)

- **Forma**: cinta plana tejida que cuelga recta bajo cada delantero (despiece: dos cintas).
- **Medidas**: ancho 0,024, grosor 0,002, largo total 0,118 (0,018 cosidos por dentro del bajo + 0,100 colgando).
  Remate de abajo recto con cantos redondeados (radio 0,001).
- **Posición**: centro en \|x\| = 0,080, pegada por dentro al forro del bajo delante; cuelga vertical, a 0,003 delante
  de la piel o de la ropa de debajo en todo su largo (si la cadera la empujaría, se separa ese hueco).
- **Método**: `hanging` / `front_straps` de la cyberpunk (cinta barrida por una línea vertical, 2 × 12 divisiones).
- **Cara de dentro**: la cara de detrás se ve al girar: se hace (es una cinta con grosor).

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| negro | (0, 0, 0) | cuerpo, mangas, banda de los puños, cara de fuera del cuello y de la capucha, ribete del cuello, labios de los bolsillos, cantos | `#141414` |
| rojo | r (1, 0, 0) | forro (cara de dentro y reborde del bajo), cara de dentro del cuello, borde enrollado de la capucha, rodete y cara de dentro de los puños | `#7E1420` |
| metal | g (0, 1, 0) | cremalleras de delante, de la espalda, de los puños y de los bolsillos, cursores, tiradores, ojales | `#B4B6BA` |
| cintas | b (0, 0, 1) | las dos cintas | `#1C1C1C` |

La imagen trae un único juego de colores (paleta: negro, rojo oscuro, plata, negro tejido): no hay tabla de variantes.
Las cintas van en zona aparte para poder cambiarles el color; hoy tienen casi el mismo negro que la tela.

## 6. Seguir al cuerpo y presupuesto

**Pesos y formas**

- Cuerpo, mangas, forro, puños, cuello, capucha, cremalleras (tiras) y bolsillos: anclas de la piel con
  `sud.nearest_skin(puntos, 8, máscara)` (máscara: tronco y cuello para el cuerpo, el cuello y la capucha; brazo del
  lado para la manga y el puño) y pesos de la piel cercana (máximo 4 influencias, suman 1). Formas con el **mapa del
  cuerpo** (`write_map`, `own=()`), con la altura sobre la piel de cada vértice, para que las mangas en globo no crezcan
  con las formas del brazo más de lo debido.
- **Hombro y axila**: difuminar los pesos sobre la malla (media con los vecinos, 15 pasadas, luego volver a 4
  influencias) solo en el hombro caído y la axila (`UpperChest`, `LeftShoulder`/`RightShoulder`,
  `LeftUpperArm`/`RightUpperArm`), como el bolero.
- **Codo**: la manga fruncida del codo (t = 0,85 a s = 0,15) mezcla `UpperArm`/`LowerArm` con los pesos de la piel,
  difuminados 8 pasadas, para que los pliegues no se rasguen al doblar.
- **Capucha**: los pesos de la piel de la espalda alta bajo ella (`UpperChest`, `Chest`), difuminados 10 pasadas; no
  sigue a `Neck` ni a `Head`.
- **Rígidos** (cada uno toma **un solo juego** de pesos y anclas, el del punto de la superficie bajo su centro): cursor
  de delante y su tirador (punto del bajo en el borde de +X), cursores y tiradores de los puños (punto de la boca del
  puño), ojales (su punto del cuello), cada cinta (su punto del bajo). Se mueven como un bloque y no se deforman.

**Presupuesto orientativo**

| Parte | Triángulos | Vértices |
| --- | --- | --- |
| Cuerpo con grosor (negro y forro) | 10 000 | 5 200 |
| Mangas (las dos, con fruncido) | 14 000 | 7 200 |
| Reborde del forro | 800 | 420 |
| Puños con rodete (los dos) | 2 400 | 1 300 |
| Cuello alto con ribete | 2 600 | 1 400 |
| Capucha | 3 000 | 1 600 |
| Cremalleras (delante, espalda, puños, bolsillos) | 3 600 | 2 000 |
| Cursores y tiradores | 1 200 | 700 |
| Ojales | 200 | 120 |
| Labios de los bolsillos | 400 | 240 |
| Cintas | 200 | 120 |
| **Total** | **≈ 38 400** | **≈ 20 300** |

Con mapa del cuerpo el `.glb` no lleva formas: se espera de 2 a 4 MB más el `.mapa` (la cyberpunk, sin mapa, pesaba
8,4 MB con 257 formas). Rejilla gruesa en el tronco y la capucha; detalle solo en el fruncido de las mangas; sin caras
ocultas (sin cara de dentro en las mangas salvo la boca, ni bajo la capucha, ni bajo los herrajes).

## 7. Fases de trabajo

1. **Medir el cuerpo**: articulaciones de la tabla del 1 (y `LeftHand`), eje de cada brazo y antebrazo, radio de la
   piel por `t`, `s` y `a`, distancia brazo–tronco en la pose A, eje y radio del cuello por altura, piel de la barbilla
   y la mandíbula cerca del cuello.
2. **Cuerpo**: región de la piel, holgura, alisado, abertura, escote y bajo, bordes alisados, bajo recogido, grosor.
3. **Mangas**: holgura por tramos y reparto por `a`, recorte al mínimo de 0,015 al tronco, fruncido.
4. **Forro**: zona roja en la cara de dentro (tronco y boca de los puños), reborde bajo el bajo.
5. **Cuello alto y capucha**: banda por rayos abierta delante, ribete, unión con el escote; capucha bajada con la boca
   enrollada.
6. **Puños**: banda, rodete rojo, cara de dentro de la boca.
7. **Cremalleras y herrajes**: tiras de delante, de la espalda, de los puños y de los bolsillos; cursores y tiradores;
   ojales; labios de los bolsillos.
8. **Cintas**.
9. **Zonas**: `COLOR_0` de la tabla del 5; bordes nítidos (cada zona es su propia geometría o se corta por su línea).
10. **Pesos y formas**: anclas de la piel, difuminado en hombro, axila, codo y capucha, rígidos con un solo juego de
    anclas, mapa del cuerpo.
11. **Pack**: `chaqueta_negra.glb` con su `.import` y `.mapa`, `pack.json` (ranura `ropa_exterior`, `cubre: []`,
    `sigue_al_cuerpo: true`, licencia `CC0-1.0`), créditos y tamaño en `probar_packs.gd`; fila en la tabla de
    `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: el brillo de charol y los reflejos de la tela negra, el satinado del forro y el brillo metálico de
  las cremalleras (para más adelante, cuando haya materiales); la textura tejida de las cintas; sombras, fondos, marcos
  de los paneles, el despiece, el dibujo de línea del plano técnico ni la malla de la vista de malla.
- **Convivencia con el bolero** (`assets_3d_codex/planos/fichas/hombreras.md`): los dos van en `ropa_exterior`, así que se sustituyen
  (no se llevan a la vez). Es lo que conviene: las mangas de los dos ocupan el mismo sitio.
- **Pelo**: la capucha bajada y el cuello alto no quitan el peinado (`cubre: []`, como la cyberpunk); el pelo largo
  puede atravesar la capucha. Sin físicas no se evita del todo.
- **Deducido porque no se ve**: la forma del bajo en el costado (línea suave entre delante y detrás); el interior de la
  capucha (no se hace); el largo exacto de la cremallera de los puños; el remate de abajo de las cintas.
- **Lo que no cabe**: un cuello alto pegado de 6 cm chocaría con la barbilla: se abre delante y hacia fuera (4.5).
  Unas mangas igual de anchas por todos los lados entrarían en el costado en la pose A: el lado del costado lleva solo
  0,015.
- Sin logotipos ni marcas en la imagen: nada que sustituir.

**Decidido por defecto (a revisar por el usuario)**

1. **Lo rojo entre los bordes abiertos** (vista de frente) es el forro de la espalda visto por dentro en la ilustración;
   en el juego ahí está el tronco del personaje, así que **no se hace una prenda interior roja**.
2. **Dos cintas**, solo delante (lo dice el despiece); las que se ven en la vista de espalda se toman como las de
   delante vistas por debajo del bajo.
3. **Capucha bajada y fija** (la imagen no la enseña puesta); sin cordones.
4. **Cremallera de la espalda** como tira de dientes metálica sin cursor (la vista de espalda la enseña así; el plano
   técnico solo dibuja una costura).
5. **Bolsillos de ribete** en los dos delanteros, simétricos, aunque solo se ve uno en la vista 3/4.
6. **Forro que asoma 1,2 cm bajo el bajo** en todo el contorno (vistas de frente y de espalda) y **rodete rojo** en la
   boca de los puños (detalle del puño).
7. **Cursor de delante en el borde de +X** (izquierda del personaje), abajo, como la vista de frente; la cremallera
   queda abierta.
8. **Fruncido**: 11 pliegues en anillo del brazo a la muñeca, más hondos en el antebrazo (la imagen enseña de 8 a 12).
9. **Colores de referencia**: negro `#141414`, rojo `#7E1420`, metal `#B4B6BA`, cintas `#1C1C1C` (sacados de la
   paleta).
10. **Largo**: bajo a y = 1,070–1,085 (como la cyberpunk) y mangas hasta la muñeca, sin tapar la mano.

- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes
  de decidir. Las decisiones técnicas puede tomarlas libremente.
