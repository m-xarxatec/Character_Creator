# Plano de modelado — Coraza femenina de acero con gorjal remachado y faldas de láminas

> Coraza de acero que cubre el tronco del cuello a la cadera: un **gorjal** alto (collar de pie) con una fila de
> remaches, un **peto con copas** marcadas y una arista central, un **espaldar** liso con costura central, una **placa
> lateral** remachada en cada costado bajo la sisa, **tres láminas** que se solapan como tejas sobre el vientre (con
> quilla central y bajo en V) y una **banda baja** en la espalda. Encima, cuero marrón cosido: un **tirante** sobre cada
> hombro y, en cada costado, una **correa horizontal** con una **lengüeta** que cuelga por debajo del bajo. Sale de
> `planos/Tablero de referencia de armadura femenina 3D.png` (seis vistas de giro, siete detalles, despiece, alambre y
> vistas en gris). **No lleva hombreras**: los hombros quedan libres (sisas grandes) y solo los cruza el tirante de
> cuero. Assets parecidos ya aprobados: la **coraza medieval** (`claude_coraza/`: peto y espaldar en una, sisas a
> ≥ 2,5 cm del brazo, correas de cuero en los costados, ranura `ropa_exterior`), el **peto de la armadura modular**
> (`claude_armadura_modular/generar_acero.py`: piel del pecho copiada, separada y alisada, con grosor; cordón en el
> borde) y la **armadura de hombros** (`claude_armadura_hombro/`: gola rígida con `UpperChest`, placas rígidas que se
> solapan, remaches y mapa del cuerpo). Se siguen las fases del apartado 7 en orden. La revisión visual la hace el
> usuario en el programa.

## 0. Objetivo y entregables

Generar por código una coraza femenina simétrica (gorjal, peto con copas, espaldar, placas laterales, tres láminas
delante y banda baja detrás, con cuero cosido) que se lleva encima de una prenda fina del tronco, en una sola pieza con
cinco zonas de color.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_armadura_femenina/generar_armadura_femenina.py` (`~/.venvs/gamemolde_assets/bin/python`, numpy + scipy) |
| Pack | `godot/packs/claude_armaduras_femeninas/` (`armadura_femenina.glb`, `armadura_femenina.glb.import`, `armadura_femenina.mapa`, `pack.json`) |
| Pieza | id `armadura_femenina`, nombre «Coraza femenina de acero» |
| Ranura | `ropa_exterior`, `cubre: []` (como la coraza medieval: sustituye a sudadera, chaquetas y coraza; pregunta 1 del apartado 8) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`; chapa con pesos de la piel del tronco, placas sueltas rígidas por hueso; formas con mapa del cuerpo (`guia_assets_con_mapa.md`) |
| Licencia | `CC0-1.0`, autor «GameMolde»; fila en `CREDITOS.md` y `godot/CREDITOS.txt`; tamaño en `CLAUDE_MAX_BYTES` de `probar_packs.gd` (PROVISIONAL) |

Herramientas que sirven (se importan, no se copian): `claude_bodysuits/cortes.py` (`sud`, `tr`, `bk`, `P0`;
`sud.nearest_skin`, `sud.taubin`, `bk.push_out`), `claude_bodysuits/generar_top_arnes.py` (`phi_of`: grados alrededor
del eje del tronco), `claude_armadura_modular/generar_acero.py` (`peto`: piel copiada, separada, alisada y con grosor),
`claude_armadura_modular/zonas.py` (cortar la malla por la línea de un borde), `claude_coraza/generar_coraza.py` (sisas
automáticas a distancia del brazo, bajo en pico, correas de los costados), `claude_armadura_hombro/generar_armadura_hombro.py`
(gola rígida, solapes en escalón de 0,004, remaches, escritura con mapa), `claude_casco_medieval/generar_casco_medieval.py`
(`patch`: parche con grosor y borde ajustado al contorno), `claude_botas_medievales/generar_botas.py` (`grid_slab`,
`rivet`), `claude_traje/generar_traje.py` (`sweep` para tubos y tiras) y `herramientas/mapa.py` (`write_map`).

## 1. Ejes, puntos del cuerpo y medidas generales

- Metros; **Y arriba, el personaje mira a +Z, +X es su izquierda**. **Simétrica en x = 0**: se construye el lado
  izquierdo (+x) y el derecho es su espejo (x → −x, huesos `Left*` → `Right*`).
- **Eje del tronco**: recta vertical x = 0, z = 0,035 (la de la coraza medieval). **`φ`**: ángulo alrededor de ese
  eje, 0° = delante (+z), +90° = costado izquierdo (+x), 180° = espalda. Las bandas y cortes se dan en `φ` y en `y`.
- **Altura sobre la piel `h`**: distancia de la cara de dentro del acero a la piel, medida por la normal de la piel.
- El gorjal se mide respecto a la articulación `Neck`; todo lo demás, en coordenadas del mundo con la piel del cuerpo
  base. El generador vuelve a medir cada punto sobre el cuerpo; no copia los números.

Puntos del cuerpo base (medidos en `cuerpo.glb`; tronco sin brazos):

| Punto | Valor |
| --- | --- |
| Articulación `Neck` | (0; 1,414; 0,005) |
| Base del cuello delante / detrás | (0; 1,400; 0,070) / (0; 1,435; −0,030) |
| Media anchura del cuello | 0,053 en y = 1,44 |
| Parte de abajo de la barbilla | y = 1,428 |
| Línea del hombro (lo más alto de la piel) | y = 1,394 en x = 0,10; 1,372 en x = 0,16 |
| Cima del pecho (cuerpo base, neutro) | (±0,070; 1,209; 0,152); a x = 0 en esa altura, z = 0,137 |
| Media anchura del tronco | y = 1,20: 0,146; y = 1,10: 0,128; cintura y = 1,05–1,075: 0,124; y = 1,00: 0,136; y = 0,975: 0,141 |
| Fondo del tronco delante (x = 0) | y = 1,10: z = 0,139; y = 1,00: z = 0,136 |
| Espalda (z mínima) | y = 1,30: −0,074; y = 1,10: −0,019 (zona lumbar); y = 1,00: −0,046 |

Medidas generales:

| Medida | Valor |
| --- | --- |
| Alto total | de y = 0,975 (punta de la lámina 3) a y = 1,465 (borde alto del gorjal detrás) |
| Ancho total | 0,325 (x = ±0,1625, sobre la placa lateral a y = 1,20) |
| Grosor del acero | 0,0025 (peto, espaldar, láminas, banda); 0,003 el gorjal |
| Grosor del cuero | 0,004 tirantes; 0,0035 correas y lengüetas |
| Paso entre capas que se solapan | 0,004 (como la armadura de hombros) |

### Holguras (cara de dentro del acero a la piel)

| Zona | Holgura | Qué cabe debajo |
| --- | --- | --- |
| Peto y espaldar (pecho, costados, espalda alta) | `h` = 0,012 | Una prenda del tronco de hasta 0,008 (maillots, tops, bodysuits) |
| Copas | `h` = 0,012 + el abombado de la copa (4.2) | Igual |
| Bajo el pecho y cintura (y = 1,04–1,14) | `h` = 0,014 en el borde de arriba de cada lámina → 0,018 en su bajo | Igual; el escalón entre láminas |
| Cadera (lámina 3 y banda baja) | `h` = 0,018 → 0,022 en el bajo | La cinturilla de un pantalón o de unos shorts |
| Gorjal | 0,016 a la piel del cuello (cara de dentro) | Un cuello alto de hasta 0,010 |
| Sisa | el borde a ≥ 0,025 del brazo en reposo (regla de la coraza medieval) | El brazo en pose A y hasta la pose T |
| Tirantes de cuero | 0,0005 sobre la cara de fuera del acero | — |

## 2. Lectura de la referencia

| Panel de la imagen | Para qué sirve |
| --- | --- |
| Fila 1: frente y tres cuartos | Silueta: gorjal alto, copas grandes y redondas con arista entre ellas, tres láminas en V bajo el pecho, tirantes de cuero sobre los hombros, correa y lengüeta en cada costado |
| Fila 1: perfiles | Sisa ovalada grande con borde enrollado; placa lateral bajo la sisa con remaches; la correa horizontal y la lengüeta que cuelga forman una T; el bajo sube algo hacia la espalda |
| Fila 1: espalda | Espaldar liso con costura central del gorjal al bajo; banda baja separada por una línea; tirantes que bajan hasta la espalda alta; correas que llegan al espaldar |
| Detalle 1 | Gorjal: collar de pie, borde de arriba enrollado, fila de remaches de cúpula cerca del borde, pliegue suave en el centro de delante |
| Detalle 2 | Remaches de cúpula sobre el gorjal |
| Detalle 3 | Tirante de cuero: punta redonda, costura clara a lo largo del borde |
| Detalle 4 | Correa horizontal del costado con su punta redonda y costura; la lengüeta sale de debajo |
| Detalle 5 | Sisa con borde enrollado y una línea paralela (canto de la placa lateral) |
| Detalle 6 | Láminas del vientre: cada una monta sobre la de abajo, bajo en V con quilla central |
| Detalle 7 | Textura del metal (golpes y manchas): no se modela |
| Despiece | Piezas: gorjal, 2 tirantes, peto con copas, 2 placas laterales, 3 láminas, 4 piezas de cuero de los costados (2 por lado: correa y lengüeta) |
| Alambre y vistas en gris | Superficies lisas con rejilla gruesa; costuras, remaches y bordes son geometría |

**Estilo**: armadura de fantasía con proporciones de anime (copas grandes y redondas, cintura estrecha), acero gris
liso de bordes limpios y cuero marrón cosido. Golpes, manchas y brillo metálico no se modelan.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona | Rígida (hueso) o sigue a la piel |
| --- | --- | --- | --- | --- |
| 1 | chapa | Peto con copas y espaldar en una sola chapa, con sisas y cuello; acaba bajo el pecho delante y sobre la banda baja detrás | acero | Sigue a la piel (pesos del tronco) |
| 2 | arista del peto | Cresta vertical del cuello al bajo del peto, entre las copas | acero | Como la chapa |
| 3 | costura del espaldar | Cresta baja vertical por el centro de la espalda | acero | Como la chapa |
| 4 | gorjal | Collar de pie alrededor del cuello | acero | Rígida, `UpperChest` |
| 5 | placas laterales | Placa vertical en cada costado, de la sisa al bajo | acero | Sigue a la piel (pesos del tronco) |
| 6 | láminas | Tres bandas delante que se solapan, con quilla y bajo en V | acero | Rígidas: lámina 1 `Spine`, lámina 2 `Spine`, lámina 3 `Hips` |
| 7 | banda baja | Banda del bajo del espaldar, con punta suave en el centro | acero | Rígida, `Hips` |
| 8 | bordes enrollados | Tubos por el borde alto del gorjal, las sisas, el bajo del peto, de cada lámina y de la banda | ribete | Como la parte en la que van |
| 9 | tirantes | Banda de cuero sobre cada hombro, de delante a detrás | cuero | Sigue a la piel (hombro) |
| 10 | correas de los costados | Banda de cuero horizontal en cada costado, de delante a detrás | cuero | Sigue a la piel (cintura) |
| 11 | lengüetas | Tira de cuero que cuelga de cada correa hasta por debajo del bajo | cuero | Rígida, `Hips` |
| 12 | puntadas | Costura en relieve a lo largo de los bordes del cuero | costura | Como su pieza de cuero |
| 13 | remaches | Cúpulas en el gorjal y en las placas laterales | remaches | Como la placa en la que van |

## 4. Especificación de cada parte

### 4.1 Chapa (parte 1)

- **Forma**: una sola chapa que envuelve el tronco: delante, peto con dos copas; detrás, espaldar liso; arriba, una
  banda estrecha sobre cada hombro; sin mangas.
- **Contorno**:
  - **Cuello** (donde nace el gorjal): (0; 1,388) delante, (±0,072; 1,402) a los lados, (0; 1,422) detrás; curva suave
    que rodea la base del cuello a 0,016 de la piel.
  - **Hombro**: la banda va del cuello a |x| = 0,125 (0,050 de ancho sobre la línea del hombro).
  - **Sisa**: óvalo de |x| = 0,125 arriba (y = 1,390) hasta el fondo en y = 1,195, con su borde a ≥ 0,025 del brazo en
    reposo (sisas automáticas de la coraza medieval: el contorno se empuja hasta cumplirlo). Delante baja por
    `φ` = 62° y detrás por `φ` = 118° hasta el fondo.
  - **Bajo del peto** (delante, `φ` de −62° a 62°): en V bajo las copas, punta (0; 1,140) y (±0,105; 1,165) en `φ` = ±62°.
  - **Bajo del espaldar** (`φ` de 98° a 262°): recto en y = 1,040 (queda 0,012 sobre la banda baja, 4.6).
  - Entre `φ` = 62° y 98° la chapa sigue hasta y = 0,990, bajo la placa lateral (4.4), para que no quede hueco.
- **Método**: piel copiada, recortada e hinchada como el peto de la armadura modular: recortar la piel del tronco
  (sin brazos ni cabeza; cuello solo bajo y = 1,425) por el contorno; separarla `h` = 0,012 por la normal; alisar
  (Taubin, 8 pasadas, bordes quietos) y volver a empujar donde quede a menos de 0,012 (`bk.push_out`). El alisado es
  corto a propósito: la chapa sigue el valle entre los pechos (lo pide la imagen), solo que sin pliegues. Cortar cada
  borde por su línea (`zonas.py`) para que quede recto, sin escalera.
- **Copas**: ver 4.2.
- **Grosor**: 0,0025 hacia fuera, con canto. **Cara de dentro**: sí (se ve por las sisas, el cuello y el bajo).

### 4.2 Copas (en la chapa) y arista del peto (parte 2)

- **Copa**: la chapa se abomba sobre cada pecho para tener la forma redonda de la imagen aunque el cuerpo sea neutro.
  Centro C en la cima del pecho medida (base: (±0,070; 1,209)), sobre la chapa. Desplazamiento extra por la normal de
  la chapa: `e = 0,018 · cos²(π/2 · d/r)` con `d` la distancia a C sobre la chapa y `r` = 0,095 hacia arriba y hacia
  fuera, 0,060 hacia abajo y hacia el centro (interpolado por el ángulo). Así la copa cae suave hacia la clavícula y
  hace un pliegue marcado debajo, como en la imagen.
- Medidas que salen (cuerpo base): cima de la copa a z = 0,152 + 0,012 + 0,0025 + 0,018 = 0,1845; valle entre copas a
  x = 0 a z = 0,152 (0,032 más hundido que las cimas); diámetro visible de cada copa 0,155.
- Con el deslizador de pecho, la copa crece con la piel (mapa con altura, apartado 6); el abombado extra se mantiene.
- **Arista**: cresta en tejado por x = 0, de la base del gorjal (y = 1,388) a la punta del bajo del peto (y = 1,140):
  0,004 de alto, ±0,012 de ancho, vértice redondeado a 0,003. En el valle entre las copas sube a 0,006 para que se vea.
  Desplazando la chapa, no como pieza aparte.

### 4.3 Costura del espaldar (parte 3)

- Cresta por x = 0 detrás, de la base del gorjal (y = 1,422) al bajo del espaldar (y = 1,040): 0,0015 de alto,
  ±0,006 de ancho. Desplazando la chapa.

### 4.4 Placas laterales (parte 5)

- **Forma**: placa vertical en cada costado, de `φ` = 66° a 98° (0,050 de ancho a y = 1,10), del fondo de la sisa
  (su borde de arriba sigue el borde de la sisa) a y = 0,990.
- **Método**: parche con grosor sobre la chapa (`patch`), rejilla en (`φ`, y) de 6 × 16, con el borde ajustado a su
  contorno; esquinas de abajo redondeadas con radio 0,008. Sobre la cara de fuera de la chapa + 0,0005; grosor 0,0025
  con canto (el canto delantero es la «línea paralela» del detalle 5).
- **Remaches**: 2 por placa, en `φ` = 82°: y = 1,170 y y = 1,095.
- **Cara de dentro**: no (apoyada en la chapa).

### 4.5 Láminas (parte 6)

Tres bandas delante, de `φ` = −66° a 66° (sus extremos quedan bajo las placas laterales, 0,010 por dentro de su
canto). Cada una entra **bajo** la de arriba (la de arriba monta sobre la de abajo, como en el detalle 6).

| Lámina | Hueso | Borde de arriba (centro / `φ` = ±66°) | Bajo (punta en el centro / `φ` = ±66°) | `h` arriba → bajo | Bajo la de encima |
| --- | --- | --- | --- | --- | --- |
| 1 | `Spine` | 1,152 / 1,177 | 1,090 / 1,118 | 0,014 → 0,018 | Bajo el peto, 0,012 |
| 2 | `Spine` | 1,102 / 1,130 | 1,035 / 1,063 | 0,014 → 0,018 | Bajo la lámina 1, 0,012 |
| 3 | `Hips` | 1,047 / 1,075 | 0,975 / 0,995 | 0,018 → 0,022 | Bajo la lámina 2, 0,012 |

- Visto de frente, cada lámina muestra 0,050 en el centro; los bordes van en V suave (la punta del centro 0,028 más
  baja que los extremos; la lámina 3, 0,020).
- **Superficie guía**: la piel del cuerpo base en esa franja, alisada fuerte (Taubin, 20 pasadas) + `h` de la tabla,
  creciendo de arriba abajo (cada lámina se abre hacia su bajo). Nunca a menos de la cara de fuera de la lámina de
  abajo + 0,004 donde se solapan.
- **Quilla**: cada lámina se dobla en V suave por x = 0: el centro sale 0,005 sobre la guía, con ±0,030 de ancho.
- **Método**: rejilla en (`φ`, y) de 28 × 6 sobre la superficie guía, recortada por los bordes en V; grosor 0,0025
  hacia fuera con canto (`grid_slab`).
- **Cara de dentro**: solo una franja de 0,015 junto al bajo (lo demás queda tapado por la chapa o la lámina de
  arriba y por el cuerpo).

### 4.6 Banda baja (parte 7)

- Banda del bajo del espaldar, de `φ` = 98° a 262° (sus extremos bajo las placas laterales).
- Borde de arriba en y = 1,052 (0,012 bajo el bajo del espaldar); bajo en y = 0,995 en los extremos y 0,985 en el
  centro (punta suave de 0,010, como la vista de espalda).
- `h` = 0,018 arriba → 0,022 abajo; superficie guía como las láminas. Rejilla 24 × 5; grosor 0,0025 con canto.
- Cara de dentro: como las láminas.

### 4.7 Gorjal (parte 4)

- **Forma**: collar de pie, de sección casi elíptica, que nace de la base del cuello de la chapa.
- **Sección** (centro en x = 0, z = 0,022, el del cuello): medio eje en x 0,071 abajo → 0,069 arriba; en z 0,070
  abajo → 0,068 arriba (cara de dentro a 0,016 de la piel del cuello). Delante, un pliegue suave en x = 0 (la sección
  sale 0,003 en punta, detalle 1).
- **Alto**: borde de abajo = el contorno del cuello de la chapa (4.1); borde de arriba en y = 1,418 delante, 1,450 a
  los lados (`φ` = ±90°) y 1,465 detrás, en curva suave. Alto visible: 0,030 delante, 0,048 a los lados, 0,043 detrás.
- **No cabe lo de la imagen**: en la imagen el gorjal mide unos 0,048 también delante; con la barbilla en y = 1,428,
  un borde delantero más alto que 1,418 se metería en la barbilla. Por eso delante es más bajo.
- **Método**: barrido de la sección por la altura (superficie de revolución deformada), rejilla de 48 × 6; grosor
  0,003 hacia fuera con canto. Abajo se hunde 0,004 dentro de la chapa (sin hueco).
- **Cara de dentro**: sí (se ve desde arriba, detalle 1).
- **Remaches**: 16, repartidos por igual alrededor, a 0,012 bajo el borde de arriba.

### 4.8 Bordes enrollados (parte 8)

- Tubo de 8 lados barrido por el borde (`sweep`), apoyado en el canto (la mitad sobre la cara de fuera):
  - borde alto del gorjal: radio 0,004;
  - sisas: radio 0,004;
  - bajo del peto (la V bajo las copas) y bajo de cada lámina: radio 0,003;
  - bajo de la banda baja: radio 0,003.
- El cuello de la chapa, el bajo del espaldar y los extremos de láminas y banda no llevan tubo (quedan bajo el gorjal,
  la banda o las placas laterales).
- Zona **ribete**. Cara de dentro: no (tubo cerrado).

### 4.9 Tirantes de cuero (parte 9)

- **Forma**: banda de 0,032 de ancho y 0,004 de grueso, con las dos puntas redondas (radio 0,016).
- **Recorrido**: línea central sobre la cara de fuera de la chapa, de (±0,092; 1,290) delante (sobre la copa, bajo la
  clavícula) por lo alto del hombro en |x| = 0,098 (sobre la banda del hombro, entre el gorjal y la sisa) hasta
  (±0,100; 1,300) detrás. Largo 0,25.
- **Método**: tira fina barrida sobre la superficie (rayos desde el eje del tronco para apoyarla), 0,0005 sobre la
  chapa; 4 divisiones de ancho, una cada 0,008 a lo largo; cantos redondeados.
- **Cara de dentro**: no.

### 4.10 Correas de los costados y lengüetas (partes 10 y 11)

- **Correa**: banda de 0,024 de ancho y 0,0035 de grueso, horizontal con su centro en y = 1,065, de `φ` = 38°
  (delante, sobre la lámina 1 y la 2) a `φ` = 128° (detrás, sobre el espaldar); las dos puntas redondas (radio
  0,012). Largo 0,22. Pasa por encima de la placa lateral. Método: tira fina barrida sobre la superficie que
  tiene debajo (chapa, láminas, placa), 0,0005 sobre ella, levantada en los escalones con rampas de 0,010.
- **Lengüeta**: tira vertical de 0,022 de ancho y 0,0035 de grueso, en `φ` = 58°; sale de debajo de la correa
  (y = 1,075) y baja hasta y = 0,945 (0,040 por debajo del bajo de la lámina 3 en ese punto), punta de abajo redonda
  (radio 0,011). Apoyada en las láminas 2 y 3; por debajo del bajo cuelga recta, 0,004 separada de la superficie
  imaginaria que sigue la lámina 3. Método: tira barrida.
- **Cara de dentro**: solo en el tramo que cuelga por debajo del bajo (se ve).

### 4.11 Puntadas (parte 12)

- Costura en relieve a 0,004 por dentro del borde de cada pieza de cuero (tirantes, correas y lengüetas), por todo su
  contorno.
- Cada puntada es una barrita de 0,004 de largo, 0,0012 de ancho y 0,0007 de alto, de cantos achaflanados (caja de 8
  vértices); paso 0,007 (0,003 de hueco).
- Cuántas: tirantes 2 × 76; correas 2 × 64; lengüetas 2 × 40. Total **360**.
- Método: cajas apoyadas sobre la cara de fuera del cuero.

### 4.12 Remaches (parte 13)

- Cúpula de radio 0,0040 (gorjal) y 0,0035 (placas laterales), alto 0,0022; 8 lados y 3 anillos (`rivet` de las botas
  medievales), sobre su placa.
- Reparto: 16 en el gorjal y 2 por placa lateral. Total **20**.

## 5. Zonas de color

| Zona | Combinación `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| acero | (0,0,0) | chapa con copas, arista y costura; gorjal; placas laterales; láminas; banda baja | `#8A8F95` |
| ribete | r | bordes enrollados | `#A3A7AC` |
| remaches | g | remaches | `#C2C5C9` |
| cuero | b | tirantes, correas, lengüetas | `#6E4A2F` |
| costura | r + g | puntadas | `#B89A72` |

La imagen trae una sola variante (acero gris y cuero marrón); no hay tabla de variantes. Color de la pieza en el
`pack.json` (el que pinta hoy el shader): `[0.54, 0.56, 0.58]`.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**:
  - Chapa (con copas, arista y costura), placas laterales, tirantes y correas: pesos de la piel cercana (8 vecinos),
    **solo huesos del tronco** (`Hips`, `Spine`, `Chest`, `UpperChest`, `LeftShoulder`, `RightShoulder`), vueltos a
    repartir para que sumen 1 (como la coraza medieval: los brazos no doblan el metal). Alisados sobre la malla
    (10 pasadas) para que la chapa no se arrugue.
  - Gorjal: 100 % `UpperChest`. Láminas 1 y 2: 100 % `Spine`. Lámina 3, banda baja y lengüetas: 100 % `Hips`.
  - Bordes, puntadas y remaches: el peso de la pieza en la que van (en los de la chapa, el de su punto de apoyo).
- **Formas** (mapa del cuerpo, `guia_assets_con_mapa.md`): cada vértice cuelga de las 8 anclas más cercanas de la piel
  del tronco (máscara: sin brazos ni cabeza; cuello solo bajo y = 1,425), con su **altura** sobre la piel (así las
  copas crecen con el pecho y la chapa no se mete en el cuerpo al engordarlo).
  - Gorjal, cada lámina, la banda baja y cada lengüeta: en bloque (anclas promediadas de la pieza, como `rigid=True`
    de los guanteletes medievales), para que no se doblen.
  - Bordes, puntadas y remaches: las anclas de su punto de apoyo (en bloque con su placa si la placa va en bloque).
  - Mínimo de movimiento 0,002, como el acero de la armadura modular.
- **Presupuesto orientativo** (los dos lados):

| Parte | Vértices | Triángulos |
| --- | --- | --- |
| Chapa con copas (dos caras y canto) | 6 000 | 11 400 |
| Gorjal | 800 | 1 500 |
| Placas laterales | 450 | 800 |
| Láminas (3) y banda baja | 1 600 | 2 800 |
| Bordes enrollados | 3 200 | 6 200 |
| Tirantes | 500 | 900 |
| Correas y lengüetas | 800 | 1 400 |
| Puntadas (360) | 2 900 | 4 300 |
| Remaches (20) | 500 | 700 |
| **Total** | **16 750** | **30 000** |

Superficies lisas con rejilla gruesa; donde la chapa tapa del todo otra pieza (bajo las placas laterales, bajo el
gorjal más de 0,004) se quita esa parte.

## 7. Fases de trabajo

1. **Medir el cuerpo**: eje del tronco, base del cuello, línea del hombro, cima de cada pecho, secciones del tronco
   por alturas (y = 0,96 a 1,43), el brazo en reposo para la sisa y la piel del cuello y la barbilla.
2. **Chapa**: piel recortada por el contorno, separada, alisada y con grosor; sisas automáticas; bordes cortados por
   su línea (4.1).
3. **Copas y crestas**: abombado de las copas, arista del peto y costura del espaldar (4.2, 4.3).
4. **Gorjal**: sección, bordes y grosor (4.7).
5. **Placas, láminas y banda**: placas laterales, las tres láminas con sus solapes y quilla, y la banda baja (4.4–4.6).
6. **Cuero**: tirantes, correas y lengüetas (4.9, 4.10).
7. **Detalles**: bordes enrollados, puntadas y remaches (4.8, 4.11, 4.12).
8. **Zonas**: `COLOR_0` de cada parte según el apartado 5.
9. **Pesos y formas**: pesos del tronco y rígidos por pieza; mapa con `write_map` (apartado 6).
10. **Pack**: `armadura_femenina.glb`, su `.glb.import`, `armadura_femenina.mapa` y la ficha del `pack.json` (ranura
    `ropa_exterior`, `cubre: []`); fila de créditos y tamaño en `CLAUDE_MAX_BYTES`.

## 8. Notas para resolver dudas

- La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.
- **No se modela**: golpes, manchas y textura del metal (detalle 7), brillos y reflejos, la sombra oscura del
  interior, el fondo, las líneas del alambre y el despiece (las piezas van montadas).
- **Sin hombreras**: la imagen no las trae; los hombros quedan al aire por las sisas. El método de la armadura de
  hombros (placas rígidas por hueso que se solapan, en bloque con el mapa, solapes en escalón de 0,004, remaches) se
  reutiliza aquí para el gorjal, las láminas, la banda baja y las lengüetas. Si se quieren hombreras, lo natural es
  llevar la armadura de hombros a la vez (pregunta 2).
- **Choque con la armadura de hombros**: su gola va a piel + 0,014 sobre el pecho y la espalda alta, y la chapa de esta
  coraza llega a piel + 0,0145 por fuera: se cruzarían. Para llevarlas juntas habría que subir la gola de la de hombros
  o bajar la chapa aquí, y el gorjal de esta se mete donde están sus aletas.
- **Gorjal delante**: más bajo que en la imagen (0,030 en vez de 0,048) para no meterse en la barbilla (4.7). Al bajar
  mucho la cabeza la barbilla puede tocar el borde.
- **Copas en un cuerpo neutro o masculino**: el cuerpo base es neutro (pecho de 0,015); el abombado de 0,018 hace las
  copas de la imagen en cualquier cuerpo (pregunta 3).
- **Movimiento**: al inclinar mucho el tronco hacia delante, las láminas se meten unas bajo otras (es para lo que
  sirve el solape de 0,012); más de 30° pueden abrir rendija o rozar. La lengüeta es rígida: con la pierna muy
  levantada el muslo puede atravesarla.
- **Deducido o ambiguo**:
  - Que las láminas solo vayan delante (de `φ` = −66° a 66°) y la espalda tenga una banda baja aparte sale de la vista
    de espalda (una sola línea horizontal) y del despiece (tres láminas anchas, sin piezas de espalda).
  - El orden de solape (cada lámina monta sobre la de abajo) sale del detalle 6.
  - Que la correa horizontal llegue hasta el espaldar sale de la vista de espalda; el despiece la muestra corta
    (podría ser solo de delante).
  - Las puntadas se hacen en relieve porque las reglas piden geometría; en la imagen son finas y claras.
  - El número de remaches del gorjal (16) se contó en la vista de frente (unos 8 en la mitad de delante); los de las
    placas laterales (2) en los perfiles.
  - El pliegue delantero del gorjal y la costura central del espaldar se ven poco; se hacen muy bajos.
  - No hay logotipos ni marcas en la imagen.
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes de
  decidir. Las decisiones técnicas puede tomarlas libremente.

### Preguntas para el usuario

1. **Ranura**: ¿`ropa_exterior` como la coraza medieval (sustituye a sudadera, chaquetas y coraza) o `accesorio`
   (encima de todo, como la armadura de hombros)?
2. **Hombreras**: ¿se queda sin hombreras, como la imagen, o se prepara para llevarla con la armadura de hombros
   (habría que separar las dos chapas en el pecho y quitar algo del gorjal)?
3. **Copas**: ¿abombado fijo del tamaño de la imagen (+1,8 cm en cualquier cuerpo) o solo la forma que marque el pecho
   del personaje?
4. **Ajuste**: ¿ceñida (1,2 cm de aire: cabe un maillot o un top) u holgada (2,5 cm: cabe una camiseta o un jersey
   fino)?
