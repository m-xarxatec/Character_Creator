# Plano de modelado — Top naranja de cuello alto con abertura bajo el pecho, falda de vinilo lima y braguita gris

> Conjunto de tres prendas que se ponen por separado: **top** corto naranja de látex, ceñido, de manga larga y cuello
> alto, con **abertura en arco bajo el pecho**, vivos amarillos en relieve (líneas en diagonal del cuello a la axila
> por delante y por detrás, línea horizontal en el pecho), un **triángulo** amarillo bajo esa línea y un ribete amarillo
> en todo el bajo; **falda** corta de vuelo, de vinilo lima traslúcido, con cinturilla gris oscuro y cordón naranja en
> el bajo ondulado; **braguita** gris oscuro de pierna alta. Sale de `planos/traje sexy neos.png`. Parientes:
> `claude_bodysuits/cortes.py` y `claude_traje_futurista/generar_traje_futurista.py` (piel recortada con mangas hasta la
> muñeca, cuello alto, costuras en relieve), `claude_leotardo_mangas/generar_leotardo_mangas.py` (cuello inclinado,
> parámetro `t` del brazo), `claude_vestido/generar_vestido.py` (caída bajo el pecho), `claude_vestido_mangas_2/`
> (`edge_sheet`, `ribbon`, vivos), `claude_falda/generar_falda.py` (talle y cinturilla de falda, ranura `accesorio`),
> `claude_bikini/generar_bikini.py` (braguita de piel recortada) y `claude_bomber/` (pack modular de tres piezas con
> `pack_bomber.py`). Se siguen las fases del apartado 7 en orden. La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código un pack **modular** de tres piezas (top, falda y braguita), cada una con sus zonas de color, que
siguen a la piel con mapa del cuerpo; **18 000 vértices como máximo** el top, 9 000 la falda y 3 000 la braguita.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_traje_sexy_neos/generar_traje_sexy_neos.py` (`~/.venvs/gamemolde_assets/bin/python`); una función por prenda, como `claude_bomber/pack_bomber.py` |
| Pack | `godot/packs/claude_traje_sexy_neos/` (`top_neos.glb`, `falda_neos.glb`, `braguita_neos.glb`, sus `.glb.import` y `.mapa`, `pack.json`) |
| Pieza 1 | id `top_neos`, nombre «Top naranja de cuello alto»; ranura `ropa_torso`, `cubre: []` |
| Pieza 2 | id `falda_neos`, nombre «Falda de vinilo lima»; ranura `accesorio`, `cubre: []` (como la falda plisada) |
| Pieza 3 | id `braguita_neos`, nombre «Braguita gris oscuro»; ranura `ropa_piernas`, `cubre: []` (como los shorts del bomber) |
| Seguir al cuerpo | `sigue_al_cuerpo: true` en las tres, con `.mapa` |
| Licencia | `CC0-1.0`, autor «GameMolde» |

| Parte | Método | De dónde |
| --- | --- | --- |
| Tronco y mangas del top | Piel recortada (tronco y brazos hasta la muñeca), refinada en los cortes y separada, una cara | `cut_skin`, `refine_near`, `sleeve` de `claude_bodysuits/cortes.py`; mangas de `traje_futurista` |
| Caída del delantero bajo el pecho | Desplazamiento de la tela hacia fuera, recto desde el punto del pecho | caída bajo el pecho de `claude_vestido` |
| Cara de dentro junto a la abertura | Franja de segunda cara | `edge_sheet` de `vestido_mangas_2` |
| Cuello alto | Superficie en rejilla (ángulo, altura) con grosor | cuello de `leotardo_mangas` y `traje_futurista` |
| Vivos amarillos y triángulo | Tiras finas barridas sobre la tela; parche con grosor | `inner_path`, `ribbon` de `vestido_mangas_2`; parches de `traje_top` |
| Ribete del bajo del top | Tira que abraza el canto | ribetes de `vestido_mangas_3` |
| Costuras de cuello y sisa | Tiras finas barridas sobre la tela | costuras de `traje_futurista` |
| Cinturilla de la falda | Superficie en rejilla (ángulo, altura) con grosor, medida sobre la piel | cinturilla de `claude_falda` |
| Vuelo de la falda | Superficie paramétrica por columnas (ángulo × largo), dos caras | nueva; talle de `claude_falda` |
| Cordón del bajo de la falda | Tubo barrido por el bajo | vivos de `vestido_mangas_2`; cordón de `claude_shorts` |
| Braguita | Piel recortada y separada, una cara | `claude_bikini`, `bottom` de `cortes.py` |

## 1. Ejes, puntos del cuerpo y medidas generales

Metros; Y arriba; el personaje mira a +Z; +X es su izquierda. Todo se da para el lado izquierdo (+X); el derecho es su
reflejo en x. Alturas desde el suelo. φ se mide alrededor del eje x = 0, z = 0,025 (0° delante, 90° costado, 180°
detrás). Cada punto (|x|, y) o (φ, y) se proyecta sobre la piel y se separa su holgura.

| Punto medido en `cuerpo.glb` | Valor |
| --- | --- |
| Entrepierna (x = 0) | y = 0,771, z = 0,013 |
| Mentón por debajo (x = 0) | y = 1,428, z = 0,081 |
| Radio del cuello desde el eje, y = 1,41: φ = 0 / 60 / 90 / 120 / 180 | 0,051 / 0,050 / 0,066 / 0,079 / 0,054 |
| Media anchura del tronco, y = 1,25 / 1,225 / 1,20 / 1,165 / 1,14 / 1,06 | 0,144 / 0,152 / 0,148 / 0,137 / 0,132 / 0,124 |
| Pecho, punto más saliente | y = 1,205, x = 0,074, z = 0,152 |
| Pliegue bajo el pecho | y = 1,165 |
| Centro delante, z en y = 1,30 / 1,25 / 1,20 / 1,165 | 0,109 / 0,126 / 0,136 / 0,140 |
| Axila (costado) | y = 1,232 |
| Hombro, codo, muñeca | (0,170, 1,320, 0,019), (0,331, 1,140, 0,020), (0,453, 1,016, 0,183) |
| Parámetro `t` del brazo | 0 hombro, 1 codo, 2 muñeca |
| Radio del brazo desde el eje, t = 1,00 / 1,50 / 2,00 | 0,055 / 0,035 / 0,025 |
| Radio del tronco desde el eje, y = 1,00: φ = 0 / 45 / 90 / 135 / 180 | 0,111 / 0,129 / 0,135 / 0,091 / 0,069 |
| Radio del tronco, y = 0,94: φ = 0 / 45 / 90 / 135 / 180 | 0,109 / 0,131 / 0,148 / 0,121 / 0,091 |
| Radio del tronco, y = 0,86: φ = 0 / 45 / 90 / 135 / 180 | 0,096 / 0,135 / 0,165 / 0,150 / 0,104 |
| Muslo, y = 0,76: x de 0,013 a 0,185, z de −0,050 a 0,122 | |
| Muslo, y = 0,72: x de 0,022 a 0,188, z de −0,041 a 0,126 | |

**Escala de la lámina** (fila 1, vistas de delante y detrás): 0,00163 m/px a lo alto y a lo ancho, con el canto de
arriba del cuello en y = 1,44 y la entrepierna de la braguita en 0,771. Eje del cuerpo en px x = 231 (delante) y
1 308 (detrás). La cámara mira algo desde arriba (se ve la boca del cuello): lo de delante sale más bajo que lo del
costado; las alturas de la ficha están tomadas en el costado o corregidas.

| Medida general | Valor |
| --- | --- |
| Top: del canto de arriba del cuello detrás al bajo detrás | 0,352 (y = 1,118 a 1,470) |
| Top: arco de la abertura, cima en el centro | y = 1,200 |
| Cuello: alto delante / detrás | 0,037 / 0,046 |
| Manga: del hombro a la muñeca | t = 0 a 2,00 |
| Falda: cinturilla, canto de arriba delante / costado / detrás | y = 0,975 / 0,985 / 0,995 |
| Falda: alto de la cinturilla | 0,035 |
| Falda: bajo medio delante / costado / detrás | y = 0,750 / 0,740 / 0,785 |
| Falda: radio del bajo desde el eje, delante / costado / detrás | 0,215 / 0,265 / 0,225 |
| Braguita: de la entrepierna al canto de arriba | y = 0,771 a 0,970 delante, 0,985 detrás |

| Zona | Holgura a lo de debajo |
| --- | --- |
| Tronco, mangas y braguita a la piel | 0,0025 (los cantos bajan a 0,0010) |
| Delantero del top bajo el pecho | recto desde el punto del pecho, nunca a menos de 0,0025 |
| Cuello, cara de dentro a la piel | 0,003 abajo; 0,006–0,010 arriba; ≥ 0,008 a la cabeza |
| Vivos, triángulo y ribete sobre la tela | 0,0012 / 0,0015 / 0,0025 |
| Costuras sobre la tela | 0,0006 |
| Cinturilla de la falda, cara de dentro a la piel | 0,0045 (deja pasar la braguita) |
| Vuelo de la falda a cadera, glúteo y muslo | ≥ 0,020 |

## 2. Lectura de la referencia

| Panel | Sirve para |
| --- | --- |
| Fila 1, vista 1 (delante) | Cuello, vivos de delante, triángulo, arco de la abertura, bajo, cinturilla, vuelo y braguita al trasluz |
| Fila 1, vista 2 (tres cuartos delante) | Separación del delantero bajo el pecho, cara de dentro, ribete del bajo |
| Fila 1, vista 3 (perfil) | Vivo que rodea el hombro y se une bajo la axila; inclinación del cuello, del bajo y de la cinturilla; ondas del bajo de la falda |
| Fila 1, vista 4 (detrás) | Vivos de detrás, ribete del bajo detrás, costura de la sisa, braguita de detrás al trasluz |
| Fila 2, top (cuatro vistas) | Las mismas vistas del top, sin falda |
| Fila 2, falda (cuatro vistas) | Vuelo y ondas del bajo, sin top |
| Fila 3, despiece del top | Delantero con el arco abierto abajo, línea horizontal y adorno; espalda con los dos vivos y el ribete recto; mangas en tubo que se estrecha |
| Fila 3, despiece de la falda | Falda de capa de una sola tela con cinturilla y cordón |
| Fila 3, braguita | Contorno de la braguita |
| Paleta | Naranja `#FD762B`, amarillo `#FDDC10`, verde `#B0DC76`, gris oscuro `#4F4648`, verde muy claro `#E8F9BD` |

Estilo: látex liso y brillante en el top; vinilo traslúcido brillante en la falda; braguita lisa mate. Vivos en relieve
de cantos redondos.

## 3. Lista de partes

| N.º | Prenda | Nombre | Descripción | Zona | Sigue a |
| --- | --- | --- | --- | --- | --- |
| 1 | top | tronco | Corto, ceñido, con abertura en arco bajo el pecho | tela | piel |
| 2 | top | cara de dentro | Franja interior junto a la abertura y el bajo | tela | piel |
| 3 | top | mangas (2) | Largas hasta la muñeca, ceñidas | tela | piel del brazo |
| 4 | top | cuello | Cuello alto inclinado, con cara de dentro | tela | piel del cuello |
| 5 | top | costuras | Base del cuello y sisas | tela | piel |
| 6 | top | vivos diagonales (4) | Del cuello a bajo la axila, delante y detrás; unidos bajo la axila | vivos | piel |
| 7 | top | vivo horizontal | Línea en el pecho entre los dos vivos de delante | vivos | piel |
| 8 | top | triángulo | Adorno en punta hacia abajo, bajo la línea horizontal | adorno | piel |
| 9 | top | ribete del bajo | Todo el canto de abajo: espalda, costados y arco | vivos | piel |
| 10 | falda | cinturilla | Banda lisa gris oscuro | cinturilla | piel de la cadera |
| 11 | falda | vuelo | Falda de capa con 12 ondas | vinilo | cadera y muslos |
| 12 | falda | cordón del bajo | Cordón redondo en todo el bajo | cordón | su punto del vuelo |
| 13 | braguita | braguita | De pierna alta, delante y detrás | tela | piel |

## 4. Especificación de cada parte

### 4.1 Tronco del top (tela)

Piel recortada a 0,0025, una cara, normales de la piel; rango de alturas 1,10–1,45. Arriba, la tela se mete 0,006 bajo
el canto de abajo del cuello (4.4). A los lados sigue sin corte por las mangas (4.3).

**Bajo de la espalda y los costados** (canto de abajo del ribete, por ángulo):

| φ | 180° | 150° | 120° | 100° | 80° |
| --- | --- | --- | --- | --- | --- |
| y | 1,118 | 1,120 | 1,126 | 1,132 | 1,135 |

En φ = 80° (|x| = 0,135) está la esquina de delante: el canto sube casi recto por delante del costado y entra en el arco
con una curva de radio 0,010.

**Arco de la abertura** (delante, canto de abajo del ribete):

| \|x\| | 0,135 | 0,128 | 0,110 | 0,074 | 0,040 | 0 |
| --- | --- | --- | --- | --- | --- | --- |
| y | 1,135 | 1,165 | 1,180 | 1,192 | 1,198 | 1,200 |

Bajo el arco queda a la vista la parte de abajo del pecho, de y = 1,165 a 1,192 en la columna del pecho.

**Caída del delantero**: en el delantero (φ < 75°) y bajo y = 1,205, la tela no entra en el pliegue bajo el pecho:
cada columna baja recta (en z) desde su punto más saliente; si la piel más la holgura queda por fuera, manda la piel.
Entre los dos pechos (|x| < 0,074, y de 1,15 a 1,25), tela tensa: z a cada altura no menor que la recta entre los dos
pechos (puente). En el arco, la tela queda separada de la piel 0,006 a 0,009 en la columna del pecho.

Pasos: (1) cuello por el canto de abajo de 4.4, con la tela 0,006 por dentro; (2) campo del bajo por las dos tablas;
(3) `refine_near` en el bajo y el arco, recorte y bordes alisados; (4) caída del delantero como desplazamiento de los
vértices.

### 4.2 Cara de dentro (tela)

Segunda cara a 0,0010 hacia la piel, solo en una franja de 0,030 junto al arco (se ve desde abajo y por delante: en la
lámina, naranja en sombra) y de 0,008 junto al bajo de la espalda y los costados. El resto no se ve: no se hace.

### 4.3 Mangas (tela)

La misma tela del tronco, de la sisa a la muñeca, piel del brazo recortada a 0,0025. Ceñidas, sin frunces ni puño. El
canto de la muñeca está en t = 2,00, perpendicular al antebrazo, con un cordón del mismo color de 0,0020 de ancho y
0,0010 de alto en el propio borde. La boca de la manga deja la mano fuera. En el despiece, tubo que se estrecha de
arriba a abajo con la copa curva de la sisa.

### 4.4 Cuello (tela)

Banda cerrada en rejilla de 56 columnas (φ) × 6 filas, recta de abajo a arriba, con el canto de arriba más alto detrás.
Radios desde el eje (0, 0,025); si la piel más la holgura supera el radio, manda la piel más la holgura.

| φ | 0° | 30° | 60° | 90° | 120° | 150° | 180° |
| --- | --- | --- | --- | --- | --- | --- | --- |
| y abajo | 1,383 | 1,387 | 1,396 | 1,407 | 1,416 | 1,422 | 1,424 |
| y arriba | 1,420 | 1,425 | 1,437 | 1,452 | 1,462 | 1,468 | 1,470 |
| Radio de fuera, abajo | 0,050 | 0,053 | 0,058 | 0,073 | 0,075 | 0,063 | 0,057 |
| Radio de fuera, arriba | 0,058 | 0,056 | 0,056 | 0,060 | 0,059 | 0,055 | 0,052 |

En la lámina, el cuello mide 0,057 de media anchura abajo y 0,054 arriba (vista de delante), y 0,055 de alto; delante,
el mentón está en y = 1,428 y el canto de arriba se queda en 1,420.

Grosor 0,0030: cara de fuera, canto de arriba redondo en 3 filas y cara de dentro entera (se ve por la boca). El canto
de abajo pisa la tela 0,006. Sin costura vertical visible: no se ve.

### 4.5 Costuras (tela)

| Línea | Recorrido | Ancho | Alto |
| --- | --- | --- | --- |
| Base del cuello | Sobre la tela, a 0,002 por debajo del canto de abajo del cuello, vuelta entera | 0,0012 | 0,0006 |
| Sisa | Curva donde la piel corta el plano x = 0,150 + 0,081·(y − 1,232), de la axila (y = 1,232) por delante, por encima del hombro (y = 1,360, x = 0,160) y por detrás, vuelta entera | 0,0012 | 0,0006 |

Costura del costado y de debajo de la manga: no se ven (las tapa el brazo); no se hacen.

### 4.6 Vivos diagonales (vivos)

Cuatro tiras de sección redonda, 0,006 de ancho y 0,0012 de alto sobre la tela. Cada lado tiene uno delante y otro
detrás; los dos nacen en el canto de abajo del cuello, bajan por delante y por detrás del hombro, y se unen bajo la
axila en una curva en U de radio 0,015 con fondo en el costado (φ = 100°, y = 1,215): en el perfil forman un lazo
cerrado alrededor del hombro.

| Vivo de delante, \|x\| | 0,055 | 0,076 | 0,112 | 0,141 |
| --- | --- | --- | --- | --- |
| y | 1,383 (canto del cuello) | 1,343 | 1,294 | 1,248 |

| Vivo de detrás, \|x\| | 0,045 | 0,077 | 0,107 | 0,131 |
| --- | --- | --- | --- | --- |
| y | canto del cuello (φ = 150°) | 1,331 | 1,277 | 1,222 |

Del último punto de cada tabla siguen al fondo de la U. Entre puntos, recta sobre la piel.

### 4.7 Vivo horizontal (vivos)

Tira de sección redonda de 0,008 de ancho y 0,0012 de alto, de un vivo de delante al otro por el pecho alto:
(|x| = 0,076, y = 1,341) → (0,040, 1,336) → (0, 1,331), y su reflejo. Los extremos se funden con los vivos diagonales.
Entre el cuello, los vivos diagonales y esta línea, la tela es la misma del tronco (sin abertura).

### 4.8 Triángulo (adorno)

Parche plano con grosor de 0,0015 sobre la tela, centrado en x = 0: lado de arriba horizontal en y = 1,314, de 0,035 de
ancho, y punta hacia abajo en y = 1,282. Esquinas de arriba redondeadas con radio 0,003; punta con radio 0,002; canto
del parche redondeado 0,0008. Rejilla en uv con el borde ajustado al contorno.

### 4.9 Ribete del bajo (vivos)

Tira de 0,010 de ancho que abraza todo el canto de abajo del top (espalda, costados, esquinas y arco), sin cortes: por
fuera sube 0,010 desde el canto, por dentro 0,006; grosor 0,0025, canto de abajo redondo. En la vista de detrás se ve
como banda recta; en el arco, como cordón de 0,008 a 0,010.

### 4.10 Cinturilla de la falda (cinturilla)

Banda cerrada en rejilla de 72 columnas (φ) × 5 filas, recta de abajo a arriba, inclinada: más baja delante.

| φ | 0° | 45° | 90° | 135° | 180° |
| --- | --- | --- | --- | --- | --- |
| y arriba | 0,975 | 0,979 | 0,985 | 0,991 | 0,995 |
| y abajo | 0,940 | 0,944 | 0,950 | 0,956 | 0,960 |

Radio de dentro: piel + 0,0045 a cada altura. Grosor 0,003; cantos de arriba y de abajo redondos (radio 0,0015); cara de
dentro solo 0,006 junto al canto de arriba (lo demás no se ve). Lisa, sin costuras ni cierre visibles.

### 4.11 Vuelo de la falda (vinilo)

Falda de capa de una sola tela (la lámina la dibuja delante y detrás a la vez porque es traslúcida: el bajo de delante
y el de detrás se ven a dos alturas, unidos por las ondas de los costados). Nace de toda la vuelta del canto de abajo de
la cinturilla, metida 0,004 bajo ella.

Coordenadas: φ alrededor del eje; `s` = 0 en el canto de abajo de la cinturilla, 1 en el bajo.

- **Radio**: r(φ, s) = r0(φ) + (rh(φ) − r0(φ))·s, con r0 la piel bajo la cinturilla más 0,0045 y rh de la tabla; si en
  algún punto la piel (cadera, glúteo, muslo) más 0,020 queda por fuera, manda la piel más 0,020.
- **Altura del bajo medio** yh(φ) y **radio del bajo** rh(φ):

| φ | 0° | 45° | 90° | 135° | 180° |
| --- | --- | --- | --- | --- | --- |
| yh | 0,750 | 0,745 | 0,740 | 0,760 | 0,785 |
| rh | 0,215 | 0,235 | 0,265 | 0,245 | 0,225 |

- **Ondas**: 12 ondas en la vuelta, crestas hacia fuera en φ = 0°, 30°, 60°… (una en el centro de delante). En el bajo,
  ±0,022 de radio y ±0,012 de alto (la cresta sube, el valle baja); el valor de cada una crece con s^1,5 (nada junto a
  la cinturilla).
- **Malla**: 192 columnas (16 por onda) × 14 filas; cara de fuera y cara de dentro separadas 0,0010 y cosidas en el bajo
  (las dos se ven: la de dentro por el bajo y al trasluz).

### 4.12 Cordón del bajo de la falda (cordón)

Tubo de radio 0,0025, 8 lados, barrido por todo el bajo del vuelo siguiendo las ondas, centrado en el canto.

### 4.13 Braguita (tela de la braguita)

Piel recortada a 0,0025, una cara. Canto de arriba recto alrededor: y = 0,970 delante, 0,978 en el costado y 0,985 detrás
(queda bajo la cinturilla de la falda). En el costado, tira de 0,050 de alto (de 0,978 a 0,928). Entrepierna de 0,050 de
ancho.

| Pierna delante, \|x\| | 0,140 | 0,127 | 0,100 | 0,083 | 0,060 | 0,045 | 0,025 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| y | 0,928 | 0,915 | 0,880 | 0,858 | 0,825 | 0,805 | 0,777 |

| Pierna detrás, \|x\| | 0,145 | 0,110 | 0,075 | 0,045 | 0,025 |
| --- | --- | --- | --- | --- | --- |
| y | 0,905 | 0,858 | 0,817 | 0,790 | 0,777 |

Cantos con cordón del mismo color de 0,0020 de ancho y 0,0010 de alto. Sin costuras visibles.

## 5. Zonas de color

| Prenda | Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- | --- |
| top | tela | (0,0,0) | 1, 2, 3, 4, 5 | `#FD762B` (en sombra `#C44605`) |
| top | vivos | r | 6, 7, 9 | `#FDDC10` (ribete en sombra `#E1B302`) |
| top | adorno | g | 8 | `#FDDC10` |
| falda | vinilo | (0,0,0) | 11 | `#B0DC76` en la paleta; en la lámina, sobre blanco, `#DAF555` |
| falda | cinturilla | r | 10 | `#4F4648` |
| falda | cordón | g | 12 | `#F3880F` |
| braguita | tela | (0,0,0) | 13 | `#4F4648` |

El verde muy claro de la paleta (`#E8F9BD`) solo se ve en los brillos y en las zonas más claras del vinilo; no es una
zona. La lámina no trae variantes de color.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**:
  - Top: tronco, cara de dentro, costuras, vivos, triángulo y ribete, de la piel (triángulo propio); mangas, de la piel
    del brazo; cuello, de la piel más cercana de cuello y hombros, sin cabeza.
  - Falda: cinturilla, de la piel de la cadera; vuelo, por columna: `Hips` × (1 − 0,5·s) y el resto repartido entre
    `LeftUpperLeg` y `RightUpperLeg` según x (izquierda = 0,5 + x/0,2, entre 0 y 1); cordón, el de su punto del vuelo.
  - Braguita: de la piel.
- **Formas**: mapa con `sud.nearest_skin(..., 8, máscara)`. Top: tronco sin brazos para el tronco, piel del brazo para
  las mangas, cuello y hombros para el cuello. Falda: cinturilla, piel de la cadera; cada columna del vuelo, las 8 anclas
  de la piel de la cadera junto a su φ bajo la cinturilla (toda la columna se mueve igual). Braguita: piel de cadera y
  entrepierna. Sin partes rígidas.

| Prenda | Parte | Vértices | Triángulos |
| --- | --- | --- | --- |
| top | Tronco | 5 500 | 10 500 |
| top | Cara de dentro | 700 | 1 100 |
| top | Mangas (2) | 4 400 | 8 400 |
| top | Cuello | 1 100 | 2 000 |
| top | Costuras y cordón de la muñeca | 1 500 | 2 200 |
| top | Vivos (5) | 2 400 | 3 600 |
| top | Triángulo | 150 | 250 |
| top | Ribete del bajo | 1 400 | 2 400 |
| **top** | **Total** | **17 150 (máximo 18 000)** | **30 450** |
| falda | Cinturilla | 900 | 1 600 |
| falda | Vuelo (dos caras) | 5 800 | 10 800 |
| falda | Cordón | 1 600 | 3 000 |
| **falda** | **Total** | **8 300 (máximo 9 000)** | **15 400** |
| braguita | Braguita y cordones | 2 400 | 4 400 |
| **braguita** | **Total** | **2 400 (máximo 3 000)** | **4 400** |

## 7. Fases de trabajo

1. **Medir el cuerpo**: puntos del apartado 1, radios del cuello, radios del tronco a la altura de la falda y eje de
   cada brazo.
2. **Pieza principal**: tronco y mangas del top (4.1, 4.3) con la caída del delantero, y cara de dentro (4.2).
3. **Partes secundarias**: cuello (4.4), cinturilla (4.10), vuelo de la falda (4.11) y braguita (4.13).
4. **Detalles**: costuras (4.5), vivos (4.6, 4.7), triángulo (4.8), ribete (4.9) y cordón de la falda (4.12).
5. **Zonas**: marcar `COLOR_0` de cada prenda según el apartado 5.
6. **Pesos y formas**: apartado 6 y `mapa.write_map` por prenda.
7. **Pack**: tres `.glb` con su `.glb.import` y `.mapa`, `pack.json` con las tres piezas, créditos, tamaño y fila de
   `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: brillos, reflejos, sombras, fondo y marcos. No hay logotipos. Para más adelante: el top es de látex
  brillante; la falda, vinilo traslúcido brillante (opacidad de 0,4 a 0,5: se ven la braguita y el bajo de detrás); la
  braguita, mate. Hoy todo es opaco.
- **No se ve**:
  - Cierres del top, la falda y la braguita: no se ven; sin cierre.
  - Costura del costado y de debajo de la manga: no se ven (las tapa el brazo); no se hacen.
  - Costura vertical del cuello: no se ve; no se hace.
  - Mano y fin de la manga: la lámina no dibuja manos; la manga acaba en la muñeca (t = 2,00).
  - Canto de arriba de la braguita: no se ve (lo tapa la cinturilla); y = 0,970 a 0,985.
  - Cara de dentro del vuelo: no se ve sin el trasluz; se hace porque se ve por el bajo.
- **Medidas que el cuerpo obliga a ajustar**:
  - Pecho: el de la lámina es mayor y más alto (punto en y = 1,236 y pliegue en 1,176 a la escala de la lámina) que el
    del cuerpo (1,205 y 1,165). El arco se lleva a la misma proporción sobre el pecho del cuerpo: cruza la columna del
    pecho a 0,62 del alto del pecho por encima del pliegue (y = 1,192).
  - Cintura y cadera: la lámina es más estrecha en la cintura (0,117 de media anchura en y = 1,00) que el cuerpo
    (0,135); la cinturilla y el vuelo se miden sobre la piel.
  - Cuello: delante, el mentón está en y = 1,428; el canto de arriba se queda en 1,420.
- **Ambiguo en la lámina**:
  - Falda de una o dos capas: la vista de delante muestra dos bajos; el despiece, una sola tela. Por el trasluz, el
    bajo de arriba es el de detrás. Es una capa.
  - Adorno del pecho: en las vistas es un triángulo en punta hacia abajo; en el despiece, un rombo alargado. Se sigue la
    vista: triángulo.
  - Zona entre el cuello, los vivos diagonales y la línea horizontal: el mismo naranja que el resto y el despiece la
    dibuja cerrada. Es tela, sin abertura.
  - Vivo de delante junto al costado: en la vista de delante parece seguir por el costado hasta el arco; el perfil y el
    tres cuartos lo llevan bajo la axila. Se une con el de detrás bajo la axila.
  - Altura del bajo de la falda: las ondas y la cámara alta hacen variar la medida entre 0,70 y 0,81; se toma el bajo
    medio de la tabla de 4.11.
  - Parte de abajo del pecho bajo el arco: el mismo naranja que la tela en la lámina; es la piel (el despiece deja el
    arco abierto).
- Ante cualquier decisión visual no cubierta, Claude Code pregunta al usuario antes de decidir. Las decisiones técnicas
  puede tomarlas libremente.
