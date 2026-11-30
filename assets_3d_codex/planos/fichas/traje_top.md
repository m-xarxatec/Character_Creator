# Plano de modelado — Body corsé negro palabra de honor con copas, abertura en rombo y lazos en la cadera

> Body ceñido de una pieza, sin tirantes ni mangas: dos **copas** con aleta en punta unidas por una **hebilla
> rectangular**, abertura en **rombo** bajo el pecho, **cremallera** corta, costuras de corsé, espalda baja cerrada,
> pierna alta y un **lazo de cordón** en cada cadera. Sale de `planos/traje top.png`. Parientes:
> `claude_bodysuits/cortes.py`, `claude_traje_futurista/generar_traje_futurista.py` y `claude_vestido_mangas_2/` a `_4/`.
> Se siguen las fases del apartado 7 en orden. La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código la prenda completa en **una sola pieza** con seis zonas de color, que sigue a la piel con mapa del
cuerpo, con **24 000 vértices como máximo**.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_traje_top/generar_traje_top.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_traje_top/` (`traje_top.glb`, `.glb.import`, `.mapa`, `pack.json`) |
| Pieza | id `traje_top`, nombre «Body corsé negro con lazos» |
| Ranura | `ropa_torso`, `cubre: ["ropa_piernas"]` (como los maillots) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`, con `.mapa` |
| Licencia | `CC0-1.0`, autor «GameMolde» |

| Parte | Método | De dónde |
| --- | --- | --- |
| Tela del corsé (delante, costados, espalda, braguita) | Piel recortada, refinada en los cortes y separada, una cara | `cut_skin`, `refine_near`, `sheet`, `bottom` de `claude_bodysuits/cortes.py` |
| Copas y aletas | Rejilla propia por copa, posada con rayos sobre la piel alisada y con alto propio | corpiño de `vestido_mangas`; `rays`, `Sheet.on` de `vestido_mangas_2`/`_3` |
| Cara de dentro en los bordes | Franja de segunda cara | `edge_sheet` de `vestido_mangas_2` |
| Ribetes y aro | Tira que abraza el canto; cordón barrido | ribetes de `vestido_mangas_3`; vivos de `vestido_mangas_2` |
| Costuras y pespuntes | Tiras finas barridas sobre la tela | costuras de `traje_futurista`; `inner_path`, `ribbon` de `vestido_mangas_2` |
| Hebilla, cremallera | Barridos y cajas rígidas | hebillas de `bodysuits` (`generar_bodysuit_arnes.py`); cremallera de `chaqueta_negra` |
| Lazos | Barridos de perfil por curva y nudo en bloque | lazo de `vestido_mangas_4` |

## 1. Ejes, puntos del cuerpo y medidas generales

Metros; Y arriba; el personaje mira a +Z; +X es su izquierda. Todo se da para el lado izquierdo (+X); el derecho es su
reflejo en x. Alturas desde el suelo. φ se mide alrededor del eje x = 0, z = 0,025 (0° delante, 90° costado, 180° detrás).
Cada punto (|x|, y) o (φ, y) se proyecta sobre la piel y se separa su holgura.

| Punto medido en `cuerpo.glb` | Valor |
| --- | --- |
| Entrepierna (x = 0) | y = 0,771 a 0,782, z = 0,007 a 0,034 |
| Media anchura del tronco, y = 0,86 / 0,97 / 1,02 / 1,06 / 1,14 / 1,18 / 1,20 / 1,24 | 0,165 / 0,143 / 0,131 / 0,124 / 0,132 / 0,141 / 0,148 / 0,159 |
| Cintura (lo más estrecho) | y = 1,060 |
| Centro delante, z en y = 0,84 / 1,00 / 1,06 / 1,16 / 1,20 / 1,24 | 0,116 / 0,136 / 0,136 / 0,139 / 0,136 / 0,129 |
| Centro detrás, z en y = 0,84 / 0,90 / 1,00 / 1,06 / 1,20 | −0,081 / −0,079 / −0,044 / −0,036 / −0,051 |
| Pecho, punto más saliente | y = 1,205, x = 0,074, z = 0,151 |
| Pliegue bajo el pecho | y = 1,165 |
| Axila (costado, φ = 105°) | y = 1,232, x = 0,155, z = −0,015 |
| Pliegue delantero del brazo (peso de brazo 0,40) | x = 0,155 en y = 1,245; 0,145 en y = 1,280; 0,137 en y = 1,306 |

**Escala de la lámina** (panel 1, vista de delante, eje en px x = 176). A lo alto: px 68 → y 1,306; px 162 → 1,205;
px 201 → 1,163; px 257 → 1,060; px 540 → 0,769 (lineal entre ellos). A lo ancho: 0,0012 m/px en las copas, 0,0015 en
la cintura y 0,0013 de la cadera abajo.

| Medida general | Valor |
| --- | --- |
| Alto total, de la entrepierna a la punta de la copa | 0,537 (y = 0,769 a 1,306) |
| Alto delante en el centro, de la entrepierna a la punta bajo la hebilla | 0,429 (y = 0,769 a 1,198) |
| Alto de la espalda en el centro | 0,437 (y = 0,769 a 1,206) |
| Copa: alto (aro a punta de la aleta) | 0,143 (y = 1,163 a 1,306) |
| Separación entre puntas de las copas | 0,234 |
| Rombo: alto × ancho máximo | 0,127 × 0,058 |
| Cremallera visible (cursor, tirador y dientes) | 0,086 (y = 0,985 a 1,071) |
| Pierna: punto más alto, en el costado | y = 1,0055, φ = 100° |
| Ancho de la entrepierna | 0,036 |
| Lazo: de punta a punta de los bucles | 0,061 |

| Zona | Holgura a lo de debajo |
| --- | --- |
| Tela del corsé y braguita a la piel | 0,0025; baja a 0,0010 en el canto |
| Copa a la piel: canto de arriba / punto más saliente / junto al aro | 0,003 / 0,006 / 0,004 |
| Aleta y canto bajo el brazo a la piel | 0,003 |
| Ribetes y aro sobre la tela | 0,0015 / 0,0025 |
| Costuras / pespuntes sobre la tela | 0,0007 / 0,0005 |
| Hebilla a la piel del esternón | 0,004 |
| Cordones colgando a la piel | ≥ 0,004 |

## 2. Lectura de la referencia

| Panel | Para qué sirve |
| --- | --- |
| Arriba, 1 (delante) | Contorno, copas, rombo, cremallera, costuras de delante, lazos |
| Arriba, 2 (tres cuartos delante) | Vuelo de la copa, costado, cara de dentro detrás |
| Arriba, 3 (lado) | Aro en el costado, costuras del costado, aleta, arco de la pierna, arrugas, lazo de frente |
| Arriba, 4 (detrás) | Canto de la espalda, costuras de la espalda, braguita |
| Arriba, 5 (tres cuartos detrás) | Cara de dentro, unión aro-espalda, glúteo |
| Abajo, 1 y 2 | Delante y detrás, repetidos a otra escala |
| Detalle copa | Ribete, muesca, presilla, costura de la copa, aro |
| Detalle centro | Hebilla, presillas, rombo con su dobladillo y pespunte |
| Detalle pierna | Dobladillo redondeado y pespunte; cara de dentro |
| Detalle lazo | Trabilla, nudo, bucles y cabos |
| Tela | Cuero sintético mate de grano fino, negro |

Estilo: prenda lisa, mate, tono sobre tono, con cantos redondeados y metal plateado solo en la hebilla y la cremallera.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona | Sigue a |
| --- | --- | --- | --- | --- |
| 1 | tela | corsé y braguita en una hoja | (0,0,0) | piel |
| 2 | copas (2) | copa lisa con panel central y panel de costado | r | piel |
| 3 | aletas (2) | punta triangular sobre la copa, con muesca y presilla | r | piel |
| 4 | ribete de copa (2) | canto de arriba, muesca, aleta y canto bajo el brazo | g | piel |
| 5 | aros (2) | cordón bajo la copa, del centro al costado | g | piel |
| 6 | ribete de la espalda | canto de arriba de la espalda | g | piel |
| 7 | dobladillo del rombo | canto redondeado de la abertura | g | piel |
| 8 | dobladillos de la pierna (2) | canto redondeado de cada pierna | g | piel |
| 9 | costuras | copa, princesa delante, costado, princesa detrás, centro delante, centro detrás, entrepierna | r+g | piel |
| 10 | pespuntes | paralelos al rombo, a las piernas, a los ribetes | r+g | piel |
| 11 | hebilla y presillas | rectángulo de alambre y dos presillas de tela | b / r | hebilla rígida; presillas, piel |
| 12 | cremallera | cinta, dientes, cursor y tirador | r+g / b | dientes, piel; cursor y tirador, rígidos |
| 13 | trabillas (2) | tira plana de la costura del costado al nudo | g | piel |
| 14 | lazos (2) | nudo, dos bucles y dos cabos | r+b | rígidos, con la piel del nudo |
| 15 | arrugas (2 por lado) | pliegues suaves del costado en la cintura | (0,0,0) | piel |
| 16 | cara de dentro | franja interior en los cantos | zona de su canto | piel |

## 4. Especificación de cada parte

### 4.1 Tela
Piel recortada por sus bordes, una cara, 0,0025 sobre la piel, tensa entre los glúteos y en el esternón. Corte con
`bottom(delante, detrás, top = 1,012, leg_max = 0,60, y_low = 0,767)`.

**Pierna, delante** (media anchura):

| y | |x| | y | |x| | y | |x| |
| --- | --- | --- | --- | --- | --- |
| 1,0055 | 0,133 | 0,9315 | 0,0865 | 0,8575 | 0,0535 |
| 0,993 | 0,125 | 0,919 | 0,081 | 0,845 | 0,048 |
| 0,981 | 0,116 | 0,907 | 0,075 | 0,833 | 0,0435 |
| 0,9685 | 0,107 | 0,8945 | 0,069 | 0,8205 | 0,039 |
| 0,956 | 0,100 | 0,882 | 0,0635 | 0,808 | 0,035 |
| 0,944 | 0,0935 | 0,870 | 0,0585 | 0,796 | 0,030 |
| | | 0,7835 | 0,025 | 0,771 | 0,018 |

**Pierna, detrás** (media anchura):

| y | |x| | y | |x| | y | |x| |
| --- | --- | --- | --- | --- | --- |
| 1,0055 | 0,134 | 0,9295 | 0,088 | 0,847 | 0,0455 |
| 0,991 | 0,1235 | 0,909 | 0,077 | 0,8265 | 0,0375 |
| 0,9705 | 0,1125 | 0,888 | 0,0655 | 0,806 | 0,030 |
| 0,950 | 0,100 | 0,868 | 0,0545 | 0,7855 | 0,0227 |
| | | | | 0,775 | 0,0185 |

Arco de la pierna visto de lado: vértice redondeado en y = 1,0055 (φ = 100°), radio 0,012; delante y detrás enlazan sin
pico. Por la entrepierna la tela es continua, de 0,036 de ancho.

**Borde de arriba delante** = curva del aro (4.3). **Borde de la espalda** (simétrico):

| φ | 105° | 112° | 120° | 130° | 140° | 160° | 180° |
| --- | --- | --- | --- | --- | --- | --- | --- |
| y | 1,232 | 1,226 | 1,222 | 1,216 | 1,213 | 1,208 | 1,206 |

**Rombo** (media anchura; lados algo cóncavos arriba, rectos abajo, esquina del costado redondeada con radio 0,004):

| y | 1,198 | 1,187 | 1,175 | 1,164 | 1,150 | 1,130 | 1,110 | 1,090 | 1,071 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| |x| | 0,0045 | 0,0130 | 0,0225 | 0,0290 | 0,0265 | 0,0205 | 0,0140 | 0,0075 | 0,0030 |

En y = 1,198 las dos puntas de la tela quedan separadas 0,009 y van cosidas bajo el principio de cada aro. La piel se ve
por el rombo. Los dos lados van en la piel, sin puente.

### 4.2 Copas y aletas
Una rejilla por copa (28 × 22) entre el canto de arriba, el canto bajo el brazo y el aro. Superficie lisa: piel alisada
(sin marcar el pezón) más la altura de la tabla de holguras, que va de 0,004 junto al aro a 0,006 a 0,010 de él y a 0,003
en el canto de arriba; junto al aro cae en 0,006 de recorrido con canto redondo (la copa asoma 0,003 sobre el aro).
Las copas no se tocan: entre ellas se ve el esternón.

**Canto de arriba** (del centro a la muesca):

| y | 1,207 | 1,214 | 1,2245 | 1,235 | 1,246 | 1,257 | 1,268 | 1,279 | 1,290 | 1,294 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| |x| | 0,0075 | 0,011 | 0,0265 | 0,0385 | 0,0515 | 0,065 | 0,079 | 0,0935 | 0,1045 | 0,111 |

Curva suave: algo convexa de x = 0,03 a 0,08 y algo cóncava de 0,09 a la muesca.

**Aleta**: sube de la muesca (0,111; 1,294) a la punta (0,117; 1,306), redondeada con radio 0,003; su canto de dentro
queda 0,003 por fuera del canto de la copa (escalón de la muesca). Ancho en la base 0,018.

**Canto bajo el brazo** (de la punta a la unión con la espalda):

| y | 1,306 | 1,300 | 1,289 | 1,278 | 1,268 | 1,257 | 1,246 | 1,238 | 1,232 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| |x| | 0,117 | 0,122 | 0,128 | 0,133 | 0,137 | 0,142 | — | — | — |
| φ | 60° | 60° | 59° | 60° | 60° | 63° | 78° | 90° | 105° |

En la lámina ese canto baja casi recto desde la punta hasta el costado (vista de lado, px 777); con el brazo del cuerpo
delante del costado, la curva que cabe es la de la tabla, por delante del pliegue del brazo (peso de brazo ≤ 0,45).

**Costura de la copa** (separa panel central y panel de costado; el de costado sobresale 0,0005 en la línea):

| y | 1,290 | 1,266 | 1,239 | 1,216 | 1,200 | 1,183 | 1,172 | 1,163 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| |x| | 0,116 | 0,126 | 0,134 | 0,130 | 0,120 | 0,104 | 0,084 | 0,080 |

**Presilla de la muesca**: lágrima de 0,005 × 0,003 × 0,0015, en (0,110; 1,291), tumbada 15° hacia fuera y abajo; de ella
sale un pespunte curvo de 0,010 hasta el comienzo de la costura de la copa (0,116; 1,290).

### 4.3 Aros
Cordón de sección ovalada de 0,005 de ancho × 0,0025 de alto, pegado a la tela por el pie de la copa; empieza bajo la
presilla de la hebilla y acaba en la axila, donde monta 0,004 sobre el ribete de la espalda con la punta redondeada.

| |x| | 0,005 | 0,025 | 0,049 | 0,064 | 0,089 | 0,107 | 0,121 | 0,130 | — | — | — |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| φ | 3° | 12° | 23° | 29° | 41° | 50° | 59° | 67° | 80° | 95° | 105° |
| y | 1,199 | 1,189 | 1,174 | 1,167 | 1,163 | 1,165 | 1,170 | 1,175 | 1,187 | 1,212 | 1,232 |

### 4.4 Ribetes y dobladillos
| Parte | Ancho | Alto | Recorrido |
| --- | --- | --- | --- |
| ribete de copa | 0,004 | 0,0015 | canto de arriba, escalón de la muesca, aleta y canto bajo el brazo, seguido; abraza el canto (0,003 por dentro) |
| ribete de la espalda | 0,0065 | 0,0015 | de φ = 105° a 255° por el borde de la espalda; abraza el canto |
| dobladillo del rombo | 0,004 | 0,001 | los dos lados, de y = 1,198 a 1,071; canto redondeado |
| dobladillo de la pierna | 0,0045 | 0,0015 | todo el arco de cada pierna, cortado solo bajo el nudo; canto redondeado en media caña |

### 4.5 Costuras (tiras de 0,0016 de ancho)

Princesa delante (del aro a la pierna; quiebro suave en y = 1,026):

| y | 1,163 | 1,149 | 1,108 | 1,075 | 1,062 | 1,050 | 1,026 | 1,011 | 0,980 | 0,945 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| |x| | 0,086 | 0,085 | 0,083 | 0,082 | 0,083 | 0,083 | 0,078 | 0,080 | 0,085 | 0,0935 |

Costado (del aro al nudo del lazo):

| y | 1,187 | 1,147 | 1,100 | 1,063 | 1,044 | 1,019 | 1,008 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| φ | 97° | 95,5° | 94° | 95° | 98° | 101° | 103° |

Princesa detrás (del ribete a la pierna):

| y | 1,221 | 1,191 | 1,161 | 1,115 | 1,069 | 1,045 | 1,019 | 1,000 | 0,980 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| |x| | 0,123 | 0,106 | 0,093 | 0,085 | 0,084 | 0,087 | 0,095 | 0,104 | 0,117 |

| Otras | Recorrido |
| --- | --- |
| centro delante | x = 0, de y = 0,985 (fin de la cremallera) a 0,798; se afina en los últimos 0,015 |
| centro detrás | x = 0, de y = 1,206 a 0,775 |
| entrepierna | transversal, y = 0,774 por delante, de x = −0,014 a 0,014 |

### 4.6 Pespuntes (tiras de 0,0008 de ancho)
Paralelos al canto: rombo a 0,0045; piernas a 0,0055, delante y detrás; ribete de la copa a 0,0045; ribete de la espalda
a 0,007. Van como línea continua.

### 4.7 Hebilla y presillas
- Hebilla: rectángulo de alambre, 0,013 de ancho × 0,0185 de alto, centro (0; 1,203), en un plano vertical que mira a +Z
  (inclinado como el esternón), esquinas de radio 0,002. Barra de arriba de 0,0022 de grueso y barra de abajo de 0,0028,
  con ensanche central de 0,004 × 0,001; lados de 0,0018 tapados por las presillas. Hueco libre del centro:
  0,0065 × 0,013. Barrido cerrado de 6 lados.
- Presillas: una por lado, tubo plano de tela que envuelve el lado de la hebilla: |x| de 0,0035 a 0,0105, alto 0,013
  (y = 1,1965 a 1,2095), grueso 0,004, cantos redondos; por fuera entra 0,003 en la punta de la copa, donde salen tres
  frunces cortos de 0,006 en abanico (relieve 0,0005).

### 4.8 Cremallera
| Elemento | Medida y posición |
| --- | --- |
| Cursor | 0,0065 ancho arriba, 0,0055 abajo × 0,007 alto × 0,003 grueso; y = 1,064 a 1,071 |
| Tirador | placa 0,0075 × 0,016 × 0,0015, y = 1,048 a 1,064, 0,001 sobre los dientes; dos agujeros redondos de 0,002, en y = 1,061 y 1,050 |
| Dientes | dos filas alternas, ancho total 0,003, alto 0,001, paso 0,002 (31 por fila), y = 0,985 a 1,048; cada diente, caja de 0,0016 × 0,0010 |
| Cinta | franja hundida a cada lado, de |x| = 0,0015 a 0,005, y = 0,983 a 1,071, con borde de costura de 0,0008 |

### 4.9 Trabillas y lazos
- Trabilla: tira plana de 0,012 de ancho arriba y 0,010 abajo, 0,0015 de grueso, sobre la costura del costado, de
  y = 1,030 (φ = 99°, extremo en pico) al nudo (y = 1,008, φ = 103°).
- Nudo: bloque redondeado de 0,010 ancho × 0,015 alto × 0,009 grueso, centro y = 1,003, φ = 103°, 0,0045 sobre la tela,
  con una vuelta de cordón marcada en el centro.
- Cordón: sección rectangular de cantos redondos, 0,0045 × 0,0022. Ejes locales del nudo: u hacia delante a lo largo de la
  tela, v hacia arriba, n hacia fuera.

| Elemento | Puntos (u, v, n) en mm, desde el centro del nudo |
| --- | --- |
| Bucle de delante | (−4, 2, 2) (12, 5, 8) (24, 1, 22) (30, −8, 34) (27, −18, 40) (18, −21, 32) (9, −13, 16) (3, −4, 4) |
| Bucle de detrás | (−4, 2, 2) (−13, 6, 8) (−23, 3, 22) (−31, −4, 34) (−30, −13, 40) (−20, −16, 32) (−10, −9, 16) (−3, −4, 4) |
| Cabo de delante | (2, −5, 3) (1, −25, 9) (0, −50, 16) (−2, −75, 20) (−4, −102, 23) |
| Cabo de detrás | (−3, −5, 3) (−13, −22, 12) (−25, −42, 24) (−38, −64, 34) (−48, −86, 43) |

Cabos con extremo recto, sin nudo ni herrete. Largos: 0,104 y 0,112. El remate interior del cordón, por la cara de
dentro, asoma 0,006 bajo el dobladillo, detrás del nudo.

### 4.10 Arrugas del costado
Dos pliegues suaves por lado, por desplazamiento de la tela: (1) de φ = 80°, y = 1,056 a φ = 108°, y = 1,058, con la
cresta en φ = 92°, y = 1,066; alto 0,0015, ancho 0,010. (2) de φ = 55°, y = 1,026 a φ = 85°, y = 1,040; alto 0,001,
ancho 0,010. Cerca del nudo, tres tirantes de 0,012 en abanico hacia delante, alto 0,0005.

### 4.11 Cara de dentro
Franja de 0,012 en el borde de la espalda, el rombo y las piernas (0,008 de la entrepierna), y cara interior en las
aletas y en los 0,015 de arriba de las copas. El resto queda sobre la piel y no se hace.

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Referencia |
| --- | --- | --- | --- |
| tela | (0,0,0) | tela, arrugas | `#3F3F40` (espalda `#3B3B3B`) |
| copas | r | copas, aletas, presillas | `#3F3F40` |
| ribetes | g | ribetes, aros, dobladillos, trabillas | `#393938` |
| metal | b | hebilla `#CBCBCB`, dientes `#A6A9A6`, cursor `#A7A7A6`, tirador `#FBFBFB` | `#CBCBCB` |
| costuras | r+g | costuras, pespuntes, cinta de la cremallera | `#323232` |
| cordones | r+b | lazos | `#3D3D3D` |

Cara de dentro en la lámina: `#191919` (sombra); lleva la zona de su canto. Muestra de tela: `#1B1B1B`. Sin variantes.

## 6. Seguir al cuerpo y presupuesto

- Tela, copas, ribetes, costuras, dientes, cinta y trabillas: pesos y formas de la piel cercana (8 anclas), mapa del cuerpo.
  Sin anclas en los brazos (máscara de tronco); en la braguita, sin cruzar de una pierna a la otra.
- Hebilla: rígida, con la piel del esternón (`UpperChest`/`Chest` según esa piel). Cursor y tirador: rígidos, con la piel
  de (0; 1,06). Lazo: un bloque con la piel de su nudo (`Hips`/`Spine` según esa piel).

| Parte | Vértices | Triángulos |
| --- | --- | --- |
| Tela y arrugas | 6 500 | 12 500 |
| Copas y aletas | 2 600 | 5 000 |
| Cara de dentro | 1 500 | 2 400 |
| Ribetes y dobladillos | 3 200 | 5 200 |
| Aros | 700 | 1 300 |
| Costuras y pespuntes | 4 000 | 5 600 |
| Hebilla, presillas y muescas | 700 | 1 200 |
| Cremallera | 1 300 | 2 000 |
| Trabillas y lazos | 1 600 | 3 000 |
| **Total** | **22 100** (máximo 24 000) | **38 200** |

## 7. Fases de trabajo

1. **Medir el cuerpo**: los puntos del apartado 1 y las alturas de piel de cada tabla.
2. **Tela**: cortes de pierna, aro, espalda y rombo; separación; arrugas.
3. **Copas y aletas**.
4. **Aros, ribetes, dobladillos y cara de dentro**.
5. **Costuras y pespuntes**.
6. **Hebilla, presillas, muescas y cremallera**.
7. **Trabillas y lazos**.
8. **Zonas** en `COLOR_0`.
9. **Pesos, formas y mapa**.
10. **Pack**: `.glb`, `.glb.import`, `.mapa`, `pack.json`; créditos.

## 8. Notas para resolver dudas

- La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.
- No se modela: brillos, grano del cuero, fondo, marcos de los paneles ni la muestra de tela. Para más adelante: el
  acabado mate de cuero y el metal brillante.
- No se ve: el interior completo (se toma liso, del mismo color); la sujeción de detrás de la hebilla (los lados van
  dentro de las presillas); si la cremallera sigue bajo la costura del centro (se toma que acaba en y = 0,985); la unión
  de los cordones por dentro (remate de 0,006); grosor de la tela (el más probable, 0,002, solo visible en los cantos).
- Deducido: la lámina no trae medidas; la escala sale de encajar cintura, pliegue del pecho y entrepierna en el cuerpo.
  El volumen de la copa de la lámina es mayor que el pecho neutro; se usa el contorno de la lámina sobre el pecho real.
- Ambiguo: las vistas de lado y de detrás ponen el canto de la espalda a alturas distintas (px 169 y 155); se usa y = 1,206.
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes de
  decidir. Las decisiones técnicas puede tomarlas libremente.
