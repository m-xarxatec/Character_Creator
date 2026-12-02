# Plano de modelado — Conjunto amarillo cyberdeportivo: top de cuello embudo, mangas abullonadas sueltas y mallas grises con franja

> Conjunto de tres prendas que se ponen por separado: **top** amarillo corto, ceñido, sin hombros (sisa americana
> profunda), con **cuello embudo alto** forrado de rojo y ceñido por una **correa negra con hebilla** plateada,
> **cremallera** delante de arriba abajo, dos **adornos negros en almendra** sobre el pecho, costuras de princesa y
> **bajo de canalé** negro; **mangas** sueltas amarillas, de la parte alta del brazo a la muñeca, muy abullonadas en el
> antebrazo, con **puño de canalé** negro, cremallera en el costado de fuera y un **adorno negro** (disco con ojo, tres
> varillas con bola y puntos); **mallas** gris oscuro de talle alto hasta el tobillo con **franja blanca** en el costado.
> Sale de `planos/conjunto_amarillo_cyberdeportivo.webp`. Parientes: `claude_traje_sexy_neos/` (pack modular de tres
> piezas, top corto de piel recortada con cuello alto forrado y caída bajo el pecho), `claude_bomber/` (`pack_bomber.py`,
> puños y cinturilla de canalé, cremalleras), `claude_leotardo_mangas/` (manga suelta desde el eje del brazo, parámetro
> `t`, `clear_arm`, pesos por `t`), `claude_medias_danza/` (canalé en trapecio), `claude_short_cuero/` (pretina en
> escalón, puente del surco del glúteo, anillas rígidas con la piel de su punto) y `claude_bodysuits/cortes.py`
> (`cut_skin`, `sheet`, `refine_near`). Se siguen las fases del apartado 7 en orden. La revisión visual la hace el
> usuario en el programa.

## 0. Objetivo y entregables

Generar por código un pack **modular** de tres piezas (top, mangas y mallas), cada una con sus zonas de color, que
siguen a la piel con mapa del cuerpo; **18 000 vértices como máximo** el top, 14 000 las mangas y 14 000 las mallas.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_conjunto_amarillo/generar_conjunto_amarillo.py` (`~/.venvs/gamemolde_assets/bin/python`); una función por prenda, como `claude_bomber/pack_bomber.py` |
| Pack | `godot/packs/claude_conjunto_amarillo/` (`top_amarillo.glb`, `mangas_amarillas.glb`, `mallas_franja.glb`, sus `.glb.import` y `.mapa`, `pack.json`) |
| Pieza 1 | id `top_amarillo`, nombre «Top amarillo de cuello embudo»; ranura `ropa_torso`, `cubre: []` |
| Pieza 2 | id `mangas_amarillas`, nombre «Mangas amarillas abullonadas»; ranura `accesorio`, `cubre: []` |
| Pieza 3 | id `mallas_franja`, nombre «Mallas grises con franja blanca»; ranura `ropa_piernas`, `cubre: []` |
| Seguir al cuerpo | `sigue_al_cuerpo: true` en las tres, con `.mapa` |
| Licencia | `CC0-1.0`, autor «GameMolde» |

| Parte | Método | De dónde |
| --- | --- | --- |
| Tronco del top | Piel recortada (cuello a bajo, sin hombros), refinada en los cortes y separada, una cara; tela tensa entre los pechos y caída recta bajo el pecho | `cut_skin`, `sheet`, `refine_near` de `cortes.py`; caída y puente del top de `traje_sexy_neos` |
| Cuello embudo | Superficie en rejilla (φ, altura) con grosor, canto redondo y cara de dentro entera | cuello de `traje_sexy_neos` y `leotardo_mangas` |
| Canalé (bajo del top, puños) | Banda en rejilla (ángulo, altura) con costillas en trapecio | canalé de `medias_danza`; cinturilla y puños de `claude_bomber` |
| Correa y presilla | Tira plana con grosor barrida sobre el cuello | correas de `generar_botas_futuristas.py`; ligas de `short_cuero` |
| Hebilla, cursores y tiradores | Barridos de sección cuadrada redondeada por un contorno; cajas redondeadas | anillas de `short_cuero`; cursor de `claude_bomber` |
| Cremalleras | Tira de cinta con dientes en relieve barrida sobre la tela | cremalleras de `claude_bomber` y `claude_traje` |
| Adornos negros | Parches con grosor (rejilla en uv con el borde ajustado al contorno, con agujero) | triángulo de `traje_sexy_neos`; parches de `traje_top` |
| Mangas | Superficie paramétrica (t, ψ) alrededor del eje del brazo con radio por tabla, frunces por desplazamiento | manga de `leotardo_mangas` (`clear_arm`); mangas anchas de `claude_bomber` |
| Costuras, cordones y franja | Tiras finas barridas sobre la tela | costuras de `traje_futurista`; ribetes de `vestido_mangas_3` |
| Mallas | Piel recortada de la cintura al tobillo y separada, una cara, sin alisar; puente en el surco del glúteo | `cut_skin`, `sheet` de `cortes.py`; `generar_shorts.py` de `claude_bomber`; surco de `short_cuero` |
| Cinturilla de las mallas | Hoja aparte de la piel, separada más que la tela, con escalón y canto redondo | pretina de `short_cuero` |

## 1. Ejes, puntos del cuerpo y medidas generales

Metros; Y arriba; el personaje mira a +Z; +X es su izquierda. Todo se da para el lado izquierdo (+X); el derecho es su
reflejo en x. Alturas desde el suelo.

- **φ (tronco y cuello)**: ángulo alrededor del eje vertical x = 0, z = 0,025; 0° delante, 90° costado izquierdo, 180°
  detrás.
- **t (brazo)**: 0 en el hombro, 1 en el codo, 2 en la muñeca, lineal en cada tramo.
- **ψ (brazo)**: ángulo alrededor del eje del brazo; 90° hacia fuera (+X proyectado perpendicular al eje), 0° la
  perpendicular al eje y a la de fuera que apunta a +Z (delante), 180° detrás, 270° hacia el tronco.
- **θ (pierna)**: ángulo alrededor del centro de la rodaja de la pierna a esa altura; 0° delante, 90° por fuera (+X),
  180° detrás, 270° por dentro.

Cada punto (φ, y), (t, ψ) o (θ, y) se proyecta sobre la piel y se separa su holgura.

| Punto medido en `cuerpo.glb` | Valor |
| --- | --- |
| Alto del cuerpo | 1,659 |
| Mentón por debajo (x = 0) | y = 1,428, z = 0,081 |
| Cara delante, z en y = 1,44 / 1,47 / 1,50 | 0,131 / 0,148 / 0,154 |
| Nuca, z en y = 1,44 / 1,47 / 1,50 | −0,017 / −0,014 / −0,017 |
| Cuello, media anchura en y = 1,38 / 1,41 / 1,44 / 1,47 | 0,086 / 0,074 / 0,053 / 0,052 |
| Radio del cuello desde el eje, y = 1,41: φ = 0 / 60 / 90 / 120 / 180 | 0,051 / 0,050 / 0,066 / 0,079 / 0,054 |
| Axila (costado) | y = 1,232 |
| Pecho, punto más saliente | y = 1,205, x = 0,074, z = 0,152 |
| Pliegue bajo el pecho | y = 1,165 |
| Media anchura del tronco, y = 1,20 / 1,165 / 1,14 / 1,10 / 1,06 / 1,03 / 1,00 | 0,150 / 0,136 / 0,132 / 0,128 / 0,124 / 0,129 / 0,136 |
| Centro delante, z en y = 1,20 / 1,10 / 1,03 / 1,00 | 0,138 / 0,139 / 0,134 / 0,136 |
| Centro detrás, z en y = 1,165 / 1,06 / 1,03 / 1,00 | −0,045 / −0,037 / −0,039 / −0,046 |
| Hombro, codo, muñeca (ejes del brazo) | (0,170, 1,320, 0,019), (0,331, 1,140, 0,020), (0,453, 1,016, 0,183) |
| Radio del brazo desde el eje, t = 0,30 / 0,50 / 0,70 / 1,00 / 1,30 / 1,60 / 1,90 / 2,00 | 0,047 / 0,042 / 0,044 / 0,037 / 0,036 / 0,030 / 0,024 / 0,022 |
| Entrepierna (x = 0) | y = 0,783, z = 0,010 |
| Pliegue del glúteo en el centro | y = 0,800 (z = −0,030) |
| Pierna, x de / a y z de / a, en y = 0,70 | 0,028 / 0,189; −0,038 / 0,115 |
| En y = 0,60 | 0,072 / 0,185; −0,027 / 0,114 |
| En y = 0,50 (rodilla) | 0,080 / 0,188; −0,017 / 0,099 |
| En y = 0,40 (pantorrilla) | 0,109 / 0,206; −0,046 / 0,066 |
| En y = 0,30 | 0,115 / 0,165; −0,027 / 0,059 |
| En y = 0,20 | 0,139 / 0,167; −0,006 / 0,051 |
| En y = 0,12 (tobillo, lo más estrecho) | 0,160 / 0,182; 0,010 / 0,055 |

**Escala de la lámina**: la lámina no trae cabeza ni medidas y sus proporciones son de figurín (piernas largas, cintura
estrecha). Las alturas se encajan sobre el cuerpo con tres puntos por prenda: top (fila 2, panel 1) canto de abajo del
cuello en el costado px 470 → y = 1,404, punto del pecho px 545 → 1,205, bajo del canalé px 615 → 1,060
(0,0022 m/px); mangas (fila 1, panel 3) boca px 115 → t = 0,35 y bajo del puño px 388 → t = 2,06; mallas (fila 1,
panel 1) entrepierna px 175 → 0,783 y bajo px 383 → 0,105. Los anchos se miden sobre la piel, no en la lámina.

| Medida general | Valor |
| --- | --- |
| Top: del canto de arriba del cuello detrás al bajo del canalé | 0,440 (y = 1,500 a 1,060) |
| Top: canalé del bajo, alto | 0,040 (y = 1,060 a 1,100) |
| Cuello: alto delante / costado / detrás | 0,038 / 0,058 / 0,079 |
| Cuello: radio de fuera arriba (desde el eje) | 0,085 (0,080 detrás) |
| Correa: alto / grueso | 0,018 / 0,0025 |
| Hebilla: fuera × fuera / sección | 0,028 × 0,026 / 0,0035 |
| Adorno del pecho (almendra): largo × alto | 0,088 × 0,034 |
| Manga: de la boca al bajo del puño | t = 0,35 a 2,06 |
| Manga: radio máximo (desde el eje) | 0,100 en t = 1,50 |
| Puño de la manga: largo | t = 1,88 a 2,06 (0,040) |
| Disco del adorno de la manga: diámetro | 0,090 |
| Mallas: de la cinturilla al bajo, en el costado | y = 1,020 a 0,105 |
| Mallas: cinturilla, alto | 0,045 (y = 1,020 a 0,975 en el costado) |
| Franja: ancho / alto | 0,007 / 0,0012 |

| Zona | Holgura a lo de debajo |
| --- | --- |
| Tronco del top a la piel | 0,0025 (los cantos bajan a 0,0010) |
| Delantero del top bajo el pecho | recto desde el punto del pecho hasta el canto de arriba del canalé; nunca a menos de 0,0025 |
| Entre los pechos | tela tensa: z no menor que la recta entre los dos pechos (puente) |
| Cuello, cara de dentro a la piel | 0,004 abajo; ≥ 0,015 arriba; ≥ 0,010 al mentón y a la cara |
| Canalé del bajo del top a la piel | 0,0030 (cara de dentro) |
| Correa sobre el cuello | 0,0015 |
| Hebilla sobre la correa | centro de la sección a 0,0030 de la correa |
| Adornos negros sobre la tela | 0,0012 |
| Cremallera sobre la tela | 0,0010 (cinta), dientes 0,0018 |
| Costuras / cordones sobre la tela | 0,0006 / 0,0010 |
| Manga, boca (t = 0,35) a la piel | 0,004 |
| Manga a la piel del brazo y de la mano | ≥ 0,005 en todo el abullonado (`clear_arm`) |
| Manga al costado del tronco | ≥ 0,010 |
| Puño de la manga a la piel | 0,0050 (cara de dentro) |
| Mallas a la piel | 0,0020; 0,0025 en los 0,010 del bajo |
| Mallas entre los glúteos | puente: la costura queda 0,006 por debajo de la recta entre los dos glúteos |
| Mallas en la ingle y la entrepierna | 0,0020, sin alisar |
| Cinturilla de las mallas a la piel | 0,0035 (escalón de 0,0012 sobre la tela en su canto de abajo) |
| Franja sobre la tela | 0,0012 |

## 2. Lectura de la referencia

| Panel | Sirve para |
| --- | --- |
| Fila 1, paneles 1 a 5 (top con mangas) | Delante, tres cuartos, lado, detrás y lado: hombros al aire entre el top y la boca de la manga, abullonado, cremallera de la manga, adornos de la manga |
| Fila 1, paneles 6 a 9 (mallas) | Delante, tres cuartos, detrás y lado: talle alto, cinturilla, franja en el costado de la cinturilla al tobillo |
| Fila 2, paneles 1 a 5 (top sin mangas) | Sisa americana, cuello embudo con forro rojo visto desde arriba, correa y hebilla delante, almendras del pecho, costuras de princesa, costura del centro de la espalda, canalé del bajo |
| Fila 2, paneles 6 a 9 (manga suelta) | Contorno de la manga, cremallera de la boca a medio antebrazo con el tirador abajo, disco, varillas, puntos, costura de detrás, puño |
| Fila 3, paneles 1 a 4 (mallas) | Las mismas vistas de las mallas a otra escala |
| Fila 3, detalles | Hebilla con presilla, cursor y tirador de la cremallera, forro rojo del cuello, canalé, cremallera junto al disco, franja, costura de la entrepierna |
| Fila 3, dibujos planos | Despiece del top (cuello en pie), de las mallas (cinturilla, costura central detrás) y de la manga (copa estrecha, disco y puntos, costura) |
| Paleta | Amarillo `#F5B62B`, rojo `#C0262C`, gris oscuro `#3A3A3C`, blanco roto `#ECE8DF`; muestras: tela amarilla lisa, canalé negro, tejido negro perforado |

Estilo: deportivo y ceñido, cantos limpios; amarillo saturado con negro y plata; mallas mate.

## 3. Lista de partes

| N.º | Prenda | Nombre | Descripción | Zona | Sigue a |
| --- | --- | --- | --- | --- | --- |
| 1 | top | tronco | Corto, ceñido, sin hombros, del cuello al canalé | tela | piel |
| 2 | top | cara de dentro | Franja interior junto a las sisas | tela | piel |
| 3 | top | cuello | Embudo alto inclinado | tela | piel de cuello y hombros |
| 4 | top | forro del cuello | Cara de dentro del cuello | forro | piel de cuello y hombros |
| 5 | top | canalé del bajo | Banda acanalada en todo el bajo, abierta en la cremallera | canalé | piel |
| 6 | top | cordones | Canto de las sisas y canto de abajo del cuello entre las sisas | tela | piel |
| 7 | top | costuras | Princesa delante (2), princesa detrás (2), centro detrás, costados (2), unión del canalé | tela | piel |
| 8 | top | cremallera | Cinta con dientes en el centro de delante, del canto del cuello al bajo | metal | piel |
| 9 | top | cursor y tirador | Arriba de la cremallera | metal | rígida, con la piel de su punto |
| 10 | top | correa | Banda alrededor del cuello | correa | piel de cuello y hombros |
| 11 | top | presilla | Lazo pequeño que sujeta la punta de la correa | correa | piel de cuello y hombros |
| 12 | top | hebilla | Marco con barra y lengüeta, delante | metal | rígida, con la piel de su punto |
| 13 | top | almendras (2) | Adorno negro sobre cada pecho | adorno | piel |
| 14 | mangas | manga (2) | Tubo abullonado de t = 0,35 a 1,88, con frunces junto al puño | tela | piel del brazo |
| 15 | mangas | cara de dentro (2) | Franja interior en la boca | tela | piel del brazo |
| 16 | mangas | cordón de la boca (2) | Canto de la boca | tela | piel del brazo |
| 17 | mangas | costura (2) | Costura de detrás de la manga | tela | piel del brazo |
| 18 | mangas | puño (2) | Canalé de t = 1,88 a 2,06 | puño | piel del antebrazo |
| 19 | mangas | cremallera (2) | De la boca a t = 1,30, por fuera y detrás | metal | piel del brazo |
| 20 | mangas | cursor y tirador (2) | Abajo de la cremallera de la manga | metal | rígida, con la piel de su punto |
| 21 | mangas | adorno (2) | Disco con ojo, tres varillas con bola y cinco puntos | adorno | piel del brazo |
| 22 | mallas | tela | De la cinturilla al tobillo, con la entrepierna | tela | piel |
| 23 | mallas | cinturilla | Banda ancha de talle alto | cinturilla | piel |
| 24 | mallas | cara de dentro | Franja interior en la boca de la cinturilla y en los bajos | zona de su canto | piel |
| 25 | mallas | cordones del bajo (2) | Canto del bajo | tela | piel |
| 26 | mallas | costuras | Unión de la cinturilla, centro detrás, entrepierna | tela | piel |
| 27 | mallas | franjas (2) | Tira blanca en el costado de la cinturilla al bajo | franja | piel |

## 4. Especificación de cada parte

### 4.1 Tronco del top (tela)

Piel recortada a 0,0025, una cara, normales de la piel; rango de alturas 1,09–1,43. Arriba, la tela se mete 0,006 bajo
el canto de abajo del cuello (4.3) en φ < 55° y φ > 125°; entre esos ángulos el cuello asienta sobre la piel y la tela no
llega (hombro al aire). Abajo, la tela se mete 0,006 bajo el canto de arriba del canalé (y = 1,100).

**Sisa americana** (canto de la tela, con su cordón; curva cerrada que pasa por debajo de la axila):

| Sisa delante, \|x\| | 0,075 | 0,090 | 0,105 | 0,120 | 0,132 | 0,140 |
| --- | --- | --- | --- | --- | --- | --- |
| y | 1,391 (base del cuello, φ = 55°) | 1,360 | 1,330 | 1,295 | 1,260 | 1,225 |

| Sisa detrás, \|x\| | 0,070 | 0,085 | 0,100 | 0,115 | 0,127 | 0,138 |
| --- | --- | --- | --- | --- | --- | --- |
| y | 1,413 (base del cuello, φ = 125°) | 1,375 | 1,335 | 1,300 | 1,265 | 1,225 |

Fondo de la sisa: curva en U con el punto más bajo en el costado (φ = 95°, y = 1,205), que une los dos últimos puntos de
las tablas con radio 0,018.

**Caída del delantero**: en el delantero (φ < 75°) y bajo y = 1,205, la tela no entra en el pliegue bajo el pecho: cada
columna baja recta (en z) desde su punto más saliente hasta el canto de arriba del canalé; si la piel más la holgura queda
por fuera, manda la piel. Entre los dos pechos (|x| < 0,074, y de 1,15 a 1,26), tela tensa (puente): la cremallera queda
recta en z = 0,149 en ese tramo.

Pasos: (1) canto de abajo del cuello por la tabla de 4.3 con la tela 0,006 por dentro; (2) sisas por las tablas;
(3) `refine_near` en las sisas y el bajo, recorte y bordes alisados; (4) puente y caída del delantero como
desplazamiento de los vértices.

### 4.2 Cara de dentro del tronco (tela)

Segunda cara a 0,0010 hacia la piel, solo en una franja de 0,012 junto a cada sisa (se ve por la sisa). El resto no se
ve: no se hace.

### 4.3 Cuello (tela) y forro (forro)

Banda cerrada en rejilla de 64 columnas (φ) × 10 filas, inclinada (más baja delante, por el mentón), que se abre hacia
arriba como un embudo. Radios desde el eje (0, 0,025); si la piel más la holgura supera el radio, manda la piel más la
holgura.

| φ | 0° | 30° | 60° | 90° | 120° | 150° | 180° |
| --- | --- | --- | --- | --- | --- | --- | --- |
| y abajo | 1,380 | 1,384 | 1,393 | 1,404 | 1,413 | 1,419 | 1,421 |
| y arriba | 1,418 | 1,424 | 1,440 | 1,462 | 1,482 | 1,495 | 1,500 |
| Radio de fuera, abajo (piel + 0,004 + 0,003) | 0,058 | 0,060 | 0,061 | 0,077 | 0,090 | 0,069 | 0,064 |
| Radio de fuera, arriba | 0,085 | 0,085 | 0,085 | 0,085 | 0,085 | 0,082 | 0,080 |

Perfil de cada columna: recto de abajo a arriba entre los dos radios. Delante el canto de arriba queda en y = 1,418,
0,010 bajo el mentón (1,428): la lámina dibuja el cuello más alto delante porque no lleva cabeza; con la cabeza no cabe.

Grosor 0,0030: cara de fuera amarilla (tela), canto de arriba redondo en 3 filas (tela) y cara de dentro entera roja
(forro, se ve por la boca). La línea entre tela y forro va justo en el canto de arriba, por dentro. Canto de abajo: en
φ < 55° y φ > 125° pisa la tela del tronco 0,006 (no se ve); entre 55° y 125° queda libre sobre la piel del hombro, con
su canto redondo y el cordón de 4.6. Costura vertical del centro de detrás, de canto a canto (4.7).

### 4.4 Canalé del bajo del top (canalé)

Banda en rejilla de ángulo (φ) × altura, de y = 1,060 a 1,100 en toda la vuelta, abierta en el centro de delante
(|x| ≤ 0,005, donde pasa la cremallera). Cara de dentro a 0,0030 de la piel; grosor 0,0030; canto de abajo redondo
(radio 0,0015) y vuelta por dentro de 0,006 (se ve desde abajo); el canto de arriba pisa la tela con un escalón de
0,0015. Costillas verticales en trapecio, 140 en la vuelta (0,0057 entre costillas), 0,0008 de alto, como el canalé de
las medias de danza.

### 4.5 Cremallera (metal), cursor y tirador (metal)

- **Cremallera**: cinta de 0,010 de ancho (0,005 a cada lado de x = 0) a 0,0010 sobre la tela, del canto de arriba del
  cuello (y = 1,418, donde da la vuelta 0,003 por dentro) al canto de abajo del canalé (1,060). Por el centro, dientes
  en relieve: fila de bloques de 0,004 × 0,0025 a lo largo, 0,0018 sobre la tela, alternos a cada lado del eje
  (cremallera dentada, como en el detalle). Pasa por debajo de la correa y de la hebilla.
- **Cursor**: caja redondeada de 0,009 de ancho × 0,010 de alto × 0,003, centrada en x = 0, de y = 1,406 a 1,416,
  sobre la cinta.
- **Tirador**: lengüeta plana redondeada de 0,008 × 0,020 × 0,0015 con un hueco de 0,004 × 0,008 en su mitad de abajo;
  cuelga del cursor por delante de la hebilla, 0,0020 por fuera de ella.

### 4.6 Cordones del top (tela)

Cordón de sección redonda de 0,0030 de ancho y 0,0015 de alto en el propio canto de cada sisa (vuelta entera, de la
base del cuello delante a la de detrás) y en el canto de abajo libre del cuello (φ = 55° a 125°).

### 4.7 Costuras del top (tela; tiras de 0,0012 de ancho y 0,0006 de alto)

| Costura | Recorrido |
| --- | --- |
| Princesa delante | (\|x\| = 0,130, y = 1,280) en la sisa → (0,105, 1,235) → (0,082, 1,190) → (0,068, 1,140) → (0,066, 1,100), por fuera de la almendra |
| Princesa detrás | (0,127, y = 1,290) en la sisa → (0,095, 1,220) → (0,076, 1,160) → (0,072, 1,100) |
| Centro detrás | x = 0, de y = 1,500 (canto del cuello, por fuera) a 1,100 |
| Costado | φ = 95°, del fondo de la sisa (1,205) a 1,100 |
| Unión del canalé | todo el canto de arriba del canalé, al pie del escalón |

### 4.8 Correa (correa) y presilla (correa)

- **Correa**: tira plana de 0,018 de alto × 0,0025 de grueso alrededor del cuello, a 0,0015 de su cara de fuera, con
  cantos redondeados (radio 0,0008). Su línea de centro va a 0,42 del alto del cuello desde abajo en cada φ (y = 1,396
  delante, 1,427 en el costado, 1,454 detrás): sigue la inclinación del cuello. Vuelta entera; delante pasa por la barra
  de la hebilla (4.9) con una presilla de 0,006 por dentro del marco.
- **Punta**: tras la hebilla, la correa sigue 0,034 hacia +X por encima de la vuelta (0,0025 más afuera) y acaba en punta
  redondeada (radio 0,009).
- **Presilla**: lazo de 0,007 de ancho que abraza las dos capas de la correa a 0,022 del centro de la hebilla hacia +X;
  0,0015 de grueso.

### 4.9 Hebilla (metal)

Marco rectangular de 0,028 de ancho × 0,026 de alto por fuera, sección cuadrada de 0,0035 con cantos redondeados,
esquinas de radio 0,004; centrado en x = 0, y = 1,396, en el plano tangente al cuello; centro de la sección a 0,0030
de la correa. Barra vertical en el centro del marco (donde da la vuelta la correa) y lengüeta de 0,0025 de sección que
sale de la barra hacia −X hasta el marco. Rígida.

### 4.10 Almendras del pecho (adorno)

Parche plano con grosor de 0,0012 sobre la tela, una por pecho, en forma de almendra con las dos puntas afiladas
(radio 0,0015), canto redondeado 0,0006. Punta de dentro en (|x| = 0,022, y = 1,212), punta de fuera en (0,110, 1,232);
alto máximo 0,034 en |x| = 0,064 (canto de arriba y = 1,240, de abajo 1,206); el canto de arriba más curvo que el de
abajo. Rejilla en uv con el borde ajustado al contorno.

### 4.11 Manga (tela)

Superficie paramétrica en rejilla de 64 columnas (ψ) × 48 filas (t), de t = 0,35 (boca) a t = 1,88 (unión con el
puño), alrededor del eje del brazo. Radio desde el eje (cara de fuera):

| t | 0,35 | 0,55 | 0,80 | 1,00 | 1,25 | 1,50 | 1,70 | 1,82 | 1,88 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Radio | piel + 0,004 | 0,058 | 0,072 | 0,085 | 0,096 | 0,100 | 0,092 | 0,068 | piel + 0,008 |

- La boca (t = 0,35) es perpendicular al eje del brazo; entre la boca y el hombro queda la piel al aire.
- El centro del abullonado se desplaza 0,010 hacia fuera (ψ = 90°) de t = 1,00 a 1,82, con el máximo en t = 1,50.
- **Frunces junto al puño**: 12 pliegues de t = 1,70 a 1,88, valle de 0,006 hacia dentro, crestas en ψ = 0°, 30°, 60°…,
  su hondura crece de 0 en t = 1,70 a máxima en t = 1,88.
- Tras construir, `clear_arm`: ningún punto de la piel del brazo ni de la mano queda a menos de 0,005 por dentro; y a
  ≥ 0,010 del costado del tronco.
- Grosor visible solo en la boca (lo da el cordón); una cara.

### 4.12 Cara de dentro de la manga (tela)

Segunda cara a 0,0010 hacia dentro, en una franja de 0,012 junto a la boca (se ve por la boca). El resto no se ve.

### 4.13 Cordón de la boca (tela) y costura de la manga (tela)

- **Cordón**: sección redonda de 0,0030 de ancho y 0,0015 de alto en el canto de la boca, vuelta entera.
- **Costura**: tira de 0,0012 × 0,0006 en ψ = 200°, de la boca a la unión con el puño (la de detrás del despiece).

### 4.14 Puño (puño)

Banda de canalé de t = 1,88 a 2,06, perpendicular al antebrazo; cara de dentro a 0,0050 de la piel (radio de fuera
0,033 arriba a 0,030 abajo); grosor 0,0030; canto de abajo redondo con vuelta por dentro de 0,006; arriba recoge los
frunces de la manga, que se meten 0,005 por debajo. Costillas en trapecio, 48 en la vuelta, 0,0008 de alto.

### 4.15 Cremallera de la manga (metal), cursor y tirador (metal)

- **Cremallera**: cinta de 0,009 de ancho a 0,0010 sobre la tela, centrada en ψ = 120°, de la boca (t = 0,35, donde da
  la vuelta 0,003 por dentro) a t = 1,30; dientes como en 4.5 (bloques de 0,0035 × 0,0022, 0,0018 sobre la tela).
- **Cursor**: caja redondeada de 0,008 × 0,009 × 0,003 en el extremo de abajo (t = 1,28 a 1,30).
- **Tirador**: lengüeta de 0,007 × 0,018 × 0,0015 con hueco de 0,0035 × 0,007, que cuelga del cursor hacia la muñeca,
  apoyada a 0,0015 sobre la tela.

### 4.16 Adorno de la manga (adorno)

Parches planos con grosor de 0,0012 sobre la tela, cantos redondeados 0,0006. Coordenadas locales sobre la superficie
de la manga, con origen en el centro del disco: `w` a lo largo de la vuelta (positivo hacia ψ creciente, es decir, hacia
fuera desde delante) y `s` a lo largo del eje (positivo hacia el hombro). Centro del disco en t = 1,62, ψ = 45°. La
manga derecha es el reflejo de la izquierda.

- **Disco**: círculo de 0,090 de diámetro con un **ojo** recortado en el centro (la tela se ve por él): almendra de
  0,032 de largo (a lo largo de `w`) × 0,020 de alto, puntas de radio 0,0015.
- **Varillas** (3): tiras de 0,007 de ancho que salen del borde del disco hasta 0,030 fuera de él, cada una acabada en
  una **bola** (círculo de 0,016 de diámetro). Direcciones en el plano (w, s): 45° (arriba y hacia fuera), 135° (arriba y
  hacia el tronco) y 225° (abajo y hacia el tronco).
- **Puntos** (5): círculos sobre el disco; centro (w, s) y diámetro: (−0,040, 0,075) 0,016; (−0,012, 0,085) 0,010;
  (0,012, 0,092) 0,008; (0,035, 0,080) 0,012; (0,060, 0,050) 0,018.
- Cada parche, rejilla en uv con el borde ajustado al contorno; el disco con su agujero.

### 4.17 Tela de las mallas (tela)

Piel del tronco y de las piernas recortada por la cinturilla (canto de abajo, 4.18) y por el bajo, una cara, separada
0,0020 (0,0025 en los 0,010 del bajo), **sin alisar** en la ingle y las piernas. Solo en el surco del glúteo hace puente:
la costura central queda 0,006 por debajo de la recta entre los dos glúteos, colgada de ellos.

- **Bajo**: plano horizontal y = 0,105 en toda la vuelta de cada pierna (sobre el tobillo, por encima del maléolo).
- **Entrepierna**: tela continua de una pierna a la otra (|x| ≤ 0,020) en y = 0,783 a 0,788.
- La tela se mete 0,006 bajo el canto de abajo de la cinturilla.

### 4.18 Cinturilla de las mallas (cinturilla)

Hoja aparte de la piel del tronco entre dos curvas por φ, a 0,0035 de la piel, con canto de arriba redondeado (radio
0,0018) y canto de abajo en escalón redondeado de 0,0012 sobre la tela. Simétrica en x.

| φ | 0° | 45° | 90° | 135° | 180° |
| --- | --- | --- | --- | --- | --- |
| y canto de arriba | 1,015 | 1,017 | 1,020 | 1,023 | 1,025 |
| y canto de abajo | 0,970 | 0,972 | 0,975 | 0,978 | 0,980 |

### 4.19 Cara de dentro de las mallas

Franja de 0,008 por dentro de la boca de la cinturilla (zona cinturilla, se ve desde arriba) y de 0,006 por dentro de
cada bajo (zona tela). El resto queda sobre la piel y no se hace.

### 4.20 Cordones del bajo (tela) y costuras de las mallas (tela)

- **Cordón del bajo**: sección redonda de 0,0025 de ancho y 0,0012 de alto en el canto de cada bajo.
- **Costuras** (tiras de 0,0012 × 0,0006): unión de la cinturilla (todo su canto de abajo, al pie del escalón); centro
  detrás (x = 0, de y = 0,980 a la entrepierna, con el hundimiento del puente); entrepierna (refuerzo en rombo, como el
  detalle: de (0, 0,815) delante a (±0,020, 0,786) y a (0, 0,800) detrás, por la tela de la entrepierna).

### 4.21 Franjas (franja)

Tira plana de 0,007 de ancho × 0,0012 de alto sobre la tela, cantos redondeados (radio 0,0005), una por lado. Recorrido:
del canto de abajo de la cinturilla en φ = 95° (y = 0,975), baja por el costado de la cadera hasta y = 0,800 y sigue por
θ = 90° de la pierna hasta el bajo (y = 0,105), en un solo trazo suave (sin quiebro en la unión cadera-pierna). Termina
0,002 sobre el cordón del bajo.

## 5. Zonas de color

| Prenda | Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- | --- |
| top | tela | (0,0,0) | 1, 2, 3, 6, 7 | `#F5B62B` |
| top | canalé | r | 5 | `#2B2B2D` |
| top | forro | g | 4 | `#C0262C` |
| top | correa | b | 10, 11 | `#1F1F21` |
| top | metal | r+g | 8, 9, 12 | `#A7A7A5` |
| top | adorno | r+b | 13 | `#2E2E30` |
| mangas | tela | (0,0,0) | 14, 15, 16, 17 | `#F5B62B` |
| mangas | puño | r | 18 | `#2B2B2D` |
| mangas | adorno | g | 21 | `#2E2E30` |
| mangas | metal | b | 19, 20 | `#A7A7A5` |
| mallas | tela | (0,0,0) | 22, 25, 26 y cara de dentro de los bajos | `#3A3A3C` |
| mallas | cinturilla | r | 23 y cara de dentro de su boca | `#353537` |
| mallas | franja | g | 27 | `#ECE8DF` |

La lámina no trae variantes de color.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**:
  - Top: tronco, cara de dentro, canalé, cordones, costuras, cremallera y almendras, de la piel cercana; cuello, forro,
    correa y presilla, de la piel más cercana de cuello y hombros, sin cabeza; hebilla, cursor y tirador, rígidos, cada uno
    como un bloque con los pesos de la piel de su centro (`Neck` / `UpperChest` según esa piel).
  - Mangas: por t: `LeftUpperArm` hasta t = 0,90, mezcla lineal con `LeftLowerArm` de 0,90 a 1,10, `LeftLowerArm` desde
    1,10; en el puño, mezcla con `LeftHand` de 0 en t = 1,95 a 0,3 en t = 2,06. Adorno, cremallera y costura, los de su
    punto de la manga. Cursor y tirador, rígidos con los pesos de su punto. La derecha, con los huesos `Right*`.
  - Mallas: de la piel cercana; máscara por lado: lo de x > 0,02 solo con anclas de la pierna o cadera izquierda y lo de
    x < −0,02 con las de la derecha (sin cruzar en la entrepierna); franjas, solo con anclas de su lado.
- **Formas**: mapa con `sud.nearest_skin(..., 8, máscara)`. Top: tronco sin brazos; cuello y hombros sin cabeza para el
  cuello, el forro, la correa y la presilla; piezas rígidas, las anclas de la piel de su centro. Mangas: cada fila de la
  manga cuelga de la piel del brazo más cercana a su t con su altura sobre ella (sigue al brazo si engorda), como el
  leotardo con mangas; puño, piel del antebrazo. Mallas: piel de cadera, entrepierna y piernas con la máscara de lado.

| Prenda | Parte | Vértices | Triángulos |
| --- | --- | --- | --- |
| top | Tronco | 5 200 | 9 900 |
| top | Cara de dentro | 400 | 600 |
| top | Cuello y forro | 1 900 | 3 600 |
| top | Canalé del bajo | 2 600 | 4 800 |
| top | Cordones | 900 | 1 400 |
| top | Costuras | 1 300 | 1 900 |
| top | Cremallera | 1 500 | 2 600 |
| top | Cursor y tirador | 200 | 360 |
| top | Correa y presilla | 900 | 1 600 |
| top | Hebilla | 450 | 880 |
| top | Almendras (2) | 300 | 500 |
| **top** | **Total** | **15 650 (máximo 18 000)** | **28 140** |
| mangas | Manga (2) | 6 300 | 12 300 |
| mangas | Cara de dentro (2) | 520 | 760 |
| mangas | Cordón de la boca (2) | 400 | 640 |
| mangas | Costura (2) | 500 | 760 |
| mangas | Puño (2) | 2 400 | 4 400 |
| mangas | Cremallera (2) | 1 000 | 1 700 |
| mangas | Cursor y tirador (2) | 300 | 520 |
| mangas | Adorno (2) | 1 400 | 2 300 |
| **mangas** | **Total** | **12 820 (máximo 14 000)** | **23 380** |
| mallas | Tela | 7 400 | 14 300 |
| mallas | Cinturilla | 1 600 | 3 000 |
| mallas | Cara de dentro | 500 | 800 |
| mallas | Cordones del bajo (2) | 400 | 640 |
| mallas | Costuras | 700 | 1 000 |
| mallas | Franjas (2) | 1 800 | 3 200 |
| **mallas** | **Total** | **12 400 (máximo 14 000)** | **22 940** |

## 7. Fases de trabajo

1. **Medir el cuerpo**: puntos del apartado 1, radios del cuello, eje y radios de cada brazo de t = 0,30 a 2,06, centros
   de las rodajas de la pierna de y = 0,10 a 0,80.
2. **Pieza principal**: tronco del top (4.1) con sisas, puente y caída, y su cara de dentro (4.2); manga (4.11) con
   `clear_arm` y su cara de dentro (4.12); tela de las mallas (4.17).
3. **Partes secundarias**: cuello y forro (4.3), canalé del bajo (4.4), puño (4.14), cinturilla de las mallas (4.18) y su
   cara de dentro (4.19).
4. **Detalles**: cremalleras, cursores y tiradores (4.5, 4.15), cordones y costuras (4.6, 4.7, 4.13, 4.20), correa,
   presilla y hebilla (4.8, 4.9), almendras (4.10), adorno de la manga (4.16) y franjas (4.21).
5. **Zonas**: marcar `COLOR_0` de cada prenda según el apartado 5.
6. **Pesos y formas**: apartado 6 y `mapa.write_map` por prenda.
7. **Pack**: tres `.glb` con su `.glb.import` y `.mapa`, `pack.json` con las tres piezas, créditos, tamaño y fila de
   `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: brillos, sombras, fondo, marcos de los paneles, muestras de color y de tela ni los dibujos planos.
  Para más adelante: el tejido perforado de la muestra negra (se toma como tejido de las mallas; hoy, liso), el brillo
  metálico de hebilla, cursores y dientes.
- **Licencias**: la lámina no trae logotipos ni marcas. El adorno de la manga (disco con ojo, varillas y puntos) y las
  almendras del pecho se tratan como adornos geométricos genéricos.
- **Medidas que el cuerpo obliga a ajustar**:
  - Cuello: la lámina lo dibuja igual de alto delante que detrás porque no lleva cabeza; con la cabeza, delante choca con
    el mentón (y = 1,428). Se inclina: 1,418 delante, 1,500 detrás, y se abre a 0,085 de radio para no tocar la cara.
  - Correa y hebilla: con el cuello bajo delante (0,038), la hebilla (0,026) ocupa casi todo el alto; el tirador de la
    cremallera cuelga por delante de la hebilla.
  - Proporciones de figurín (cintura estrecha, piernas largas): las alturas se encajan con los puntos del apartado 1 y los
    anchos salen de la piel.
- **Deducido porque no se veía**:
  - Mano y fin de la manga: la lámina no dibuja manos; el puño acaba en t = 2,06, sobre la muñeca.
  - Cierre de las mallas y de la cinturilla: no se ve; sin cierre.
  - Costura de debajo del brazo del top y de dentro de la pierna de las mallas: no se ven; no se hacen.
  - Cara de dentro del canalé y de la cinturilla: solo la vuelta que se ve desde abajo o desde arriba.
- **Ambiguo en la lámina**:
  - Mangas unidas al top o sueltas: la fila 2 las dibuja aparte y entre la boca de la manga y la sisa se ve la piel del
    hombro. Son una prenda aparte (ranura `accesorio`).
  - Tirador de la cremallera del top: el detalle lo muestra grande, pero las vistas no dicen si está arriba o abajo. Se
    toma arriba (cremallera cerrada), colgando delante de la hebilla.
  - Mancha naranja tras el cursor en el detalle: se toma como reflejo del forro rojo; no es una zona.
  - Lado de la punta de la correa: el detalle la lleva hacia un lado; se toma hacia +X con la presilla a 0,022.
  - Dirección de las varillas del adorno de la manga: se leen en la manga de la izquierda de la lámina (derecha del
    personaje) y se reflejan para la otra; la tercera varilla de la otra manga no se distingue bien.
  - Ojo del disco: en las vistas es una almendra horizontal; en el despiece, un ocho. Se sigue la vista.
  - Franja de las mallas: en la vista de lado parece empezar en el canto de arriba; en las de delante, bajo la
    cinturilla. Se toma bajo la cinturilla.
  - Mallas de la fila 3: las mismas que las de la fila 1 a otra escala; no son otra prenda.
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes de
  decidir. Las decisiones técnicas puede tomarlas libremente.
