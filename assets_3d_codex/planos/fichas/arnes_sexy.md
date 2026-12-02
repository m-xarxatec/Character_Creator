# Plano de modelado — Top corto de rejilla, braguita de talle alto y arnés de tiras con ligas al muslo

> Conjunto negro de tres prendas que se ponen por separado: **top corto de rejilla** de rombos con cuello redondo,
> manga corta y ribetes lisos en cuello, mangas y bajo; **braguita** lisa de talle alto y pierna alta; y **arnés de
> tiras elásticas**: V bajo el top, dos bandas en la cintura y, en cada pierna, una tira delante y otra detrás que bajan
> a una **liga** al muslo. Sale de `planos/arnes sexy.png`. Parientes: `claude_traje_sexy_neos/` (pack modular de top y
> braguita), `claude_bodysuits/cortes.py` (piel recortada y separada), `claude_short_cuero/` (ligas al muslo, puente en
> el surco), `claude_bodysuits/generar_top_arnes.py` (tiras pegadas a la piel medidas con rayos desde el eje del
> tronco) y `claude_traje_top/` (ribetes, pespuntes, cara de dentro). Se siguen las fases del apartado 7 en orden. La
> revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código un pack **modular** de tres piezas (top, braguita y arnés), cada una con sus zonas de color, que
siguen a la piel con mapa del cuerpo; **20 000 vértices como máximo** el top, 4 000 la braguita y 8 000 el arnés.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_arnes_sexy/generar_arnes_sexy.py` (`~/.venvs/gamemolde_assets/bin/python`); una función por prenda, como `claude_traje_sexy_neos/` |
| Pack | `godot/packs/claude_arnes_sexy/` (`top_rejilla.glb`, `braguita_arnes.glb`, `arnes_tiras.glb`, sus `.glb.import` y `.mapa`, `pack.json`) |
| Pieza 1 | id `top_rejilla`, nombre «Top corto de rejilla»; ranura `ropa_torso`, `cubre: []` |
| Pieza 2 | id `braguita_arnes`, nombre «Braguita negra de talle alto»; ranura `ropa_piernas`, `cubre: []` |
| Pieza 3 | id `arnes_tiras`, nombre «Arnés de tiras con ligas»; ranura `accesorio`, `cubre: []` (como la falda de `traje_sexy_neos`) |
| Seguir al cuerpo | `sigue_al_cuerpo: true` en las tres, con `.mapa` |
| Licencia | `CC0-1.0`, autor «GameMolde» |

| Parte | Método | De dónde |
| --- | --- | --- |
| Superficie base del top (tronco y mangas) | Piel recortada (tronco y brazo hasta la manga), separada, una cara; tensa bajo el pecho | `cut_skin`, `refine_near`, `sleeve` de `claude_bodysuits/cortes.py`; caída bajo el pecho de `claude_vestido` |
| Rejilla | Parche con grosor sobre la superficie base: rejilla de nudos en coordenadas (h, s) proyectada sobre la superficie, cada celda un rombo con hueco y pared | parches con grosor de `traje_top`; `tr.clip` para el borde |
| Costura de la sisa | Tira fina barrida sobre la superficie base | costuras de `traje_futurista`; `ribbon` de `vestido_mangas_2` |
| Ribetes del cuello, mangas y bajo | Tira que abraza el canto; el del bajo y el de las mangas, anillo por rayos desde su eje | ribetes de `vestido_mangas_3`; `cuff` de `vestido_mangas`; ribete del bajo de `traje_sexy_neos` |
| Braguita | Piel recortada y separada, una cara, sin alisar; puente solo en el surco | `bottom` de `cortes.py`; tela de `short_cuero` |
| Cantos de la braguita, cara de dentro | Cordón barrido por el canto; franja de segunda cara | cordones de `traje_sexy_neos`; `edge_sheet` de `vestido_mangas_2` |
| Bandas, tiras en V, tiras de las ligas | Tiras planas con grosor barridas sobre la piel (curvas medidas con rayos) | tiras de `generar_top_arnes.py`; ligas y tirantes de `short_cuero` |
| Ligas | Banda cerrada alrededor del muslo, por θ | ligas de `short_cuero` |
| Pespuntes | Tiras finas barridas sobre las bandas y tiras | pespuntes de `traje_top` |

## 1. Ejes, puntos del cuerpo y medidas generales

Metros; Y arriba; el personaje mira a +Z; +X es su izquierda. Todo se da para el lado izquierdo (+X); el derecho es su
reflejo en x. Alturas desde el suelo.

- **φ (tronco)**: ángulo alrededor del eje x = 0, z = 0,025; 0° delante, 90° costado izquierdo, 180° detrás.
- **θ (muslo)**: ángulo alrededor del centro de la rodaja del muslo a esa altura; 0° delante, 90° por fuera (+X),
  180° detrás, 270° por dentro.
- **t (brazo)**: 0 en el hombro, 1 en el codo (0,242 m), medido por el eje del brazo; ψ alrededor de ese eje (0° delante).

Cada punto (φ, y), (θ, y) o (|x|, y) se proyecta sobre la piel y se separa su holgura.

| Punto medido en `cuerpo.glb` | Valor |
| --- | --- |
| Entrepierna (x = 0) | y = 0,771 a 0,780, z = 0,010 |
| Pliegue del glúteo en el centro | y = 0,800 (z = −0,030) |
| Media anchura del tronco, y = 0,98 / 1,03 / 1,06 / 1,10 / 1,14 / 1,20 / 1,24 | 0,141 / 0,129 / 0,124 / 0,127 / 0,132 / 0,148 / 0,159 |
| Cintura (lo más estrecho) | y = 1,060 |
| Centro delante, z en y = 0,98 / 1,03 / 1,06 / 1,16 / 1,20 | 0,138 / 0,133 / 0,136 / 0,139 / 0,136 |
| Centro detrás, z en y = 0,98 / 1,03 / 1,06 / 1,20 | −0,049 / −0,038 / −0,036 / −0,051 |
| Pecho, punto más saliente / pliegue bajo el pecho | y = 1,205, x = 0,074, z = 0,151 / y = 1,165 |
| Axila (costado, φ = 105°) | y = 1,232, x = 0,155, z = −0,015 |
| Pliegue delantero del brazo | x = 0,155 en y = 1,245; 0,145 en y = 1,280; 0,137 en y = 1,306 |
| Radio del cuello desde el eje, y = 1,41: φ = 0° / 60° / 90° / 120° / 180° | 0,051 / 0,050 / 0,066 / 0,079 / 0,054 |
| Hombro, codo (articulación) | (0,170; 1,320; 0,019), (0,331; 1,140; 0,020) |
| Radio del brazo desde su eje, t = 0,30 / 0,50 | 0,058 / 0,056 |
| Muslo en y = 0,685: centro (x; z), semiejes (x; z), contorno | (0,1095; 0,045), (0,0795; 0,0815), 0,504 |
| Muslo en y = 0,660 (lo mide el generador; valor de partida) | (0,113; 0,047), (0,078; 0,080), 0,497 |

**Escala de la lámina** (fila 1, panel 1, de delante; eje en px x = 176): canto del cuello delante en px 40 → y 1,380;
entrepierna en px 455 → y 0,778; 0,00145 m/px a lo alto y 0,0015 a lo ancho.

| Medida general | Valor |
| --- | --- |
| Top: alto delante, del cuello al canto de abajo del bajo | 0,238 (y = 1,380 a 1,142) |
| Top: largo de manga por fuera, del hombro al canto del ribete | 0,121 (t = 0 a 0,50) |
| Rejilla: paso del rombo (ancho × alto de la celda) / ancho del hilo / grosor | 0,020 × 0,020 / 0,003 / 0,0012 |
| Ribete del cuello / de la manga / del bajo: ancho visible | 0,010 / 0,014 / 0,016 |
| Braguita: alto delante, de la entrepierna al canto de arriba | 0,249 (y = 0,778 a 1,027) |
| Braguita: alto en el costado | 0,055 (y = 1,030 a 0,975) |
| Arnés: banda de arriba / banda de abajo (centro) | y = 1,100 / 1,055 |
| Arnés: ancho de banda / de tira en V / de tira de liga / de liga | 0,016 / 0,014 / 0,013 / 0,016 |
| Arnés: grosor de todas las tiras | 0,002 |
| Liga: centro / contorno (por la mitad del grosor) | y = 0,660 / 0,513 |

| Zona | Holgura a lo de debajo |
| --- | --- |
| Superficie base del top a la piel | 0,0020 |
| Superficie base bajo el pecho | recta del punto del pecho al ribete del bajo, nunca a menos de 0,0020 de la piel |
| Rejilla | cara de dentro en la superficie base; cara de fuera a 0,0032 de la piel |
| Superficie base de la manga al brazo | 0,0040 |
| Ribete del cuello | cara de fuera a 0,0045 de la piel; abraza el canto de la rejilla 0,004 por dentro |
| Ribete de la manga | cara de dentro a 0,0050 del brazo; cara de fuera a 0,0075 |
| Ribete del bajo | cara de dentro a 0,0040 de la piel (deja pasar las tiras en V); cara de fuera a 0,0065 |
| Costura de la sisa | 0,0005 sobre la cara de fuera de la rejilla |
| Braguita a la piel | 0,0025; 0,0010 en el canto |
| Braguita entre los glúteos | puente: la línea central queda 0,006 por debajo de la recta entre los dos glúteos |
| Bandas y tiras del arnés a la piel | 0,0015 |
| Tiras del arnés sobre la braguita | 0,0045 de la piel (0,0010 sobre la braguita) |
| Tira sobre banda (cruces) | 0,0005 sobre la banda |
| Liga a la piel del muslo | 0,0015 |
| Pespuntes sobre la tira | 0,0004 |

## 2. Lectura de la referencia

| Panel | Para qué sirve |
| --- | --- |
| Fila 1, 1 (delante) | Contorno del top, cuello, mangas, bajo, V, bandas, tiras delante, braguita, ligas; escala |
| Fila 1, 2 (tres cuartos delante) | Vuelo del pecho bajo la rejilla, recorrido de la tira de delante sobre la cadera |
| Fila 1, 3 (lado) | Alto de la braguita en el costado, bandas continuas, tira delante y detrás hasta la liga |
| Fila 1, 4 (tres cuartos detrás) | Braguita sobre el glúteo, tira de detrás sobre el glúteo |
| Fila 1, 5 (detrás) | Bajo del top detrás, bandas detrás, tiras detrás, pierna de la braguita detrás |
| Fila 2, top delante y detrás | Contorno del top suelto; rejilla continua sin costuras de costado |
| Fila 2, braguita delante y detrás | Contorno de la braguita suelta |
| Fila 2, arnés suelto | V, dos bandas, dos tiras por lado y ligas |
| Fila 2, muestra de rejilla | Forma del hueco (rombo de esquinas suaves) y ancho del hilo |
| Fila 2, muestra de elástico | Banda con dos líneas de pespunte en los cantos |
| Fila 3, detalle cuello | Ribete del cuello con cara de dentro visible detrás |
| Fila 3, detalle manga | Ribete de la manga que abraza la rejilla |
| Fila 3, detalle V | Las dos tiras de la V se juntan en punta sobre la banda |
| Fila 3, detalle cruce | Tira cosida sobre la banda |
| Fila 3, detalle liga | Liga cerrada con la tira cosida encima |
| Fila 3, muestra lisa | Tela de la braguita: punto liso mate |

Estilo: todo negro mate, tono sobre tono; rejilla gruesa de rombos; tiras elásticas planas de cantos rectos.

## 3. Lista de partes

| N.º | Prenda | Nombre | Descripción | Zona | Sigue a |
| --- | --- | --- | --- | --- | --- |
| 1 | top | rejilla del tronco | rombos con hueco del bajo al cuello y a la sisa | (0,0,0) | piel |
| 2 | top | rejilla de las mangas (2) | rombos con hueco de la sisa al ribete de la manga | (0,0,0) | piel del brazo |
| 3 | top | costuras de la sisa (2) | tira fina en la unión de tronco y manga | (0,0,0) | piel |
| 4 | top | ribete del cuello | tira que abraza el canto del cuello | r | piel |
| 5 | top | ribetes de las mangas (2) | anillo que abraza el canto de la manga | r | piel del brazo |
| 6 | top | ribete del bajo | anillo bajo el pecho que abraza el canto de abajo | r | piel |
| 7 | braguita | tela | braguita de talle alto y pierna alta, con la entrepierna | (0,0,0) | piel |
| 8 | braguita | cantos | cordón fino en la cintura y en las dos piernas | r | piel |
| 9 | braguita | cara de dentro | franja interior en la cintura | (0,0,0) | piel |
| 10 | arnés | tiras en V (2) | del bajo del top a la punta sobre la banda de arriba | (0,0,0) | piel |
| 11 | arnés | banda de arriba | anillo cerrado alrededor del tronco | r | piel |
| 12 | arnés | banda de abajo | anillo cerrado en la cintura | r | piel |
| 13 | arnés | tiras de delante (2) | de la banda de arriba a la liga, delante del muslo | (0,0,0) | piel |
| 14 | arnés | tiras de detrás (2) | de la banda de arriba a la liga, sobre el glúteo | (0,0,0) | piel |
| 15 | arnés | ligas (2) | banda cerrada alrededor del muslo | g | piel del muslo |
| 16 | arnés | pespuntes | dos líneas por banda y liga; dos por tira | r+g | piel |

## 4. Especificación de cada parte

### 4.1 Superficie base del top
No se exporta: es la superficie sobre la que se apoya la rejilla. Piel del tronco y de los brazos recortada por el
cuello (4.4), el bajo (4.6) y el canto de la manga (4.5), separada 0,0020 (0,0040 en la manga). Bajo el pecho, de
y = 1,142 a 1,185 y |x| ≤ 0,120 delante, la superficie va tensa: a cada x toma lo mayor entre la piel + 0,0020 y la
recta del punto más saliente del pecho al canto de arriba del ribete del bajo.

**Sisa** (corte entre tronco y manga; curva cerrada sobre la piel, simétrica delante y detrás en z):

| Punto | arriba | delante 1 | delante 2 | delante 3 | axila |
| --- | --- | --- | --- | --- | --- |
| (x; y) | (0,165; 1,388) | (0,150; 1,330) | (0,141; 1,300) | (0,152; 1,255) | (0,155; 1,232) |

Por detrás, los mismos puntos con z reflejado alrededor de z = 0,015. Curva suave (spline cerrada) por los nueve puntos.

### 4.2 Rejilla
Parche con grosor sobre la superficie base. Dos coordenadas por vértice de la superficie base:
- **Tronco**: h = φ · (contorno a esa altura) / 360° (largo horizontal desde el centro de delante) y s = distancia sobre
  la superficie desde el canto de arriba del ribete del bajo, medida por la malla (camino más corto).
- **Manga**: h = ψ · (contorno del brazo) / 360° y s = distancia sobre la superficie desde el canto del ribete de la
  manga hacia el hombro.

Nudos de la rejilla en (h, s) = (i · 0,010, j · 0,010) con i + j par (rombos de 0,020 × 0,020 con los lados a 45°). En
el centro de delante (h = 0) hay un nudo en s = 0. Cada celda es un rombo entre cuatro nudos; su hueco es el mismo rombo
encogido 0,0015 por cada lado (hilo de 0,003), de cuatro esquinas (a este tamaño las esquinas suaves de la muestra no
se distinguen). Cara de fuera a 0,0012 sobre la superficie base; pared del hueco de 0,0012 de alto hacia la superficie base.
La cara de dentro no se ve (queda sobre la piel) y no se hace.

Bordes: la rejilla se recorta por el cuello, el bajo, el canto de la manga y la sisa con el borde ajustado al contorno
(`tr.clip`); en esos bordes el hilo acaba 0,004 dentro del ribete o bajo la costura de la sisa. Las celdas cortadas
por el borde se cierran con el hilo del borde (sin huecos abiertos hacia fuera). Sin costura en los costados ni en los
hombros: la rejilla del tronco es continua.

### 4.3 Costuras de la sisa
Tira de 0,004 de ancho y 0,0010 de alto, barrida por la sisa (4.1), apoyada en la cara de fuera de la rejilla. Tapa
la unión de la rejilla del tronco y la de la manga.

### 4.4 Ribete del cuello
Tira que abraza el canto: 0,010 de ancho visible por fuera, 0,0025 de grueso, vuelta de 0,006 por dentro (cara de
dentro visible por detrás, como el detalle), canto de arriba redondeado (radio 0,0012).

**Canto de arriba del cuello** (radio desde el eje):

| φ | 0° | 30° | 60° | 90° | 120° | 150° | 180° |
| --- | --- | --- | --- | --- | --- | --- | --- |
| y | 1,380 | 1,386 | 1,398 | 1,408 | 1,412 | 1,411 | 1,410 |
| r | 0,060 | 0,064 | 0,070 | 0,078 | 0,074 | 0,066 | 0,062 |

El ribete baja 0,010 por la piel desde ese canto.

### 4.5 Ribetes de las mangas
Anillo alrededor del brazo, en el plano perpendicular a su eje: canto del bajo en t = 0,50, canto de arriba en
t = 0,442 (0,014 a lo largo del eje). Sección: banda de 0,014 × 0,0025 con cara de dentro a 0,0050 del brazo, medida con
rayos desde el eje del brazo (64 rayos), canto del bajo redondeado (radio 0,0012). La rejilla de la manga entra 0,004
bajo el canto de arriba.

### 4.6 Ribete del bajo
Anillo alrededor del tronco, medido con rayos desde el eje (96 rayos) y tenso: a cada altura toma la envolvente
convexa de la rodaja + 0,0040 (no entra bajo el pecho ni en el surco de la espalda). Ancho 0,016, grueso 0,0025, canto de
abajo redondeado (radio 0,0012).

| φ | 0° | 45° | 90° | 135° | 180° |
| --- | --- | --- | --- | --- | --- |
| y canto de abajo | 1,142 | 1,143 | 1,144 | 1,145 | 1,146 |
| y canto de arriba | 1,158 | 1,159 | 1,160 | 1,161 | 1,162 |

Cara de dentro de 0,006 en el canto de abajo (se ve al mirar de abajo arriba).

### 4.7 Braguita (tela)
Piel recortada a 0,0025, una cara, **sin alisar** (sigue a la piel en la ingle y en la entrepierna). Solo en el surco
del glúteo hace puente: la línea central queda 0,006 por debajo de la recta entre los dos glúteos, colgada de los dos.
Entrepierna de 0,016 de ancho (|x| ≤ 0,008), `leg_max` 0,4.

**Canto de arriba** (recto alrededor):

| φ | 0° | 45° | 90° | 135° | 180° |
| --- | --- | --- | --- | --- | --- |
| y | 1,027 | 1,028 | 1,030 | 1,030 | 1,030 |

**Pierna, delante** (media anchura; el punto más alto, redondeado con radio 0,010, en φ = 95°, y = 0,975):

| |x| | 0,140 | 0,125 | 0,105 | 0,085 | 0,065 | 0,048 | 0,033 | 0,020 | 0,008 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| y | 0,975 | 0,955 | 0,925 | 0,890 | 0,855 | 0,825 | 0,800 | 0,786 | 0,778 |

**Pierna, detrás** (media anchura; deja al aire la parte de abajo y de fuera del glúteo):

| |x| | 0,140 | 0,135 | 0,120 | 0,100 | 0,080 | 0,055 | 0,030 | 0,008 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| y | 0,975 | 0,940 | 0,900 | 0,860 | 0,825 | 0,800 | 0,785 | 0,778 |

### 4.8 Cantos de la braguita
Cordón de 0,0030 de ancho y 0,0010 de alto, barrido por el canto de arriba y por el de las dos piernas, centrado en el
canto y apoyado en la tela.

### 4.9 Cara de dentro de la braguita
Franja de 0,010 por dentro del canto de arriba (se ve desde arriba). El resto queda sobre la piel y no se hace.

### 4.10 Bandas del arnés
Dos anillos cerrados alrededor del tronco, medidos con rayos desde el eje (96 rayos), a 0,0015 de la piel y tensos por
detrás (envolvente convexa de la rodaja, sin entrar en el surco de la espalda). Sección rectangular de cantos
redondeados (radio 0,0005), 0,016 × 0,002.

| Banda | Canto de abajo | Canto de arriba |
| --- | --- | --- |
| banda de arriba | 1,092 | 1,108 |
| banda de abajo | 1,047 | 1,063 |

Horizontales, a la misma altura en todo el contorno.

### 4.11 Tiras en V
Dos tiras planas de 0,014 × 0,002, a 0,0015 de la piel. Cada una va recta (vista de delante) del bajo del top al centro
de la banda de arriba:

| Punto de la línea central | (|x|; y) |
| --- | --- |
| Arriba (bajo el ribete del bajo del top) | (0,084; 1,156), extremo recto |
| Abajo (punta de la V, sobre la banda) | (0,000; 1,104) |

Abajo, las dos tiras se cortan en x = 0 con un corte en inglete (la V queda cerrada en punta) y se apoyan 0,0005
sobre la banda de arriba. Arriba entran 0,014 bajo el ribete del bajo del top (cuando el top no está puesto, se ve el
extremo recto en y = 1,156).

### 4.12 Tiras de delante y de detrás
Tiras planas de 0,013 × 0,002. Cada una nace en el canto de arriba de la banda de arriba (y = 1,108, extremo recto),
pasa sobre las dos bandas (0,0005 sobre ellas), baja sobre la braguita (0,0045 de la piel) y acaba sobre la liga, en su
canto de abajo (y = 0,652), con extremo recto. Su línea central es la curva sobre la piel que une los puntos de la
tabla, en recta vista desde delante (o desde detrás), tensa: no entra en el pliegue de la ingle ni en el del glúteo
(puente recto entre glúteo y muslo).

| Tira | Arriba (banda) | Por la braguita | Abajo (liga) |
| --- | --- | --- | --- |
| delante | φ = 33°, y = 1,108 | (|x| = 0,082; y = 0,900) | θ = 345°, y = 0,652 |
| detrás | φ = 150°, y = 1,108 | (|x| = 0,070; y = 0,880) | θ = 200°, y = 0,652 |

### 4.13 Ligas
Banda cerrada alrededor del muslo, por θ, centro en y = 0,660 (canto de abajo 0,652, canto de arriba 0,668), a
0,0015 de la piel; sección de 0,016 × 0,002 con cantos redondeados (radio 0,0005). Sin cierre ni hebilla.

### 4.14 Pespuntes
Tiras de 0,0007 de ancho, línea continua, a 0,0020 de cada canto: dos por banda, dos por liga y dos por tira (V,
delante y detrás). En las tiras acaban 0,003 antes de cada extremo.

## 5. Zonas de color

| Prenda | Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- | --- |
| top | rejilla | (0,0,0) | 1, 2, 3 | `#161616` |
| top | ribetes | r | 4, 5, 6 | `#121212` |
| braguita | tela | (0,0,0) | 7, 9 | `#141414` |
| braguita | cantos | r | 8 | `#111111` |
| arnés | tiras | (0,0,0) | 10, 13, 14 | `#151515` |
| arnés | bandas | r | 11, 12 | `#151515` |
| arnés | ligas | g | 15 | `#151515` |
| arnés | pespuntes | r+g | 16 | `#0E0E0E` |

La lámina no trae variantes de color.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**: todo de la piel cercana; ninguna parte rígida.
  - Top: rejilla del tronco, costuras de la sisa y ribetes del cuello y del bajo, de la piel del tronco (máscara sin
    brazos); rejilla de las mangas y sus ribetes, de la piel del brazo (`LeftUpperArm`, `LeftShoulder`).
  - Braguita: piel de cadera y entrepierna; lo de x > 0,02 solo con anclas de la cadera o pierna izquierda y lo de
    x < −0,02 con las de la derecha.
  - Arnés: bandas y tiras en V, piel del tronco; tiras de delante y de detrás, piel de su punto con la máscara por
    lado; ligas, solo anclas del muslo de su lado (`LeftUpperLeg` / `RightUpperLeg`).
- **Formas**: mapa con `sud.nearest_skin(..., 8, máscara)` y las mismas máscaras; altura sobre la piel guardada en el
  mapa para la rejilla, los ribetes, las bandas y las tiras.

| Prenda | Parte | Vértices | Triángulos |
| --- | --- | --- | --- |
| top | Rejilla del tronco (unas 1 150 celdas) | 11 500 | 20 700 |
| top | Rejilla de las mangas (2 × 200 celdas) | 4 000 | 7 200 |
| top | Costuras de la sisa | 500 | 800 |
| top | Ribete del cuello | 800 | 1 400 |
| top | Ribetes de las mangas | 1 000 | 1 800 |
| top | Ribete del bajo | 1 200 | 2 200 |
| **top** | **Total** | **19 000 (máximo 20 000)** | **34 100** |
| braguita | Tela | 2 700 | 5 100 |
| braguita | Cantos | 600 | 1 000 |
| braguita | Cara de dentro | 300 | 500 |
| **braguita** | **Total** | **3 600 (máximo 4 000)** | **6 600** |
| arnés | Bandas (2) | 1 600 | 3 000 |
| arnés | Tiras en V (2) | 300 | 500 |
| arnés | Tiras de delante y detrás (4) | 2 000 | 3 600 |
| arnés | Ligas (2) | 1 300 | 2 400 |
| arnés | Pespuntes | 2 200 | 3 000 |
| **arnés** | **Total** | **7 400 (máximo 8 000)** | **12 500** |

La rejilla lleva unos 10 vértices por celda (4 esquinas del hueco arriba, 4 al pie de la pared y 1 nudo, más los del
borde); la superficie base no se exporta.

## 7. Fases de trabajo

1. **Medir el cuerpo**: puntos del apartado 1, radios del cuello, eje del brazo, rodajas del muslo de y = 0,64 a 0,70.
2. **Superficie base del top**: corte por cuello, bajo, mangas y sisa; tensa bajo el pecho (4.1).
3. **Rejilla**: coordenadas (h, s), nudos, huecos, pared y recorte por los bordes (4.2).
4. **Ribetes y costuras de la sisa** del top (4.3 a 4.6).
5. **Braguita**: tela, puente del surco, cantos y cara de dentro (4.7 a 4.9).
6. **Arnés**: bandas (4.10), tiras en V (4.11), tiras de delante y de detrás (4.12), ligas (4.13), pespuntes (4.14).
7. **Zonas**: `COLOR_0` de cada prenda según el apartado 5.
8. **Pesos y formas**: apartado 6 y `mapa.write_map` por prenda.
9. **Pack**: tres `.glb` con su `.glb.import` y `.mapa`, `pack.json` con las tres piezas, créditos y fila de
   `plan_assets.md`.

## 8. Notas para resolver dudas

- La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.
- No se modela: brillos, sombras, fondo, marcos de los paneles ni las muestras de tela. No hay logotipos. Para más
  adelante: el acabado mate y el relieve de punto del elástico.
- Deducido: la lámina no trae medidas; la escala sale de encajar el cuello y la entrepierna en el cuerpo. El paso de la
  rejilla (0,020) sale de contar unos 15 rombos de axila a axila delante. La costura de la sisa no se ve en la lámina:
  hace falta para unir la rejilla del tronco y la de la manga.
- Deducido: pack modular porque la fila 2 muestra las tres prendas sueltas. El arnés va en `accesorio` para poder
  llevarlo con el top y la braguita a la vez.
- Ambiguo: entrepierna de la braguita. La lámina la dibuja de unos 0,030; se toma 0,016 (estrecha y sin alisar, como
  las braguitas y bodies aprobados).
- Ambiguo: tiras de las ligas. La vista de delante las pone en la parte de dentro del frente del muslo y la de detrás en
  la de dentro de la espalda; se toman θ = 345° y 200° en la liga. La vista de tres cuartos detrás muestra una tira
  corta del bajo del top a la banda de arriba en el costado que no sale en ninguna otra vista: no se hace.
- Ambiguo: las tiras en V salen del bajo del top; se toman como parte del arnés (la fila 2 las dibuja en el arnés
  suelto), metidas bajo el ribete del bajo.
- No se ve: cierres del top, la braguita, las bandas y las ligas (sin cierre); cara de dentro de la rejilla (queda
  sobre la piel).
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes de
  decidir. Las decisiones técnicas puede tomarlas libremente.
