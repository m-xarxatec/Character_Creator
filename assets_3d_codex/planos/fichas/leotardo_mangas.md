# Plano de modelado — Leotardo blanco de cuello negro con mangas sueltas acampanadas de ribete azul

> Leotardo blanco ceñido de una pieza, sin mangas (sisa americana honda), espalda cerrada y pierna alta; **cuello alto
> negro** inclinado; dos **mangas sueltas** de gasa blanca con goma fruncida en el brazo, abiertas por dentro y con
> **dos cintas azules** en la abertura. Sale de `planos/leotardo mangas.png`. Parientes: `claude_bodysuits/cortes.py`
> y `claude_leotardo/generar_leotardo.py` (piel recortada), `claude_traje_futurista/generar_traje_futurista.py`
> (cuello alto, costuras en relieve) y `claude_vestido_mangas/generar_vestido_mangas.py` con `_2/` (goma fruncida,
> manga suelta, pesos por `t`). Se siguen las fases del apartado 7 en orden. La revisión visual la hace el usuario en
> el programa.

## 0. Objetivo y entregables

Generar por código la prenda completa en **una sola pieza** con seis zonas de color, que sigue a la piel con mapa del
cuerpo, con **24 000 vértices como máximo**.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_leotardo_mangas/generar_leotardo_mangas.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_leotardo_mangas/` (`leotardo_mangas.glb`, `.glb.import`, `.mapa`, `pack.json`) |
| Pieza | id `leotardo_mangas`, nombre «Leotardo blanco con mangas sueltas» |
| Ranura | `ropa_torso`, `cubre: ["ropa_piernas"]` (como los maillots) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`, con `.mapa` |
| Licencia | `CC0-1.0`, autor «GameMolde» |

Método de cada parte:

| Parte | Método | De dónde |
| --- | --- | --- |
| Cuerpo del leotardo | Piel recortada, refinada en los cortes y separada, una cara | `cortes.cut_skin`, `refine_near`, `bottom` |
| Cara de dentro en los bordes | Franja de segunda cara | `edge_sheet` de `vestido_mangas_2` |
| Pespuntes y costuras | Tiras finas barridas sobre la tela | costuras de `traje_futurista`; `inner_path`, `ribbon` de `vestido_mangas_2` |
| Cuello | Superficie en rejilla (ángulo, altura) con grosor | cuello de `traje_futurista` |
| Goma fruncida | Tubo por rayos alrededor del brazo, con frunces | `cuff` de `vestido_mangas` |
| Manga | Superficie paramétrica (generatriz × largo), dos caras | nueva; eje y pesos de `bell`, `bell_weights` |
| Cintas azules y vivo del bajo | Tira cerrada y barrido sobre el canto de la manga | `resample`, `ribbon` de `vestido_mangas_2` |

## 1. Ejes, puntos del cuerpo y medidas generales

Metros; Y arriba; el personaje mira a +Z; +X es su izquierda. Todo lo que sigue es del lado izquierdo; el derecho se
refleja en x. Alturas desde el suelo.

| Punto medido en `cuerpo.glb` | Valor |
| --- | --- |
| Eje del tronco y del cuello (para φ; 0° delante, 90° costado, 180° detrás) | x = 0, z = 0,025 |
| Entrepierna (punto más bajo, x = 0) | y = 0,771, z = 0,013 |
| Mentón por debajo (x = 0) | y = 1,428, z = 0,081 |
| Media anchura del tronco: y = 0,87 / 0,97 / 1,06 / 1,14 / 1,19 / 1,24 | 0,162 / 0,143 / 0,125 / 0,132 / 0,144 / 0,159 |
| Radio del cuello desde el eje, y = 1,41: φ = 0 / 60 / 90 / 120 / 180 | 0,051 / 0,050 / 0,066 / 0,079 / 0,054 |
| Radio del cuello, y = 1,44: φ = 0 / 60 / 90 / 120 / 180 | 0,065 / 0,051 / 0,053 / 0,054 / 0,044 |
| Hombro, codo, muñeca | (0,170, 1,320, 0,019), (0,331, 1,140, 0,020), (0,453, 1,016, 0,183) |
| Parámetro `t` del brazo | 0 hombro, 1 codo (0,242 m), 2 muñeca (0,238 m más) |
| Radio del brazo desde el eje, t = 0,30 / 0,40 / 1,00 / 1,50 / 2,00 | ≤ 0,058 / 0,055 / 0,055 / 0,035 / 0,025 |

**Escala de la lámina**: despiece del leotardo, 0,0020 a lo ancho y, a lo alto, 0,0023 m/px sobre la cintura y 0,0017
debajo (cuello en px 449, cintura 595, entrepierna 767). Mangas del despiece: 0,00174 m/px.

| Medida general | Valor |
| --- | --- |
| Leotardo, de la entrepierna al canto de abajo del cuello (delante) | 0,611 (y = 0,772 a 1,383) |
| Cuello: alto delante / detrás; inclinación | 0,037 / 0,038; 13° (más alto detrás) |
| Pierna: punto más alto, en el costado | y = 0,972 |
| Sisa: punto más bajo, en el costado | y = 1,141 |
| Goma de la manga: alto | 0,018 (t = 0,300 a 0,375) |
| Manga: largo por fuera / por la cinta (desde el canto bajo de la goma) | 0,446 / 0,547 |
| Manga: ancho máximo del bajo (de la cinta a la punta de fuera) | 0,397 |
| Manga: fondo máximo del bajo (delante-detrás) | 0,254 |
| Cinta azul: ancho arriba / abajo | 0,016 / 0,018 |

| Zona | Holgura a lo de debajo |
| --- | --- |
| Cuerpo del leotardo | 0,0025 (los bordes bajan a la piel en 0,006) |
| Costuras y pespuntes | 0,0007 y 0,0005 sobre la tela |
| Cuello, cara de dentro a la piel | 0,003 abajo; 0,006–0,010 arriba; ≥ 0,008 a la cabeza |
| Goma, cara de dentro a la piel | 0,003 |
| Manga a brazo y mano | ≥ 0,020 (0,005 junto a la goma) |
| Manga y cinta al tronco, cadera y muslo | ≥ 0,020 |

## 2. Lectura de la referencia

| Panel | Sirve para |
| --- | --- |
| Fila 1, vistas 1 y 4 (frente y detrás) | Proporción, caída de las mangas, cinta vista por las dos caras, costura central de detrás |
| Fila 1, vista 2 (tres cuartos) | Pierna alta, sisa, dos cintas por manga (la de detrás se trasluce), princesa |
| Fila 1, vista 3 (perfil) | Inclinación del cuello, fondo de la manga, separación de las cintas |
| Fila 1, vista 5 (tres cuartos detrás) | Canto de detrás de la sisa, glúteo cubierto, interior |
| Fila 2, leotardos | Contornos de delante y detrás, princesas, costuras |
| Fila 2, mangas | Forma desplegada: bajo de delante y de detrás, goma, cinta |
| Fila 2, cuello | Alto, canto, forro y costura de detrás |
| Detalle 1 | Cuello: pespuntes a 0,004 de cada canto, forro gris claro, costura interior; pespunte de sisa |
| Detalle 2 | Goma fruncida, pliegues, fruncido fino de la sisa, interior gris |
| Detalle 3 | Cinta: dos pespuntes, uno por canto |
| Detalles 4 y 5 | Gasa traslúcida y tela lisa mate satinada |

Estilo: tela elástica lisa, limpia, sin adornos; gasa en pliegues rectos desde la goma.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona | Sigue a |
| --- | --- | --- | --- | --- |
| 1 | cuerpo | Leotardo ceñido, espalda cerrada | tela | piel |
| 2 | vuelta interior | Cara de dentro junto a sisas y piernas | tela | piel |
| 3 | pespuntes del cuerpo | Sisa y piernas | costuras | piel |
| 4 | costuras del cuerpo | Central de detrás, dos princesas delante, dos detrás | costuras | piel |
| 5 | fruncido de sisa | Arruguitas en el costado del pecho | tela | piel |
| 6 | arrugas de la cintura | Tres por lado, detrás | tela | piel |
| 7 | cuello | Banda negra inclinada | cuello | piel del cuello |
| 8 | forro del cuello | Cara de dentro gris claro | forro | piel del cuello |
| 9 | pespuntes y costura del cuello | Dos pespuntes y costura vertical detrás | cuello / costuras | piel del cuello |
| 10 | gomas (2) | Aro fruncido en el brazo | gasa | piel del brazo |
| 11 | mangas (2) | Campana abierta por dentro | gasa | brazo, por `t` |
| 12 | cintas (4) | Delante y detrás de cada abertura | cinta | su canto de la manga |
| 13 | pespuntes de cinta (8) | Dos por cinta | cinta | su cinta |
| 14 | vivos del bajo (4) | Dobladillo fino, bajo de delante y de detrás | gasa | canto de la manga |

## 4. Especificación de cada parte

### 4.1 Cuerpo (tela)

Piel recortada a 0,0025, una cara, normales de la piel; rango de alturas 0,74–1,45. Cada tabla da la media anchura |x|
de tela vista de frente o de espaldas a cada altura; se interpola con curva suave.

**Contorno de delante, sisa** (del cuello al costado). Bajo y = 1,237 el canto sigue por ángulo φ:

| y | 1,401 | 1,376 | 1,352 | 1,330 | 1,307 | 1,284 | 1,261 | 1,237 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| \|x\| | 0,066 | 0,076 | 0,093 | 0,111 | 0,128 | 0,143 | 0,152 | 0,156 |

| y | 1,237 | 1,214 | 1,191 | 1,165 | 1,150 | 1,141 |
| --- | --- | --- | --- | --- | --- | --- |
| φ (canto de delante) | 76° | 77° | 79° | 83° | 88° | 94° |

**Contorno de detrás, sisa** (del cuello al costado; pasa en curva por debajo de la axila):

| y | 1,418 | 1,401 | 1,376 | 1,352 | 1,330 | 1,307 | 1,284 | 1,261 | 1,247 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| \|x\| | 0,070 | 0,075 | 0,092 | 0,104 | 0,116 | 0,127 | 0,141 | 0,155 | 0,158 |

| y | 1,247 | 1,220 | 1,191 | 1,165 | 1,150 | 1,141 |
| --- | --- | --- | --- | --- | --- | --- |
| φ (canto de detrás) | 118° | 112° | 108° | 104° | 99° | 94° |

Los dos cantos se unen en curva (radio 0,012) en φ = 94°, y = 1,141. El brazo queda fuera desde el canto: sin tela en
hombro ni axila.

**Silueta** (la da la piel; proporción de la lámina, media anchura respecto a la cadera = 1): pecho 0,99; cintura 0,77;
cadera en el canto de la pierna 1,00; espalda en la esquina de la sisa 1,01.

**Contorno de delante, pierna** (media anchura de tela, desde la entrepierna al costado):

| y | 0,772 | 0,792 | 0,821 | 0,849 | 0,878 | 0,907 | 0,936 | 0,953 | 0,962 | 0,972 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| \|x\| | 0,019 | 0,029 | 0,040 | 0,050 | 0,062 | 0,076 | 0,097 | 0,107 | 0,121 | 0,143 |

**Contorno de detrás, pierna** (braga entera, el canto cae por fuera del glúteo):

| y | 0,772 | 0,784 | 0,801 | 0,818 | 0,852 | 0,886 | 0,920 | 0,937 | 0,955 | 0,972 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| \|x\| | 0,020 | 0,038 | 0,057 | 0,070 | 0,093 | 0,113 | 0,129 | 0,136 | 0,140 | 0,143 |

Entrepierna: 0,038 de ancho, cerrada, con una muesca suave de 0,003 en el centro por detrás. En el costado los dos
cantos se unen en arco redondo con cima en φ = 85°, y = 0,972.

Pasos: (1) `neck` por la curva del canto de abajo del cuello (4.5), con la tela 0,006 por dentro de él; (2) campo de
sisa por tablas y `sleeve(lado, 0)`; (3) `bottom` con las tablas de pierna (`leg_max` que deje pasar la tabla de
delante y `top` = 0,99); (4) `refine_near`, recorte y bordes alisados.

### 4.2 Vuelta interior (tela)

Segunda cara a 0,0010 hacia la piel, solo en una franja de 0,015 junto a sisas y piernas. El resto de la cara de dentro
no se ve puesta: no se hace.

### 4.3 Pespuntes y costuras del cuerpo (costuras)

| Línea | Recorrido | Ancho | Alto |
| --- | --- | --- | --- |
| Pespunte de sisa | Paralelo al canto, a 0,008 por dentro, vuelta entera de cada sisa | 0,0012 | 0,0005 |
| Pespunte de pierna | Paralelo al canto, a 0,006, vuelta entera de cada pierna | 0,0012 | 0,0005 |
| Canto de sisa y pierna | Cordón redondeado en el propio borde, del color de la tela | 0,0020 | 0,0010 |
| Central de detrás | x = 0, z < 0, de y = 1,424 (cuello) a 0,775 (entrepierna) | 0,0016 | 0,0007 |
| Princesa de delante | Tabla de abajo | 0,0014 | 0,0007 |
| Princesa de detrás | Tabla de abajo | 0,0014 | 0,0007 |

Los pespuntes son puntadas de 0,004 con hueco de 0,002 en la lámina; se construyen como tira continua de 0,0012 cortada
en tramos de 0,012 con hueco de 0,003.

| Princesa de delante, y | 1,180 | 1,150 | 1,120 | 1,080 | 1,040 | 1,010 | 0,980 | 0,962 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| \|x\| | 0,089 | 0,086 | 0,083 | 0,082 | 0,086 | 0,092 | 0,099 | 0,104 |

Nace apagándose bajo el pecho (último 0,015 con el ancho de 0 a 0,0014) y acaba en el canto de la pierna.

| Princesa de detrás, y | 1,235 | 1,200 | 1,165 | 1,130 | 1,095 | 1,060 |
| --- | --- | --- | --- | --- | --- | --- |
| \|x\| | 0,143 | 0,122 | 0,106 | 0,094 | 0,084 | 0,078 |

Nace en el canto de la sisa (esquina y = 1,247) y se apaga en y = 1,060, donde empiezan las arrugas de 4.4.

### 4.4 Fruncido de sisa y arrugas de la cintura (tela)

- **Fruncido de sisa**: 8 arrugas por lado, delante, entre el canto y el pespunte, de y = 1,290 a 1,195, separadas
  0,0135; cada una 0,010 de largo, perpendicular al canto, 0,003 de ancho y 0,0008 de alto (desplazamiento de la tela).
- **Arrugas de la cintura**: detrás, 3 por lado, desplazamiento hacia fuera de 0,0015 y ancho 0,010:

| Arruga | De (\|x\|, y) | A (\|x\|, y) |
| --- | --- | --- |
| 1 | (0,082, 1,085) | (0,040, 1,055) |
| 2 | (0,085, 1,055) | (0,030, 1,040) |
| 3 | (0,090, 1,025) | (0,055, 1,050) |

### 4.5 Cuello, forro y pespuntes

Banda cerrada en rejilla de 56 columnas (φ) × 6 filas. Radios desde el eje (0, 0,025); la columna va recta de abajo a
arriba; si la piel más la holgura supera el radio, manda la piel más la holgura.

| φ | 0° | 30° | 60° | 90° | 120° | 150° | 180° |
| --- | --- | --- | --- | --- | --- | --- | --- |
| y abajo | 1,383 | 1,387 | 1,396 | 1,407 | 1,416 | 1,422 | 1,424 |
| y arriba | 1,420 | 1,424 | 1,434 | 1,446 | 1,455 | 1,460 | 1,462 |
| Radio de fuera, abajo | 0,050 | 0,053 | 0,058 | 0,073 | 0,075 | 0,063 | 0,057 |
| Radio de fuera, arriba | 0,061 | 0,058 | 0,058 | 0,062 | 0,061 | 0,056 | 0,052 |

Proporción de la lámina: alto / ancho = 0,32; boca de arriba / boca de abajo = 0,94.

- Grosor 0,0030: cara de fuera (cuello), cantos redondos en 3 filas (cuello) y cara de dentro entera (forro; se ve por
  la boca).
- Pespunte negro de 0,0010 × 0,0004 a 0,004 del canto de arriba y a 0,004 del de abajo, por fuera (zona cuello).
- Costura vertical en φ = 180°: por fuera tira de 0,0016 × 0,0005 (cuello); por dentro tira de 0,004 × 0,0005 con un
  pespunte a cada lado (costuras). Pespunte interior a 0,005 del canto de arriba (costuras).
- El canto de abajo pisa la tela 0,006.

### 4.6 Goma (gasa)

Tubo cerrado alrededor del eje del brazo, perpendicular al hueso, de t = 0,300 a 0,375 (0,018 de alto). 60 columnas.
Radio de fuera: piel + 0,003 + 0,003 de grosor, medio 0,058 (en la lámina, 0,044 sin brazo). **20 frunces** de 0,0025 de
hondo, cantos de arriba y de abajo ondulados ±0,0015; la sección abomba 0,002 en el centro. Cara de dentro: solo
0,004 en cada canto. Un pespunte en el canto bajo (surco de 0,001 a 0,002 del canto).

### 4.7 Manga (gasa)

Campana de dos paños (delante y detrás) que son una sola hoja: nace de toda la vuelta de la goma, cierra por fuera (la
arista de fuera es lisa, sin costura) y queda **abierta por dentro, de la goma al bajo**, entre las dos cintas.

Coordenadas: `q` = 0 en la cinta, 1 en la arista de fuera; `s` = 0 en el canto bajo de la goma, 1 en el bajo; paño de
delante (+) y de detrás (−).

- **Arranque** (`s` = 0): punto de la goma en ángulo θ = 180°·(1 − q) desde fuera-arriba (q = 1) hasta dentro-abajo
  (q = 0), por delante o por detrás; metido 0,004 bajo la goma. La cinta nace en (0,181, 1,221, 0,020), a 0,026 del
  tronco.
- **Dirección**: cinta (q = 0), de (0,181, 1,221, 0,020) a (0,241, 0,659, 0,060): casi vertical, 6° hacia fuera.
  Arista de fuera (q = 1): sigue el eje del brazo (41,8° desde la vertical; 45,8° en la lámina), con el codo suavizado,
  0,058 por encima del eje en la goma y 0,050 en la muñeca; acaba en t = 2,24 (0,056 pasada la muñeca). Entre las dos,
  la dirección gira de una a otra en proporción a q, y el avance del antebrazo en z se reparte con q².
- **Fondo** (media distancia W entre paños, perpendicular al plano cinta–arista):

| s \ q | 0 | 0,15 | 0,30 | 0,50 | 0,70 | 0,85 | 1 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 0 | 0,008 | 0,028 | 0,046 | 0,058 | 0,050 | 0,030 | 0 |
| 0,25 | 0,014 | 0,040 | 0,060 | 0,072 | 0,066 | 0,050 | 0 |
| 0,50 | 0,020 | 0,054 | 0,078 | 0,090 | 0,080 | 0,058 | 0 |
| 0,75 | 0,027 | 0,066 | 0,094 | 0,110 | 0,096 | 0,066 | 0 |
| 1 | 0,033 | 0,078 | 0,110 | 0,127 | 0,110 | 0,074 | 0 |

- **Largo de cada generatriz** (bajo). Delante, con dos escalones de pliegue (q = 0,51 y q = 0,36–0,34):

| q delante | 0 | 0,04 | 0,13 | 0,23 | 0,34 | 0,36 | 0,44 | 0,51 | 0,63 | 0,76 | 0,89 | 1 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| largo | 0,547 | 0,542 | 0,508 | 0,472 | 0,464 | 0,443 | 0,431 | 0,425 | 0,406 | 0,411 | 0,429 | 0,446 |

  Detrás, más largo en el medio, con un escalón (q = 0,47–0,43):

| q detrás | 0 | 0,04 | 0,13 | 0,21 | 0,32 | 0,43 | 0,47 | 0,60 | 0,73 | 0,87 | 1 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| largo | 0,547 | 0,542 | 0,528 | 0,521 | 0,510 | 0,491 | 0,472 | 0,463 | 0,457 | 0,452 | 0,446 |

- **Contorno desplegado de la lámina** (u hacia fuera y v hacia abajo, desde la esquina de arriba de la cinta, con
  v = 0 en el canto alto de la goma), como comprobación de forma:

| Arista de fuera, v | 0,002 | 0,037 | 0,071 | 0,106 | 0,141 | 0,176 | 0,211 | 0,245 | 0,280 | 0,319 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| u | 0,087 | 0,122 | 0,151 | 0,184 | 0,218 | 0,254 | 0,292 | 0,332 | 0,372 | 0,416 |

| Bajo de delante, u | 0,416 | 0,367 | 0,312 | 0,263 | 0,227 | 0,200 | 0,173 | 0,167 | 0,124 | 0,082 | 0,040 | 0,019 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| v | 0,319 | 0,334 | 0,347 | 0,367 | 0,402 | 0,418 | 0,438 | 0,461 | 0,479 | 0,521 | 0,559 | 0,565 |

| Bajo de detrás, u | 0,416 | 0,374 | 0,326 | 0,277 | 0,228 | 0,216 | 0,173 | 0,124 | 0,082 | 0,040 | 0,019 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| v | 0,319 | 0,357 | 0,392 | 0,423 | 0,451 | 0,475 | 0,507 | 0,528 | 0,541 | 0,559 | 0,565 |

- **Pliegues**: 20 crestas en la goma (una por frunce, hondo 0,004), que se funden de s = 0,05 a 0,30 en **5 pliegues
  largos por paño**, centrados en q = 0,12, 0,27, 0,42, 0,57 y 0,76. Hondo de cada uno: 0,004 en s = 0,10; 0,007 en
  s = 0,50; 0,012 en s = 1. Los de q = 0,42 y 0,57 vuelven sobre sí en el bajo (los escalones de las tablas).
- **Bajo**: arista de fuera en punta; radio de 0,006 en la esquina.
- **Malla**: una hoja de 44 columnas (22 por paño) × 22 filas, cara de fuera y cara de dentro (se ve por la abertura y
  el bajo), separadas 0,0015 y cosidas en el bajo y en los cantos de la abertura. La cara de dentro empieza en s = 0,10.

### 4.8 Cintas azules (cinta) y sus pespuntes

Dos por manga: una en el canto de delante (q = 0, +) y otra en el de detrás (q = 0, −). Van de v = 0 (tapan la goma en
su tramo: bloque de 0,016 × 0,018) al bajo, donde bajan 0,003 más que la gasa y acaban rectas, con dobladillo de 0,004.
Ancho 0,016 arriba y 0,018 abajo, grosor 0,0016, sección rectangular cerrada que abraza el canto (vista por las dos
caras). Separación entre las dos: 0,004 arriba y 0,065 abajo. Sobre la caída, curva suave: pandea 0,008 hacia el tronco
a media altura (y = 1,00), sin pasar de la holgura.

| s de la cinta | 0 | 0,20 | 0,40 | 0,60 | 0,80 | 1 |
| --- | --- | --- | --- | --- | --- | --- |
| x | 0,181 | 0,188 | 0,197 | 0,209 | 0,225 | 0,241 |
| y | 1,221 | 1,109 | 0,996 | 0,884 | 0,771 | 0,659 |
| z (centro de la abertura) | 0,020 | 0,028 | 0,036 | 0,044 | 0,052 | 0,060 |

Pespuntes: dos por cinta, a 0,002 de cada canto, de 0,0010 × 0,0004, en tramos de 0,012 con hueco de 0,003, solo por la
cara de fuera. En la lámina son de un azul más oscuro (`#97A7C6`).

### 4.9 Vivos del bajo (gasa)

Cordón redondo de radio 0,0010 barrido por el bajo de delante y de detrás de cada manga, de cinta a cinta pasando por
la punta de fuera. 4 lados. En la lámina se ve más blanco que la gasa (`#FFFFFF`).

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| tela | (0,0,0) | 1, 2, 5, 6 | `#E5E3EC` (media luz `#DFDDE7`, sombra `#D3D2DB`) |
| gasa | r | 10, 11, 14 | `#E4E2EC` (doblez y sombra `#DCDBE6`) |
| cinta | g | 12, 13 | `#B1C1E7` |
| cuello | b | 7 y sus pespuntes de fuera | `#1F1F20` |
| forro | r+g | 8 | `#C4C3C9` |
| costuras | r+b | 3, 4, costuras interiores de 9 | `#CBCAD2` |

La lámina no trae variantes de color.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**: cuerpo, vuelta, costuras y arrugas, de la piel (triángulo propio); cuello, de la piel más cercana de
  cuello y hombros, sin cabeza; goma, de la piel del brazo; manga, por `t` de su generatriz: `t` = 0,375 + s·1,865·q
  (q = 1 recorre el brazo; q = 0 queda toda con `LeftUpperArm`), con `LeftUpperArm` hasta t = 0,85, mezcla con
  `LeftLowerArm` hasta 1,15 y hasta 0,3 de `LeftHand` de t = 1,90 a 2,24. Cintas, pespuntes y vivos, los de su punto de
  la manga.
- **Formas**: mapa con `sud.nearest_skin(..., 8, máscara)`; tronco sin brazos; manga, anillo de piel del brazo a su `t`
  (tope 1,95); cinta, piel del brazo en t = 0,375. Sin partes rígidas.

| Parte | Vértices | Triángulos |
| --- | --- | --- |
| Cuerpo | 6 500 | 12 400 |
| Vuelta interior | 900 | 1 400 |
| Pespuntes y cantos del cuerpo | 2 600 | 3 400 |
| Costuras del cuerpo | 900 | 1 200 |
| Cuello, forro y sus pespuntes | 1 500 | 2 500 |
| Gomas (2) | 1 200 | 2 300 |
| Mangas (2) | 4 600 | 8 800 |
| Cintas (4) | 1 000 | 1 600 |
| Pespuntes de cinta (8) | 2 200 | 2 200 |
| Vivos del bajo | 900 | 1 600 |
| **Total** | **22 300 (máximo 24 000)** | **37 400** |

Fruncido y arrugas (4.4) son desplazamiento de los vértices del cuerpo; la malla se divide solo en ellos.

## 7. Fases de trabajo

1. **Medir el cuerpo**: puntos del apartado 1, radios del cuello y eje suave de cada brazo.
2. **Pieza principal**: cuerpo del leotardo (4.1) y vuelta interior (4.2).
3. **Partes secundarias**: cuello y forro (4.5), gomas (4.6) y mangas (4.7).
4. **Detalles**: pespuntes y costuras (4.3), fruncido y arrugas (4.4), cintas (4.8) y vivos (4.9).
5. **Zonas**: marcar `COLOR_0` según el apartado 5.
6. **Pesos y formas**: apartado 6 y `mapa.write_map`.
7. **Pack**: `.glb`, `.glb.import`, `.mapa`, `pack.json`, créditos, tamaño y fila de `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: trama y brillo de las telas, sombras, fondos y marcos. No hay logotipos. La transparencia de la gasa
  (se trasluce el paño de detrás, opacidad de 0,6 a 0,7) queda anotada para más adelante; hoy es opaca.
- **No se ve**, con la medida más probable:
  - Cierre: no se ve; sin cierre.
  - Fondo de la sisa: no se ve del todo (lo tapa la manga); y = 1,141, por la línea interior del despiece de frente.
  - Profundidad de la manga cerca de la arista de fuera: no se ve; tabla W de 4.7.
  - Interior de la goma: no se ve; liso.
  - Brazo y mano dentro de la manga: no se ven. La lámina no tiene brazos; la arista de fuera se lleva sobre el brazo
    real, que va a 41,8°, y el largo de la lámina acaba 0,056 pasada la muñeca.
  - Inclinación en z de las cintas: no se ve; de 0,020 a 0,060.
- **Medidas que el cuerpo obliga a ajustar**:
  - Cuello: delante, el mentón está en y = 1,428; el canto de arriba queda en 1,420. Abajo, el trapecio mide hasta 0,079
    de radio: el canto de abajo abre más que en la lámina (0,94 → 0,85 en el costado).
  - Goma: radio 0,044 en la lámina; el brazo mide hasta 0,058: se usa el brazo.
  - Goma: en la lámina, a la altura de la axila junto al costado; en el brazo real cae en t = 0,300–0,375
    (y = 1,266–1,252 en el eje).
- **Ambiguo en la lámina**:
  - Cintas: el despiece dibuja una por manga; las vistas 2 y 3 dejan ver una segunda por transparencia y las vistas 1 y
    4 la enseñan por delante y por detrás. Son dos por manga, con abertura entre ellas.
  - Cinta sobre la goma: el despiece la sube hasta arriba; en el detalle 2 nace bajo la goma. Se sigue el despiece.
  - Espalda: la vista 3 no la dibuja sobre la manga; las vistas 4 y 5 y el despiece la muestran cerrada. Es cerrada.
  - Frunces de la goma: 9 a la vista; se cuentan 20 en la vuelta.
- Ante cualquier decisión visual no cubierta, Claude Code pregunta al usuario antes de decidir. Las decisiones técnicas
  puede tomarlas libremente.
