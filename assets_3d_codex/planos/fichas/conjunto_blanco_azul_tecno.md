# Plano de modelado — Conjunto blanco y azul tecno: chaqueta corta de cuello embudo, arnés de tirantes, body y mallas con líneas cian

> Conjunto de cuatro prendas que se ponen por separado: **chaqueta corta** blanca hasta bajo el pecho, con **cuello
> embudo** alto forrado de azul, **mangas abullonadas** muy anchas con **puño de canalé** azul, parches azul claro en
> la parte alta de la manga y un **clip** de plástico en el costado de fuera; **arnés** de correas azul marino con
> franjas azul claro (dos tirantes por los hombros con hebilla corrediza, banda alrededor del tronco bajo el pecho, dos
> pestañas delante); **body** azul marino sin mangas, de cuello alto y pierna alta, con dos **líneas cian** por costado
> y un **emblema** cian en la parte baja de la espalda; **mallas** azul marino de talle muy alto hasta el tobillo, con
> cinturilla, una línea cian delante y otra detrás en cada pierna y el mismo emblema detrás. Sale de
> `planos/conjunto_blanco_azul_tecno.webp`. Parientes: `claude_conjunto_amarillo` (ficha
> `conjunto_amarillo_cyberdeportivo.md`: cuello embudo inclinado con forro, manga suelta desde el eje del brazo con
> frunces y puño de canalé, mallas con cinturilla y franja), `claude_bomber/` (`pack_bomber.py`: pack modular; chaqueta
> con `jr.drape`), `claude_bodysuits/cortes.py` (`cut_skin`, `sheet`, `refine_near`, `neck_round`, `armhole`,
> `bottom`: el body y las mallas se hacen como el bikini negro, tela tensa que baja a la piel en los bordes),
> `claude_short_cuero/` (puente del surco del glúteo, `sc.bridge`), `claude_arnes_sexy/` (bandas tensas por envolvente
> convexa, tiras sobre otra prenda) y `claude_chaqueta_cyber/` (correas con hebilla sobre una chaqueta). Se siguen las
> fases del apartado 7 en orden. La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código un pack **modular** de cuatro piezas (chaqueta, arnés, body y mallas), cada una con sus zonas de
color, que siguen a la piel con mapa del cuerpo; **20 000 vértices como máximo** la chaqueta, 6 000 el arnés, 9 000 el
body y 14 000 las mallas.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_conjunto_tecno/generar_conjunto_tecno.py` (`~/.venvs/gamemolde_assets/bin/python`); una función por prenda, como `claude_bomber/pack_bomber.py` |
| Pack | `godot/packs/claude_conjunto_tecno/` (`chaqueta_tecno.glb`, `arnes_tecno.glb`, `body_tecno.glb`, `mallas_tecno.glb`, sus `.glb.import` y `.mapa`, `pack.json`) |
| Pieza 1 | id `chaqueta_tecno`, nombre «Chaqueta corta blanca de cuello embudo»; ranura `ropa_exterior`, `cubre: []` |
| Pieza 2 | id `arnes_tecno`, nombre «Arnés azul de tirantes»; ranura `accesorio`, `cubre: []` |
| Pieza 3 | id `body_tecno`, nombre «Body azul marino con líneas cian»; ranura `ropa_torso`, `cubre: []` (las mallas van encima) |
| Pieza 4 | id `mallas_tecno`, nombre «Mallas azul marino de talle alto con líneas cian»; ranura `ropa_piernas`, `cubre: []` |
| Seguir al cuerpo | `sigue_al_cuerpo: true` en las cuatro, con `.mapa` |
| Licencia | `CC0-1.0`, autor «GameMolde» |

| Parte | Método | De dónde |
| --- | --- | --- |
| Tronco de la chaqueta | Piel copiada e hinchada (tronco y brazo hasta t = 0,25), una cara; delante cae recto desde el pecho | `jr.drape` de `generar_jersey_rosa.py`; `claude_bomber/generar_bomber.py` |
| Cuello embudo y forro | Superficie en rejilla (φ, altura) con grosor, canto redondo, cara de dentro entera | cuello de `conjunto_amarillo` y `leotardo_mangas` |
| Mangas | Superficie paramétrica (t, ψ) alrededor del eje del brazo con radio por tabla, frunces por desplazamiento, `clear_arm` | mangas de `conjunto_amarillo` y `leotardo_mangas` |
| Puños | Banda en rejilla (ángulo, t) con costillas en trapecio | canalé de `medias_danza`; puños de `claude_bomber` |
| Parches de la manga, ribete del bajo | Parches con grosor (rejilla en uv con el borde ajustado al contorno); tira barrida | parches de `traje_top`; ribetes de `vestido_mangas_3` |
| Clip de la manga | Barridos de sección cuadrada redondeada por un contorno; caja redondeada | anillas de `short_cuero`; hebillas de `bodysuit_arnes` |
| Banda y tirantes del arnés | Tiras planas con grosor barridas a una altura fija sobre la piel, tensas (envolvente convexa) | bandas de `arnes_sexy`; correas de `chaqueta_cyber` |
| Hebillas, presillas, pestañas | Barridos por un contorno; cajas redondeadas; torno | hebilla de `conjunto_amarillo` |
| Body | Piel recortada y separada con `ct.sheet` (tensa, baja a la piel en los 6 mm del borde), una cara; puente en el surco | `neck_round`, `armhole`, `bottom`, `sheet` de `cortes.py`; `sc.bridge` de `short_cuero` |
| Mallas | Piel recortada de la cintura al tobillo con `ct.sheet`, una cara, sin alisar; puente en el surco | `sheet` de `cortes.py`; `sc.bridge`; mallas de `conjunto_amarillo` |
| Cinturilla de las mallas | Hoja aparte de la piel, separada más que la tela, con escalón y canto redondo | cinturilla de `conjunto_amarillo`; pretina de `short_cuero` |
| Líneas cian | Tiras finas barridas sobre la tela | franja de `conjunto_amarillo`; costuras de `traje_futurista` |
| Emblema | Parche con grosor (rejilla en uv, borde ajustado) y tiras finas encima | triángulo de `traje_sexy_neos` |

## 1. Ejes, puntos del cuerpo y medidas generales

Metros; Y arriba; el personaje mira a +Z; +X es su izquierda. Todo se da para el lado izquierdo (+X); el derecho es su
reflejo en x. Alturas desde el suelo.

- **φ (tronco y cuello)**: ángulo alrededor del eje vertical x = 0, z = 0,025; 0° delante, 90° costado izquierdo, 180°
  detrás.
- **t (brazo)**: 0 en el hombro, 1 en el codo, 2 en la muñeca, lineal en cada tramo.
- **ψ (brazo)**: ángulo alrededor del eje del brazo; 90° hacia fuera, 0° delante, 180° detrás, 270° hacia el tronco.
- **θ (pierna)**: ángulo alrededor del centro de la rodaja de la pierna a esa altura; 0° delante, 90° por fuera, 180°
  detrás, 270° por dentro.

Cada punto (φ, y), (t, ψ) o (θ, y) se proyecta sobre la piel y se separa su holgura.

| Punto medido en `cuerpo.glb` | Valor |
| --- | --- |
| Alto del cuerpo | 1,659 |
| Mentón por debajo (x = 0) | y = 1,428, z = 0,081 |
| Radio del cuello desde el eje, y = 1,41: φ = 0 / 60 / 90 / 120 / 180 | 0,051 / 0,050 / 0,066 / 0,079 / 0,054 |
| Axila (costado, φ = 105°) | y = 1,232, x = 0,155, z = −0,015 |
| Pecho, punto más saliente | y = 1,205, x = 0,074, z = 0,152 |
| Pliegue bajo el pecho | y = 1,165 |
| Media anchura del tronco, y = 1,20 / 1,165 / 1,14 / 1,10 / 1,06 / 1,03 / 1,00 | 0,150 / 0,136 / 0,132 / 0,128 / 0,124 / 0,129 / 0,136 |
| Centro delante, z en y = 1,20 / 1,10 / 1,03 | 0,138 / 0,139 / 0,134 |
| Centro detrás, z en y = 1,165 / 1,06 / 1,03 | −0,045 / −0,037 / −0,039 |
| Hombro, codo, muñeca (ejes del brazo) | (0,170, 1,320, 0,019), (0,331, 1,140, 0,020), (0,453, 1,016, 0,183) |
| Radio del brazo desde el eje, t = 0,30 / 0,70 / 1,00 / 1,30 / 1,60 / 1,90 / 2,00 | 0,047 / 0,044 / 0,037 / 0,036 / 0,030 / 0,024 / 0,022 |
| Entrepierna (x = 0) | y = 0,783, z = 0,010 |
| Pliegue del glúteo en el centro | y = 0,800 (z = −0,030) |
| Rodilla / tobillo (lo más estrecho) | y = 0,500 / 0,120 |

**Escala de la lámina**: proporciones de figurín (piernas largas, cintura estrecha), sin cabeza ni manos. Las alturas
se encajan sobre el cuerpo por puntos, no por píxeles: bajo de la chaqueta 0,050 bajo el pliegue del pecho; puño sobre
la muñeca; cinturilla de las mallas justo bajo el bajo de la chaqueta; bajo de las mallas en el tobillo; canto de la
pierna del body en el costado a la altura del hueso de la cadera. Los anchos salen de la piel.

| Medida general | Valor |
| --- | --- |
| Chaqueta: del canto de arriba del cuello detrás al bajo detrás | 0,382 (y = 1,500 a 1,118) |
| Chaqueta: bajo delante / costado / detrás | y = 1,112 / 1,115 / 1,118 |
| Cuello: alto delante / costado / detrás | 0,038 / 0,058 / 0,079 |
| Cuello: radio de fuera arriba (desde el eje) | 0,087 (0,082 detrás) |
| Manga: de la costura del hombro a la unión con el puño | t = 0,22 a 1,88 |
| Manga: radio máximo (desde el eje) | 0,112 en t = 1,55 |
| Puño: largo | t = 1,88 a 2,07 (0,045) |
| Arnés: ancho de banda y tirantes / grosor | 0,022 y 0,024 / 0,0025 |
| Arnés: hebilla corrediza, fuera × fuera / sección | 0,032 × 0,020 / 0,0030 |
| Body: cuello, canto de arriba delante / detrás | y = 1,421 / 1,445 |
| Body: canto de la pierna en el costado | y = 0,985 |
| Mallas: de la cinturilla al bajo, en el costado | y = 1,122 a 0,100 |
| Mallas: cinturilla, alto | 0,030 |
| Líneas cian: ancho / alto | 0,0035 / 0,0008 |
| Emblema: ancho arriba × alto | 0,090 × 0,082 (mallas); 0,084 × 0,072 (body) |

| Zona | Holgura a lo de debajo |
| --- | --- |
| Tronco de la chaqueta a la piel | 0,008 |
| Delantero de la chaqueta bajo el pecho | recto desde el punto del pecho hasta y = 1,150; de 1,150 a 1,140 vuelve a piel + 0,008 |
| Cuello de la chaqueta, cara de dentro a la piel | 0,006 abajo; ≥ 0,015 arriba; ≥ 0,010 al mentón y a la cara |
| Manga a la piel del brazo y de la mano | ≥ 0,010 en todo el abullonado (`clear_arm`) |
| Manga al costado del tronco | ≥ 0,010 |
| Puño a la piel | 0,0050 (cara de dentro) |
| Parches de la manga sobre la tela | 0,0010 |
| Clip sobre la tela | 0,0015 (cara de abajo) |
| Banda y tirantes del arnés a la piel | 0,0095 (0,0015 sobre la chaqueta) |
| Franjas sobre la correa | 0,0005 |
| Hebillas sobre la correa | centro de la sección a 0,0030 de la correa |
| Body a la piel | 0,0020 (`ct.sheet`, gap 0,0020); en los 0,006 del borde baja a la piel |
| Body entre los glúteos | puente: la línea central queda 0,006 por debajo de la recta entre los dos glúteos |
| Líneas y emblema del body sobre la tela | 0,0007 / 0,0008 |
| Mallas a la piel | 0,0040 por encima de y = 0,75; 0,0025 por debajo de y = 0,70; mezcla lineal entre las dos (pasa por encima del body) |
| Mallas entre los glúteos | puente: la línea central queda 0,006 por debajo de la recta entre los dos glúteos |
| Mallas en la ingle y la entrepierna | la de su altura, sin alisar |
| Cinturilla de las mallas a la piel | 0,0055 (escalón de 0,0012 sobre la tela en su canto de abajo) |
| Líneas y emblema de las mallas sobre la tela | 0,0008 / 0,0010 |
| Dibujo del emblema sobre el emblema | 0,0005 |

## 2. Lectura de la referencia

| Panel | Sirve para |
| --- | --- |
| Fila 1, paneles 1 a 3 (delante, tres cuartos, lado) | Conjunto puesto: alto de la chaqueta, banda del arnés en el bajo con las dos pestañas, tirantes delante con hebilla, parches de la manga, líneas cian de las mallas delante |
| Fila 1, paneles 4 a 6 (detrás, tres cuartos detrás, lado) | Tirantes detrás con hebilla y presillas en las uniones, banda detrás más alta, ribete azul claro del bajo, emblema en la espalda, líneas cian detrás |
| Fila 1, derecha arriba (chaqueta con arnés, delante y detrás) | Cuello embudo, bajo, mangas abullonadas, puños |
| Fila 1, derecha centro (arnés suelto, dos vistas) | Tirantes con franjas, hebillas corredizas, banda horizontal |
| Fila 1, derecha centro (emblema suelto) | Contorno y dibujo del emblema |
| Fila 1, derecha abajo (mangas sueltas, tres vistas) | Banda y triángulos azul claro, clip en el costado de fuera, frunces y puño |
| Fila 2, paneles 1 a 5 (mallas) | Talle alto, cinturilla, líneas cian delante, de lado y detrás, emblema arriba detrás |
| Fila 2, body delante y detrás | Cuello alto, sisa, pierna alta delante, culote entero detrás, líneas cian de los costados, emblema |
| Fila 2, dibujos planos | Despiece de chaqueta (cuello en pie, cropped) y body (sisa) |
| Fila 2, detalles | Forro azul del cuello y su abertura delante, hebilla corrediza sobre correa de franjas, pestañas sobre la banda, emblema, clip, frunces sobre el puño de canalé, línea cian de las mallas |
| Fila 3, paleta y muestras | Blanco `#F1F1FA`, azul claro `#93B8EB`, azul medio `#4870B1`, azul marino `#272A34`, cian `#52FCFE`; muestras: felpa blanca, punto negro, canalé marino |
| Fila 3, dibujos de línea | Las mismas prendas sin color |

Estilo: tecno deportivo, cantos limpios; blanco con azules y líneas cian que en la lámina brillan; mallas y body mate.

## 3. Lista de partes

| N.º | Prenda | Nombre | Descripción | Zona | Sigue a |
| --- | --- | --- | --- | --- | --- |
| 1 | chaqueta | tronco | Del cuello al bajo, bajo el pecho, hombro caído hasta t = 0,25 | tela | piel |
| 2 | chaqueta | cara de dentro | Franja interior en el bajo | tela | piel |
| 3 | chaqueta | cuello | Embudo alto inclinado, con solapa delante | tela | piel de cuello y hombros |
| 4 | chaqueta | forro del cuello | Cara de dentro del cuello | forro | piel de cuello y hombros |
| 5 | chaqueta | ribete del bajo | Tira azul claro en todo el canto del bajo | azul claro | piel |
| 6 | chaqueta | manga (2) | Tubo abullonado de t = 0,22 a 1,88, con frunces junto al puño | tela | piel del brazo |
| 7 | chaqueta | puño (2) | Canalé de t = 1,88 a 2,07 | puño | piel del antebrazo |
| 8 | chaqueta | banda de la manga (2) | Parche en arco por fuera, en la parte alta | azul claro | piel del brazo |
| 9 | chaqueta | triángulos de la manga (2 por manga) | Delante y detrás, bajo la banda | azul claro | piel del brazo |
| 10 | chaqueta | clip (2) | Lazo y marco con lengüeta, por fuera de la manga, colgado de la banda | plástico | rígida, con la piel de su punto |
| 11 | arnés | banda | Correa alrededor del tronco, inclinada (más alta detrás) | correa | piel |
| 12 | arnés | tirantes (2) | Correa de la banda delante, por el hombro, a la banda detrás | correa | piel |
| 13 | arnés | franjas | Dos tiras azul claro a lo largo de cada correa | franjas | piel |
| 14 | arnés | hebillas corredizas (4) | Marco con barra, dos delante y dos detrás | metal | rígida, con la piel de su punto |
| 15 | arnés | presillas (4) | Lazo azul claro en cada unión de tirante y banda | pestañas | piel |
| 16 | arnés | pestañas (2) | Pirámide redondeada sobre la banda, delante | pestañas | rígida, con la piel de su punto |
| 17 | body | tela | Sin mangas, cuello alto, pierna alta, culote entero | tela | piel |
| 18 | body | líneas (4) | Dos por costado, delante y detrás | líneas | piel |
| 19 | body | emblema | Parche en la parte baja de la espalda | emblema | piel |
| 20 | body | dibujo del emblema | Tiras finas marinas sobre el emblema | tela | piel |
| 21 | mallas | tela | De la cinturilla al tobillo, con la entrepierna | tela | piel |
| 22 | mallas | cinturilla | Banda de talle alto | cinturilla | piel |
| 23 | mallas | cara de dentro | Franja interior en la boca de la cinturilla y en los bajos | la de su canto | piel |
| 24 | mallas | líneas (4) | Una delante y otra detrás en cada pierna | líneas | piel |
| 25 | mallas | emblema | Parche arriba detrás, sobre cinturilla y tela | emblema | piel |
| 26 | mallas | dibujo del emblema | Tiras finas marinas sobre el emblema | tela | piel |

## 4. Especificación de cada parte

### 4.1 Tronco de la chaqueta (tela)

Piel del tronco y del brazo hasta t = 0,25 copiada e hinchada 0,008 por su normal (`jr.drape`), alisada, una cara;
rango de alturas 1,10–1,43. No se marcan los pezones.

- **Arriba**: la tela se mete 0,006 bajo el canto de abajo del cuello (4.3) en toda la vuelta.
- **Hombro caído**: el borde del brazo es un plano perpendicular al eje del brazo en t = 0,25; la manga (4.5) nace
  0,006 por debajo de ese borde.
- **Delantero**: en φ < 75° y bajo y = 1,205, cada columna baja recta (en z) desde su punto más saliente hasta
  y = 1,150; de 1,150 a 1,140 vuelve a piel + 0,008 (ahí la sujeta la banda del arnés). Entre los dos pechos
  (|x| < 0,074, y de 1,15 a 1,26), tela tensa: z no menor que la recta entre los dos pechos.
- **Bajo**: curva por φ, y = 1,112 delante, 1,115 en el costado, 1,118 detrás; `refine_near` en el bajo.

### 4.2 Cara de dentro del tronco (tela)

Segunda cara a 0,0010 hacia la piel en una franja de 0,012 sobre el bajo (se ve desde abajo). El resto no se ve: no se
hace.

### 4.3 Cuello (tela) y forro (forro)

Banda en rejilla de 64 columnas (φ) × 10 filas, inclinada (más baja delante, por el mentón), que se abre hacia arriba
como un embudo. Radios desde el eje (0, 0,025); si la piel más la holgura supera el radio, manda la piel más la holgura.

| φ | 0° | 30° | 60° | 90° | 120° | 150° | 180° |
| --- | --- | --- | --- | --- | --- | --- | --- |
| y abajo | 1,380 | 1,384 | 1,393 | 1,404 | 1,413 | 1,419 | 1,421 |
| y arriba | 1,418 | 1,424 | 1,440 | 1,462 | 1,482 | 1,495 | 1,500 |
| Radio de fuera, abajo (piel + 0,006 + 0,003) | 0,060 | 0,062 | 0,063 | 0,079 | 0,092 | 0,071 | 0,066 |
| Radio de fuera, arriba | 0,087 | 0,087 | 0,087 | 0,087 | 0,087 | 0,084 | 0,082 |

- Perfil de cada columna: recto entre los dos radios. Delante, el canto de arriba queda 0,010 bajo el mentón.
- Grosor 0,0030: cara de fuera blanca (tela), canto de arriba redondo en 3 filas (tela), cara de dentro entera azul
  (forro, se ve por la boca). La línea entre tela y forro va justo en el canto de arriba, por dentro.
- **Solapa delante**: la banda no se cierra; el extremo de +X pasa por encima del de −X. Canto de la solapa vertical en
  x = −0,008, de y abajo a y arriba, con canto redondo (radio 0,0015) y escalón de 0,0030 sobre la otra capa. El
  extremo de −X acaba en x = +0,010 por debajo (no se ve: sin canto).
- Canto de abajo: pisa la tela del tronco 0,006 (no se ve).

### 4.4 Ribete del bajo (azul claro)

Tira plana que abraza el canto del bajo: 0,006 de alto visible por fuera, 0,0015 de grueso, vuelta de 0,006 por
dentro; canto de abajo redondo (radio 0,0008). Vuelta entera.

### 4.5 Manga (tela)

Superficie paramétrica en rejilla de 64 columnas (ψ) × 52 filas (t), de t = 0,22 a t = 1,88, alrededor del eje del
brazo. Radio desde el eje (cara de fuera):

| t | 0,22 | 0,40 | 0,70 | 1,00 | 1,30 | 1,55 | 1,72 | 1,82 | 1,88 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Radio | piel + 0,010 | 0,066 | 0,080 | 0,095 | 0,108 | 0,112 | 0,100 | 0,072 | piel + 0,009 |

- El centro del abullonado se desplaza 0,012 hacia fuera (ψ = 90°) de t = 0,60 a 1,82, con el máximo en t = 1,40.
- **Frunces junto al puño**: 14 pliegues de t = 1,72 a 1,88, valle de 0,006 hacia dentro, crestas cada 25,7° desde
  ψ = 0°; hondura de 0 en t = 1,72 a máxima en t = 1,88.
- Tras construir, `clear_arm`: ningún punto de la piel del brazo ni de la mano a menos de 0,010 por dentro; hacia el
  tronco (ψ 220°–320°) el radio se recorta para quedar a ≥ 0,010 del costado.
- El canto de arriba (t = 0,22) queda 0,006 por debajo del borde del tronco (no se ve). Una cara.

### 4.6 Puño (puño)

Banda de canalé de t = 1,88 a 2,07, perpendicular al antebrazo; cara de dentro a 0,0050 de la piel (radio de fuera
0,034 arriba a 0,031 abajo); grosor 0,0030; canto de abajo redondo con vuelta por dentro de 0,006; arriba recoge los
frunces de la manga, que se meten 0,005 por debajo. Costillas en trapecio, 44 en la vuelta, 0,0008 de alto.

### 4.7 Banda y triángulos de la manga (azul claro)

Parches planos de 0,0010 de grosor sobre la tela de la manga, cantos redondeados 0,0005; rejilla en uv con el borde
ajustado al contorno; cada vértice proyectado sobre la manga.

- **Banda**: arco de t = 0,30 a 0,40 (0,024 de ancho a lo largo del eje), de ψ = 30° a ψ = 165°, extremos redondeados
  (radio 0,010).
- **Triángulo delantero**: base en el canto de abajo de la banda de ψ = 35° a ψ = 80°; punta en (t = 0,90, ψ = 10°),
  redondeada (radio 0,003).
- **Triángulo trasero**: base en el canto de abajo de la banda de ψ = 120° a ψ = 160°; punta en (t = 0,85, ψ = 178°),
  redondeada (radio 0,003).

### 4.8 Clip de la manga (plástico)

Rígido, en ψ = 90°, colgado del canto de abajo de la banda; en el plano tangente a la manga en su centro (t = 0,52);
cara de abajo a 0,0015 de la tela.

- **Lazo**: marco rectangular de 0,022 (a lo ancho, ψ) × 0,014 (a lo largo, t) por fuera, sección cuadrada de 0,0025
  con cantos redondeados, de t = 0,40 a 0,44; pasa 0,002 por debajo de la banda.
- **Marco**: rectángulo de 0,026 × 0,042 por fuera, esquinas de radio 0,004, sección de 0,0030, de t = 0,44 a 0,61;
  ventana abierta (se ve la manga).
- **Lengüeta**: placa de 0,014 × 0,022 × 0,0020, esquinas de radio 0,002, dentro del marco en su mitad de arriba, unida
  al travesaño de arriba.

### 4.9 Banda del arnés (correa)

Anillo cerrado alrededor del tronco, medido con rayos desde el eje (96 rayos), a 0,0095 de la piel y tenso (envolvente
convexa de la rodaja: no entra en el surco de la espalda ni bajo el pecho). Sección rectangular de 0,022 × 0,0025 con
cantos redondeados (radio 0,0008), siempre vertical en su cara.

| φ | 0° | 45° | 90° | 135° | 180° |
| --- | --- | --- | --- | --- | --- |
| y canto de abajo | 1,110 | 1,116 | 1,129 | 1,145 | 1,152 |
| y canto de arriba | 1,132 | 1,138 | 1,151 | 1,167 | 1,174 |

### 4.10 Tirantes del arnés (correa)

Tira plana de 0,024 × 0,0025, cantos redondeados (radio 0,0008), barrida sobre la piel a 0,0095 y tensa (no entra en
huecos de la piel: envolvente convexa a lo ancho); cada extremo se mete 0,004 bajo la presilla (4.13). Puntos de paso
del centro de la tira (lado izquierdo), proyectados sobre la piel:

| Tramo | Puntos (x, y) |
| --- | --- |
| Delante | (0,112, 1,136) en la banda → (0,118, 1,250) por fuera del pecho → (0,122, 1,340) |
| Hombro | (0,125, 1,395, cima del hombro) |
| Detrás | (0,118, 1,340) → (0,108, 1,250) → (0,105, 1,165) en la banda |

Por delante y por detrás pasa por encima del pecho y de la escápula sin tocar la piel más que la holgura.

### 4.11 Franjas del arnés (franjas)

Dos tiras planas de 0,005 de ancho × 0,0005 de alto a lo largo de la banda y de cada tirante, a 0,002 de cada canto;
cortadas 0,002 antes de cada hebilla y de cada presilla. Cantos redondeados (radio 0,0003).

### 4.12 Hebillas corredizas (metal)

Marco rectangular de 0,032 (a lo ancho de la correa) × 0,020 (a lo largo) por fuera, sección cuadrada de 0,0030 con
cantos redondeados, esquinas de radio 0,003; barra transversal en el centro. En el plano tangente a la correa; centro
de la sección a 0,0030 de la correa. Delante centradas en el tirante en y = 1,300; detrás en y = 1,320. Rígidas.

### 4.13 Presillas (pestañas)

Lazo rectangular que abraza la banda y el extremo del tirante en cada unión (4 en total): 0,028 de ancho (a lo largo de
la banda) × 0,012 de alto × 0,0020 de grueso, cantos redondeados (radio 0,0010), a 0,0005 sobre la banda.

### 4.14 Pestañas de la banda (pestañas)

Pirámide de base cuadrada redondeada (torno de un perfil de 4 lados con aristas de radio 0,002): base de 0,016 ×
0,008 (ancho × fondo) apoyada en el canto de arriba de la banda, alto 0,014 hacia arriba, punta redondeada (radio
0,003). Centradas en x = ±0,065 delante; su cara de detrás pegada a 0,0005 de la chaqueta (piel + 0,0095). Rígidas.

### 4.15 Body (tela)

`ct.sheet` con gap 0,0020: piel recortada, tensa y bajando a la piel en los 0,006 del borde; una cara; `refine_near` en
los cortes; leg_max 0,4; sin alisar en la ingle. Cortes de `cortes.py`:

- **Cuello**: `neck_round` con plano y = 1,445 − 0,3·z (1,421 delante, 1,445 detrás); por debajo de ese plano, toda la
  piel del cuello (cuello alto ceñido).
- **Sisas**: `armhole(0,150, 1,215)` (sin mangas, hombro cubierto hasta |x| = 0,150).
- **Abajo**: `bottom(front_hw, back_hw, top=1,08, leg_max=0,4)`; entrepierna estrecha de 0,016 (|x| ≤ 0,008).

| Delante, y | 0,778 | 0,786 | 0,800 | 0,830 | 0,870 | 0,910 | 0,950 | 0,985 | 1,000 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| \|x\| | 0,008 | 0,020 | 0,032 | 0,050 | 0,072 | 0,097 | 0,122 | 0,142 | 0,200 |

| Detrás, y | 0,778 | 0,785 | 0,800 | 0,830 | 0,870 | 0,920 | 0,985 | 1,000 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| \|x\| | 0,008 | 0,030 | 0,060 | 0,095 | 0,125 | 0,140 | 0,150 | 0,200 |

- **Puente del surco** (`sc.bridge`): la línea central de detrás queda 0,006 por debajo de la recta entre los dos
  glúteos, colgada de los dos.
- Sin cordones ni ribetes en los cantos (la lámina los dibuja limpios).

### 4.16 Líneas del body (líneas)

Tiras planas de 0,0035 × 0,0007 a 0,0007 sobre la tela, cantos redondeados (radio 0,0004), en un trazo suave por los
puntos (φ, y) proyectados; cada una empieza 0,002 dentro del canto de la sisa y acaba 0,008 antes del canto de la
pierna (antes de que la tela baje a la piel).

| Línea | Puntos (φ, y) |
| --- | --- |
| Delante | (78°, 1,215) → (66°, 1,120) → (60°, 1,050) → (68°, 0,995) → (80°, 0,975) |
| Detrás | (102°, 1,215) → (115°, 1,120) → (120°, 1,050) → (112°, 0,995) → (100°, 0,975) |

### 4.17 Emblema (emblema) y su dibujo (tela)

Parche con grosor sobre la tela, centrado en x = 0 detrás; rejilla en uv con el borde ajustado al contorno; canto
redondeado 0,0005. Medidas en coordenadas locales (u a lo ancho, v hacia arriba) desde la punta de abajo.

- **Contorno**: triángulo invertido de lados abombados: canto de arriba de u = −A/2 a +A/2, abombado 0,004 hacia arriba
  en el centro; lados en arco (flecha 0,006 hacia fuera) hasta la punta en (0, 0), redondeada con radio 0,006; esquinas
  de arriba con radio 0,005.
- **Dibujo** (tiras de 0,0025 de ancho × 0,0005 sobre el emblema, en la zona de la tela): una «V» con muesca de solapa
  a cada lado, de (±0,32·A, v arriba − 0,005) a (±0,24·A, arriba − 0,018), un escalón hacia fuera hasta (±0,30·A,
  arriba − 0,022) y de ahí al vértice (0, arriba − 0,048); y una línea recta del vértice a (0, 0,008).
- **Body**: A = 0,084, alto 0,072 (punta en y = 0,988, canto de arriba en 1,060); 0,0008 sobre la tela.
- **Mallas**: A = 0,090, alto 0,082 (punta en y = 1,030, canto de arriba en 1,112); 0,0010 sobre lo de debajo (la
  cinturilla arriba y la tela abajo: se proyecta sobre la superficie más alejada de la piel de las dos).

### 4.18 Tela de las mallas (tela)

`ct.sheet` de la piel del tronco y de las piernas, gap 0,0025, una cara, **sin alisar** en la ingle y las piernas;
después, desplazamiento por la normal de +0,0015 por encima de y = 0,75, mezclado linealmente hasta 0 en y = 0,70
(pasa por encima del body). Rango de alturas 0,09–1,13.

- **Canto de arriba**: se mete 0,006 bajo el canto de abajo de la cinturilla.
- **Bajo**: plano horizontal y = 0,100 en toda la vuelta de cada pierna; en los 0,006 del borde baja hasta 0,0015 de la
  piel.
- **Entrepierna**: tela continua de una pierna a la otra.
- **Puente del surco** (`sc.bridge`): línea central 0,006 por debajo de la recta entre los dos glúteos.

### 4.19 Cinturilla de las mallas (cinturilla)

Hoja aparte de la piel del tronco entre dos curvas por φ, a 0,0055 de la piel, con canto de arriba redondeado (radio
0,0018) y canto de abajo en escalón redondeado de 0,0012 sobre la tela. Simétrica en x. Queda 0,008 por dentro del
bajo de la chaqueta cuando se llevan juntas.

| φ | 0° | 45° | 90° | 135° | 180° |
| --- | --- | --- | --- | --- | --- |
| y canto de arriba | 1,120 | 1,121 | 1,122 | 1,124 | 1,125 |
| y canto de abajo | 1,090 | 1,091 | 1,092 | 1,094 | 1,095 |

### 4.20 Cara de dentro de las mallas

Franja de 0,008 por dentro de la boca de la cinturilla (zona cinturilla, se ve desde arriba) y de 0,006 por dentro de
cada bajo (zona tela). El resto queda sobre la piel y no se hace.

### 4.21 Líneas de las mallas (líneas)

Tiras planas de 0,0035 × 0,0008 a 0,0008 sobre la tela (sobre la cinturilla, a 0,0008 de ella), cantos redondeados
(radio 0,0004), un solo trazo suave por los puntos proyectados; acaban 0,004 sobre el bajo.

| Línea | Puntos |
| --- | --- |
| Delante | (x = 0,045, y = 1,118, sobre la cinturilla) → (x = 0,055, 1,060) → (φ = 40°, 0,960) → (φ = 55°, 0,880) → pierna (θ = 50°, 0,780) → (θ = 40°, 0,500) → (θ = 40°, 0,300) → (θ = 45°, 0,104) |
| Detrás | (borde del emblema en v = 0,045, x = 0,032) → (x = 0,075, 1,000) → (φ = 125°, 0,940) → (φ = 112°, 0,870) → pierna (θ = 130°, 0,780) → (θ = 135°, 0,500) → (θ = 130°, 0,104) |

La línea de detrás nace pegada al canto del emblema (0,0005 por debajo de él).

## 5. Zonas de color

| Prenda | Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- | --- |
| chaqueta | tela | (0,0,0) | 1, 2, 3, 6 | `#F1F1FA` |
| chaqueta | forro | r | 4 | `#4870B1` |
| chaqueta | azul claro | g | 5, 8, 9 | `#93B8EB` |
| chaqueta | puño | b | 7 | `#4F78BC` |
| chaqueta | plástico | r+g | 10 | `#B9C0CC` |
| arnés | correa | (0,0,0) | 11, 12 | `#272A34` |
| arnés | franjas | r | 13 | `#93B8EB` |
| arnés | metal | g | 14 | `#8A8F99` |
| arnés | pestañas | b | 15, 16 | `#93B8EB` |
| body | tela | (0,0,0) | 17, 20 | `#272A34` |
| body | líneas | r | 18 | `#52FCFE` |
| body | emblema | g | 19 | `#52FCFE` |
| mallas | tela | (0,0,0) | 21, 26 y cara de dentro de los bajos | `#272A34` |
| mallas | cinturilla | r | 22 y cara de dentro de su boca | `#272A34` |
| mallas | líneas | g | 24 | `#52FCFE` |
| mallas | emblema | b | 25 | `#52FCFE` |

La lámina no trae variantes de color.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**:
  - Chaqueta: tronco, cara de dentro y ribete, de la piel cercana (como `jr.drape`); cuello y forro, de la piel más
    cercana de cuello y hombros, sin cabeza; manga por t: `LeftUpperArm` hasta t = 0,90, mezcla lineal con
    `LeftLowerArm` de 0,90 a 1,10, `LeftLowerArm` desde 1,10; de t = 0,22 a 0,30, mezcla con la piel del tronco del
    borde (sin escalón en la costura); puño, mezcla con `LeftHand` de 0 en t = 1,95 a 0,3 en t = 2,07; parches, los de
    su punto de la manga; clip, rígido con los pesos de la manga en su centro. La derecha, con los huesos `Right*`.
  - Arnés: banda y tirantes de la piel cercana de su punto (como las bandas de `arnes_sexy`); franjas, los de su punto
    de la correa; hebillas y pestañas, rígidas, cada una como un bloque con los pesos de la piel de su centro; presillas,
    los de su punto de la banda.
  - Body: los de su triángulo de piel (`ct.sheet`, `si`, `sw`); líneas y emblema, los de su punto de la tela.
  - Mallas: los de su triángulo de piel (`ct.sheet`); máscara por lado: lo de x > 0,02 solo con anclas de la pierna o
    cadera izquierda y lo de x < −0,02 con las de la derecha (sin cruzar en la entrepierna); líneas, solo con anclas de
    su lado; emblema y cinturilla, de la piel de la cadera.
- **Formas**: mapa con `sud.nearest_skin(..., 8, máscara)`. Chaqueta: tronco sin brazos para el tronco; cuello y hombros
  sin cabeza para el cuello y el forro; cada fila de la manga cuelga de la piel del brazo más cercana a su t con su
  altura sobre ella (como el leotardo con mangas); puño, piel del antebrazo; clip, las anclas de la piel de su centro.
  Arnés: piel del tronco y de los hombros, sin brazos ni cabeza. Body y mallas: las de su triángulo de piel; mallas con
  la máscara de lado.

| Prenda | Parte | Vértices | Triángulos |
| --- | --- | --- | --- |
| chaqueta | Tronco | 5 200 | 9 900 |
| chaqueta | Cara de dentro | 300 | 450 |
| chaqueta | Cuello, solapa y forro | 2 000 | 3 800 |
| chaqueta | Ribete del bajo | 700 | 1 300 |
| chaqueta | Manga (2) | 7 000 | 13 600 |
| chaqueta | Puño (2) | 2 200 | 4 100 |
| chaqueta | Banda y triángulos (2) | 1 000 | 1 700 |
| chaqueta | Clip (2) | 700 | 1 300 |
| **chaqueta** | **Total** | **19 100 (máximo 20 000)** | **36 150** |
| arnés | Banda | 900 | 1 700 |
| arnés | Tirantes (2) | 1 500 | 2 800 |
| arnés | Franjas | 1 500 | 2 600 |
| arnés | Hebillas (4) | 720 | 1 400 |
| arnés | Presillas (4) | 260 | 480 |
| arnés | Pestañas (2) | 160 | 300 |
| **arnés** | **Total** | **5 040 (máximo 6 000)** | **9 280** |
| body | Tela | 6 300 | 12 200 |
| body | Líneas (4) | 1 000 | 1 800 |
| body | Emblema y dibujo | 700 | 1 200 |
| **body** | **Total** | **8 000 (máximo 9 000)** | **15 200** |
| mallas | Tela | 8 200 | 16 000 |
| mallas | Cinturilla | 1 400 | 2 600 |
| mallas | Cara de dentro | 400 | 600 |
| mallas | Líneas (4) | 2 000 | 3 600 |
| mallas | Emblema y dibujo | 800 | 1 400 |
| **mallas** | **Total** | **12 800 (máximo 14 000)** | **24 200** |

## 7. Fases de trabajo

1. **Medir el cuerpo**: puntos del apartado 1, radios del cuello, eje y radios de cada brazo de t = 0,20 a 2,07,
   rodajas del tronco de y = 1,08 a 1,42 (para la banda y los tirantes), centros de las rodajas de la pierna de
   y = 0,10 a 0,80.
2. **Pieza principal**: tronco de la chaqueta (4.1) y su cara de dentro (4.2); manga (4.5) con `clear_arm`; body
   (4.15) con su puente; tela de las mallas (4.18) con su puente.
3. **Partes secundarias**: cuello, solapa y forro (4.3), ribete del bajo (4.4), puño (4.6), banda y tirantes del arnés
   (4.9, 4.10), cinturilla de las mallas (4.19) y su cara de dentro (4.20).
4. **Detalles**: parches y clip de la manga (4.7, 4.8), franjas, hebillas, presillas y pestañas del arnés (4.11 a
   4.14), líneas y emblemas del body y de las mallas (4.16, 4.17, 4.21).
5. **Zonas**: marcar `COLOR_0` de cada prenda según el apartado 5.
6. **Pesos y formas**: apartado 6 y `mapa.write_map` por prenda.
7. **Pack**: cuatro `.glb` con su `.glb.import` y `.mapa`, `pack.json` con las cuatro piezas, créditos, tamaño y fila
   de `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: brillos, sombras, fondo, marcos de los paneles, muestras de color y de tela, dibujos de línea y
  despieces. Las zonas oscuras azuladas de los costados del body son sombreado: no son una zona. Para más adelante: el
  brillo (emisión) de las líneas cian y de los emblemas, la ventana transparente del clip, el brillo metálico de las
  hebillas, la felpa de la chaqueta y el punto de las mallas (hoy, liso).
- **Licencias**: la lámina no trae logotipos ni marcas. El emblema (triángulo con «V» y solapas) se trata como adorno
  geométrico genérico.
- **Medidas que el cuerpo obliga a ajustar**:
  - Cuello de la chaqueta: la lámina lo dibuja igual de alto delante que detrás porque no lleva cabeza; con la cabeza
    choca con el mentón. Se inclina como el del conjunto amarillo: 1,418 delante, 1,500 detrás.
  - Mangas: el abullonado de la lámina tocaría el costado del tronco a la altura del codo; el radio hacia el tronco se
    recorta para dejar 0,010 y el centro se desplaza hacia fuera.
  - Proporciones de figurín: las alturas se encajan por puntos del cuerpo y los anchos salen de la piel.
- **Capas que conviven** (el pack es modular): mallas por encima del body (0,0040 frente a 0,0020 en la cadera);
  chaqueta por encima de los dos; arnés por encima de la chaqueta. El arnés va a 0,0095 de la piel para pasar sobre la
  chaqueta: sin ella queda despegado esa distancia.
- **Deducido porque no se veía**:
  - Manos: la lámina no las dibuja; el puño acaba en t = 2,07, sobre la muñeca.
  - Cierres de la chaqueta, del body, de las mallas y del arnés: no se ven; sin cierre (la chaqueta se toma cerrada,
    de meter por la cabeza, con la solapa del cuello).
  - Cara de dentro del cuello del body: queda bajo el cuello de la chaqueta y pegada a la piel; no se hace.
- **Ambiguo en la lámina**:
  - Banda azul del bajo delante: se toma como la banda del arnés (en la vista suelta del arnés la banda da la vuelta
    entera); las dos pestañas van sobre ella. La chaqueta sola acaba en el ribete azul claro que se ve detrás.
  - Franjas de las correas: el detalle no deja claro si son dos o tres; se toman dos, una junto a cada canto.
  - Clip de la manga: solo se ve en una vista suelta de la manga; se pone en las dos mangas, por fuera.
  - Triángulos de la manga: se leen uno delante y otro detrás bajo la banda; el triángulo más oscuro que se ve en la
    vista de delante se toma como el clip visto de lado.
  - Lado de la solapa del cuello: el detalle no deja ver de qué lado monta; se toma el de +X por encima.
  - Emblema: aparece en las mallas y en el body; se hace en los dos (con las mallas puestas, el del body queda tapado).
  - Dibujo del emblema: el contorno de color más claro del borde no se hace (todo el emblema, una zona).
  - Entrepierna del body: la lámina la dibuja más ancha; se toma 0,016 (estrecha y sin alisar, como los bodies
    aprobados). Detrás cubre el glúteo entero, como la lámina.
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes de
  decidir. Las decisiones técnicas puede tomarlas libremente.
