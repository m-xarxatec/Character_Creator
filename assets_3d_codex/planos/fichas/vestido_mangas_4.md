# Plano de modelado — Vestido menta y negro de cuello mao con lazo, fajín, paneles en punta y mangas abullonadas sueltas

> Conjunto de una pieza: **corpiño menta** sin mangas con **cuello mao negro**, abertura delantera en almendra con
> ribete negro y pechera menta pálida, **lazo negro** al cuello, **fajín negro**, **dos paneles menta** (delante y
> detrás) ribeteados y acabados en punta, y **mangas negras sueltas abullonadas** con cresta fruncida, puño ancho gris y
> volante doble. Sale de `planos/vestido mangas 4.png` (cinco vistas, despiece y seis detalles). Parientes:
> `claude_vestido_mangas/generar_vestido_mangas.py` (ficha `vestido_mangas.md`) y
> `claude_vestido_mangas_2/generar_vestido_mangas_2.py` (ficha `vestido_mangas_2.md`). Se siguen las fases del apartado 7
> en orden. La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código el conjunto completo en **una sola pieza** con siete zonas de color, que sigue a la piel con mapa del
cuerpo, con 25 000 vértices como máximo.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_vestido_mangas_4/generar_vestido_mangas_4.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_vestido_mangas_4/` (`vestido_mangas_4.glb`, `.glb.import`, `.mapa`, `pack.json`) |
| Pieza | id `vestido_mangas_4`, nombre «Vestido menta y negro con lazo y mangas abullonadas» |
| Ranura | `ropa_torso`, `cubre: ["ropa_piernas"]` (como los parientes) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`, con `.mapa`; formas del pecho propias (`FORMAS_PROPIAS`) |
| Licencia | `CC0-1.0`, autor «GameMolde»; fila en `CREDITOS.md` y `godot/CREDITOS.txt`; tamaño en `CLAUDE_MAX_BYTES` (PROVISIONAL) |

Qué es igual y qué cambia:

| Parte | Respecto a los parientes |
| --- | --- |
| Envolvente (`env`, `senv`), eje largo del brazo (`lax_at`), `skin_radius`, `skin_r`, `arm_tris`, `tube`, `tube_mesh`, pesos por `t`, `.glb` y mapa | **Igual** (`vestido_mangas` y `_2`) |
| Cuello mao (`collar`) | **Igual** que `_2` en alturas y radios; **cambian** el hueco delantero (0,020) y el pespunte; se añade la tapeta trasera |
| Corpiño por piel recortada (`bodice`, `edge_sheet`), sisa en elipse | Mismo método y misma sisa que `_2`; **cambia** el contorno: cuerpo entero hasta el fajín, sin faldones ni costados abiertos, con abertura central |
| Sisas | **Cambia**: ribete ancho de 0,011 en vez de cordón de 0,005 |
| Falda | **Cambia**: dos paneles sueltos que salen del fajín, separados desde arriba, en punta; sin parte cerrada ni cordones |
| Ribetes de los bordes | Mismo método (`trim_path`, inglete) que `_2` |
| Manga (globo) | Mismo método que `_2`; **cambian** los radios, el puño y los volantes |
| Arranque de la manga | **Cambia**: cresta fruncida + goma estrecha + dos lengüetas, en lugar de puño fruncido ancho |
| Puño ancho gris, fajín, lazo, pechera, ribete de la abertura | **Nuevo** |
| Volantes de hombro, faldones, cordones, cinta de arriba, tiras de costado | **No están** |
| Zonas | **Cambia**: siete |

## 1. Ejes, puntos del cuerpo y medidas generales

- Metros; **Y arriba, mira a +Z, +X es su izquierda**. Todo es simétrico en x = 0.
- **Acimut `phi`** alrededor del eje vertical (x = 0, z = 0,03): 0° delante, ±90° costados, 180° detrás.
- **`t` del brazo**: 0 en `LeftUpperArm`, 1 en `LeftLowerArm`, 2 en `LeftHand`; largos 0,242 y 0,238. **Ángulo `a`**
  alrededor del brazo: 0° hacia fuera y arriba, +90° hacia atrás.
- **Escala de la lámina**: 0,0021 m por píxel en altura (punta del hombro, px 62 = y 1,385) y en las piezas sueltas;
  0,00235 en las anchuras del fajín y los paneles (el maniquí es más estrecho de cadera que el cuerpo).

Puntos medidos en `cuerpo.glb` (el generador los vuelve a medir):

| Punto | Valor |
| --- | --- |
| `LeftUpperArm` / `LeftLowerArm` / `LeftHand` | (0,170; 1,320; 0,019) / (0,331; 1,140; 0,020) / (0,453; 1,016; 0,183) |
| `Neck` / `Head` / `Hips` | (0; 1,414; 0,005) / (0; 1,515; 0,044) / (0; 0,874; 0,013) |
| Mentón (punto más bajo) | (0; 1,443; 0,107) |
| Hombro en x = 0,15 | y = 1,382 |
| Punta del pecho / bajo del pecho | (±0,070; 1,209; 0,152) / y = 1,150 |
| Tronco a y = 1,28 / 1,22 / 1,14 | media anchura 0,155 / 0,153 / 0,132; z −0,075–0,128 / −0,068–0,152 / −0,047–0,142 |
| Cintura a y = 1,10 / 1,08 / 1,06 | media anchura 0,128 / 0,126 / 0,124; z −0,043–0,140 / −0,039–0,138 / −0,038–0,138 |
| Cadera a y = 0,94 / 0,90 / 0,85 / 0,80 | media anchura 0,138 / 0,155 / 0,166 / 0,179; z −0,062–0,136 / −0,090–0,127 / −0,092–0,118 / −0,084–0,118 |
| Muslo y rodilla a y = 0,60 / 0,45 | borde exterior 0,185 / 0,200; z −0,027–0,114 / −0,033–0,080 |
| Entrepierna | y = 0,771 |
| Radio del brazo a t = 0,40 / 0,55 | 0,039–0,056 / 0,037–0,050 |
| Distancia del eje del brazo al tronco en el plano de t = 0,40 / 0,50 | 0,115 / 0,148 |
| Mano desde el eje, máximo, a t = 1,9 / 2,1 / 2,2 / 2,3 / 2,4 / 2,5 | 0,025 / 0,052 / 0,078 / 0,100 / 0,099 / 0,059 |

Medidas generales:

| Medida | Valor |
| --- | --- |
| Cuello: costura con el corpiño | delante y = 1,378; costados 1,405; detrás 1,410 |
| Cuello: borde de arriba | detrás 1,462; costados 1,452; esquinas redondas de delante (phi = ±35°) 1,434 |
| Cuello: alto | 0,052 detrás; 0,047 en el costado |
| Corpiño: ancho de hombros (borde del ribete de la sisa) | x = ±0,148 en y = 1,385 |
| Corpiño: bajo (tapado por el fajín) | y = 1,062 |
| Abertura delantera | de y = 1,378 a 1,102; ancho máximo 0,046 en y = 1,180 |
| Fajín | de y = 1,058 a 1,102 (alto 0,044); media anchura 0,136 |
| Paneles: esquinas / punta | y = 0,589 / y = 0,449 (delante y detrás) |
| Paneles: largo visto (del fajín a la punta) | 0,609 |
| Lazo: de punta a punta de las aletas / alto total | 0,178 / 0,213 |
| Manga: de la cresta al filo del volante | t = 0,385 a 2,395 |
| Puño ancho | alto 0,050; radio 0,103 → 0,105 |
| Grosor de la tela | 0,002 (volantes 0,0012) |

Holguras (cara de dentro a la piel):

| Zona | Holgura |
| --- | --- |
| Corpiño | 0,004 |
| Pechera | 0,002 |
| Cuello | 0,006 a 0,010 al cuello; ≥ 0,008 al mentón y a la mandíbula |
| Sisa | 0,004 |
| Fajín | 0,001 sobre la cara de fuera del corpiño y de los paneles |
| Panel: y = 1,06 / 0,90 / ≤ 0,80 | 0,006 / ≥ 0,008 / ≥ 0,010 |
| Colas y aletas del lazo | 0,001 a 0,003 sobre el corpiño (aletas, separadas hasta 0,012 en el extremo) |
| Goma de la manga | 0,006 |
| Globo | ≥ 0,008 a la piel; ≥ 0,020 al corpiño y a los paneles |
| Puño y volantes | ≥ 0,008 a la muñeca y a la mano (pulgar) |

## 2. Lectura de la referencia

| Panel | Para qué sirve |
| --- | --- |
| Fila 1, vista 1 (frente) | Anchos y alturas, abertura en almendra, pechera, lazo, fajín, panel, perfil de la manga |
| Fila 1, vista 2 (tres cuartos delante) | Relieve del lazo, dos lengüetas de la manga, panel despegado del costado |
| Fila 1, vista 3 (perfil) | Sisa en elipse, caída del panel, cuello inclinado, tapeta trasera, costura del hombro, posición de las lengüetas |
| Fila 1, vistas 4 y 5 (detrás) | Espalda entera, costuras, panel de detrás, cuello cerrado por detrás con costura |
| Fila 2, corpiño | Contornos, ancho de los ribetes, bajo ribeteado, costuras de princesa |
| Fila 2, paneles | Contorno exacto, inglete, costura central solo en el de detrás |
| Fila 2, mangas | Perfil del globo y proporción de cresta, puño y volantes |
| Fila 2, fajín y lazo | Banda cerrada lisa; aletas, nudo y colas |
| Detalle 1 | Cuello: esquinas redondas, pico, canto y pespunte |
| Detalle 2 | Cresta, goma fruncida, pliegues y lengüeta; ribete redondeado de la sisa |
| Detalle 3 | Fajín: canto y pespuntes |
| Detalle 4 | Inglete de la punta |
| Detalle 5 | Puño y volante doble |
| Detalle 6 | Tela negra: solo color |

**Estilo**: tela lisa mate, dos colores, bordes limpios; volumen solo en las mangas, los volantes y el lazo.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona de color | Rígida o sigue a la piel |
| --- | --- | --- | --- | --- |
| 1 | corpiño | Delantero y espalda sin mangas, hasta la cintura, con abertura central | menta | Sigue a la piel |
| 2 | costuras del corpiño | Princesa delante y detrás, central de detrás, hombros | menta | Sigue a la piel |
| 3 | pechera | Tela pálida vista dentro de la abertura | pechera | Sigue a la piel |
| 4 | ribete de la abertura | Dos tiras negras a los lados de la almendra | ribetes | Sigue a la piel |
| 5 | ribetes de sisa | Tira redondeada alrededor de cada sisa | ribetes | Sigue a la piel |
| 6 | cuello | Cuello mao con hueco y esquinas redondas delante, tapeta detrás | ribetes | Sigue a la piel |
| 7 | fajín | Banda cerrada en la cintura | fajín y lazo | Sigue a la piel |
| 8 | lazo | Nudo, dos aletas y dos colas | fajín y lazo | Sigue a la piel |
| 9 | paneles | Delante y detrás, en punta | menta | Sigue a la piel |
| 10 | costura del panel | Central, solo detrás | menta | Sigue a la piel |
| 11 | ribetes de los paneles | Lados y punta, con inglete | ribetes | Sigue a la piel |
| 12 | crestas | Volante fruncido hacia arriba en lo alto de cada manga | mangas | Sigue a la piel |
| 13 | gomas | Banda fruncida estrecha bajo la cresta | mangas | Sigue a la piel |
| 14 | lengüetas | Dos tiras cortas por manga que cuelgan de la goma | mangas | Siguen a su punto de la goma |
| 15 | globos | Manga abullonada | mangas | Sigue al brazo por `t` |
| 16 | puños | Banda ancha lisa | puños | Sigue al brazo por `t` |
| 17 | volantes de arriba | Volante opaco bajo el puño | mangas | Sigue al brazo por `t` |
| 18 | volantes de abajo | Volante de gasa que asoma | gasa | Sigue al brazo por `t` |

## 4. Especificación de cada parte

### 4.1 Corpiño y costuras (partes 1 y 2)

- **Método**: piel del tronco copiada de y = 1,05 a 1,43, recortada con `tr.clip`, separada 0,004, alisada (tela
  tensa; sin meterse entre los pechos ni bajo el pecho, con la envolvente y `CAIDA`).
- **Contorno**: costura del cuello (apartado 1); hombro entre cuello y sisa; sisa; costado cerrado de y = 1,225 a
  1,062; bajo recto en y = 1,062.
- **Sisa**: elipse en el plano (z, y) de centro (0,015; 1,304), semiejes 0,060 (z) y 0,079 (y), de y = 1,225 a 1,383.

  | y | 1,385 | 1,360 | 1,330 | 1,285 | 1,255 | 1,225 |
  | --- | --- | --- | --- | --- | --- | --- |
  | \|x\| del borde exterior (frente) | 0,148 | 0,143 | 0,140 | 0,139 | 0,146 | 0,155 |

- **Silueta bajo la sisa** (media anchura): la de la piel + 0,006: 0,147 en y = 1,18; 0,138 en 1,14; 0,134 en 1,10;
  0,131 en 1,06.
- **Borde de la abertura**: el de la tabla del 4.2, con la tela metida 0,003 bajo el ribete.
- **Grosor**: una cara con vuelta interior de 0,015 en sisas, abertura y cuello; el bajo queda tapado por el fajín, sin
  vuelta. El resto del interior no se ve y no se hace.
- **Ribete del bajo** (despiece, 0,009 de alto): tapado por el fajín en todas las vistas; no se hace.
- **Costuras**: surco en relieve, tira de 0,0015 de ancho y 0,0004 de alto.

  | Costura | Puntos (y; \|x\|) |
  | --- | --- |
  | Princesa delante | (1,288; 0,139 en la sisa) (1,270; 0,130) (1,250; 0,121) (1,215; 0,107) (1,160; 0,098) (1,102; 0,094) |
  | Princesa detrás | (1,270; 0,109) (1,230; 0,102) (1,180; 0,093) (1,102; 0,082) |
  | Central detrás | x = 0, de 1,410 a 1,102 |
  | Hombro | del cuello (phi = 90°, y = 1,405) a lo alto de la sisa (z = 0,015) |

### 4.2 Abertura, pechera y ribete (partes 3 y 4)

- **Media anchura de la abertura (borde interior del ribete)**:

  | y | 1,378 | 1,360 | 1,347 | 1,326 | 1,305 | 1,284 | 1,263 | 1,242 | 1,221 | 1,190 | 1,180 | 1,158 | 1,137 | 1,116 | 1,102 |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | \|x\| | 0,007 | 0,0078 | 0,0084 | 0,0105 | 0,0147 | 0,0168 | 0,0189 | 0,0210 | 0,0220 | 0,0230 | 0,0230 | 0,0210 | 0,0190 | 0,0158 | 0,0116 |

  Curva suave, sin vértices; abajo la corta el fajín.
- **Pechera**: piel copiada entre esos bordes más 0,012 por cada lado, a 0,002 de la piel y 0,004 bajo la cara de fuera
  del corpiño; de y = 1,372 a 1,090; tensa entre los pechos; una cara, sin canto (los bordes quedan tapados).
- **Ribete**: una tira a cada lado, barrida por el borde, ancho 0,014 (0,0135 en el fajín), alto 0,0015 sobre la tela,
  vuelta por el canto interior hasta la pechera; de la costura del cuello al fajín. Borde exterior en y = 1,158:
  |x| = 0,036. De y = 1,378 a 1,196 queda en parte tapado por las colas del lazo.

### 4.3 Ribetes de sisa (parte 5)

- Tira cerrada por el contorno de la sisa, 64 tramos; ancho 0,011 hacia la tela, perfil redondeado de 5 puntos, alto
  0,003 en el centro y 0,001 en el borde interior; abraza el canto y vuelve 0,004 por dentro.

### 4.4 Cuello (parte 6)

- **Método**: `collar` de `_2`; rejilla `phi` × altura de 64 × 6, dos caras, grosor 0,002, canto de arriba redondo.

  | `phi` | 0° (borde del hueco) | 12° | 35° | 90° | 180° |
  | --- | --- | --- | --- | --- | --- |
  | y de la costura | 1,378 | 1,379 | 1,388 | 1,405 | 1,410 |
  | y del borde de arriba | 1,392 | 1,415 | 1,434 | 1,452 | 1,462 |
  | Radio abajo / arriba (desde z = 0,03) | 0,054 / 0,062 | 0,055 / 0,062 | 0,060 / 0,061 | 0,072 / 0,057 | 0,066 / 0,055 |

- **Delante**: las dos hojas acaban en esquina redonda de radio 0,018 y bajan curvas; hueco entre ellas de 0,020 en
  y = 1,392 y de 0,014 en la costura, tapado abajo por el nudo. Por el hueco se ve la cara interior del cuello.
- **Pespuntes**: tira de 0,0012 × 0,0003 a 0,003 del borde de arriba y del canto delantero, y otra a 0,003 de la costura.
- **Tapeta trasera** (vistas 3 y 4): rectángulo vertical en phi = 180°, ancho 0,014, de y = 1,414 a 1,448, alto 0,004
  sobre el cuello, cantos redondos 0,002; a su lado, costura vertical en phi = 172° de ancho 0,0012.

### 4.5 Fajín (parte 7)

- Banda barrida alrededor del tronco sobre la envolvente + corpiño: 96 columnas × 4 filas, de y = 1,058 a 1,102; media
  anchura 0,136 en x; z de −0,050 a 0,150; cara de fuera vertical, grosor 0,003, cantos superior e inferior vistos y
  redondos (0,0015); dentro, solo vuelta de 0,004.
- Pespuntes a 0,003 de cada borde: tira de 0,0012 × 0,0003. Sin hebilla, nudo ni cierre visto.

### 4.6 Lazo (parte 8)

Sobre la piel del pecho + corpiño; x hacia fuera, izquierda y derecha simétricas.

- **Nudo**: bloque redondeado de 0,021 (x) × 0,026 (y) × 0,014 (z), centro en (0; 1,381), apoyado en la costura del
  cuello; tapa el bajo del hueco; perfil vertical abombado con tres pliegues verticales de 0,0008. 16 × 8.
- **Aletas**: cinta doblada (bucle plano) que sale del nudo a y = 1,386 y cae hacia fuera; dos capas separadas 0,003 en
  el nudo y 0,008 en el extremo (el canto del bucle se ve por abajo), grosor 0,0015.

  | Recorrido (0 nudo → 1 extremo) | 0 | 0,15 | 0,35 | 0,60 | 1 |
  | --- | --- | --- | --- | --- | --- |
  | Centro x | 0,010 | 0,026 | 0,043 | 0,057 | 0,076 |
  | Centro y | 1,386 | 1,382 | 1,363 | 1,342 | 1,308 |
  | Ancho | 0,012 | 0,020 | 0,027 | 0,031 | 0,033 |

  Extremo recto, cortado a 90° del recorrido: esquina de fuera (0,089; 1,321), de abajo (0,061; 1,304). Pliegue central
  de 0,002 que nace en el nudo y muere en 0,40. 12 secciones × 8 puntos por aleta.
- **Colas**: cinta plana de 0,0015 de grosor, dos caras; caen del nudo por encima del ribete de la abertura.

  | y | 1,372 | 1,347 | 1,326 | 1,305 | 1,284 | 1,263 | 1,242 | 1,221 | 1,196 |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | Centro \|x\| | 0,012 | 0,019 | 0,024 | 0,028 | 0,0315 | 0,034 | 0,035 | 0,036 | 0,036 |
  | Ancho | 0,012 | 0,018 | 0,021 | 0,023 | 0,025 | 0,025 | 0,025 | 0,025 | 0,026 |

  Extremo inferior recto en y = 1,196 con la esquina de dentro 0,002 más baja. 14 secciones × 4 lados.

### 4.7 Paneles, costura y ribetes (partes 9 a 11)

- **Método**: una rejilla por panel (x relativa × altura), 17 columnas × 22 filas, con el contorno ajustado a la tabla,
  dos caras y canto (0,002). Empieza en y = 1,066, dentro del fajín (los 0,008 de arriba, una cara). Costados abiertos
  desde el fajín, sin unión entre paneles.
- **Media anchura (borde exterior del ribete)**, iguales delante y detrás salvo lo indicado:

  | y | Delante | Detrás |
  | --- | --- | --- |
  | 1,058 | 0,114 | 0,113 |
  | 1,017 | 0,120 | 0,115 |
  | 0,992 | 0,125 | 0,122 |
  | 0,967 | 0,129 | 0,127 |
  | 0,942 | 0,132 | 0,132 |
  | 0,917 | 0,135 | 0,135 |
  | 0,891 | 0,137 | 0,136 |
  | 0,841 | 0,139 | 0,137 |
  | 0,790 | 0,137 | 0,135 |
  | 0,740 | 0,135 | 0,134 |
  | 0,690 | 0,133 | 0,131 |
  | 0,640 | 0,131 | 0,130 |
  | 0,589 (esquina) | 0,129 | 0,128 |
  | 0,564 | 0,122 | 0,119 |
  | 0,539 | 0,099 | 0,096 |
  | 0,514 | 0,075 | 0,072 |
  | 0,489 | 0,048 | 0,046 |
  | 0,463 | 0,020 | 0,018 |
  | 0,449 (punta) | 0 | 0 |

  Esquinas vivas (radio 0,003); los lados de la punta, rectos con abombado de 0,003; punta viva.
- **Perfil en el centro (x = 0)**, cara de fuera:

  | y | 1,06 | 1,00 | 0,95 | 0,90 | 0,85 | 0,80 | 0,60 | 0,50 | 0,449 |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | z delante | 0,146 | 0,149 | 0,153 | 0,156 | 0,158 | 0,158 | 0,158 | 0,156 | 0,153 |
  | z detrás | −0,047 | −0,057 | −0,074 | −0,092 | −0,104 | −0,104 | −0,104 | −0,102 | −0,100 |

  A los lados sigue el arco de la envolvente; por debajo de y = 0,80 cae recto y el arco se reduce al 60 %. La
  punta de delante ondula en z con una S de 0,008 entre y = 0,589 y 0,449 (vista 3).
- **Costura central de detrás**: x = 0, de y = 1,058 a 0,460, 0,0015 × 0,0004. Delante no hay costura.
- **Ribetes**: tira de 0,011 de ancho y 0,0012 de alto que abraza el canto (0,004 por dentro), por los dos lados y la
  punta, desde el fajín; inglete a 45° en las esquinas y en la punta. El ribete fino de arriba del despiece (0,004)
  queda tapado por el fajín: no se hace.

### 4.8 Mangas (partes 12 a 18)

Dos mangas simétricas, sueltas; entre la sisa y la cresta se ve la piel. Radios desde el eje suave; ningún valor se
alisa después.

- **Goma** (13): tubo de t = 0,525 a 0,550 (0,006 de alto), radio 0,055 o piel + 0,008 si es mayor; 28 frunces de
  0,0015; 72 × 2.
- **Cresta** (12): de la goma hacia arriba hasta t = 0,385 (0,034), radio 0,055 → 0,077 en el filo, abierta en embudo;
  9 lóbulos en el filo (amplitud 0,009 en radio y 0,006 en alto), 28 frunces finos (0,0015) que se apagan a media
  altura; 72 × 5, dos caras (0,0012) y canto simple.
- **Lengüetas** (14): dos tiras planas por manga, dos caras, grosor 0,0015, nacen bajo la goma y caen sobre el globo:

  | Lengüeta | `a` en la goma | Largo | Ancho arriba → abajo | Separación del globo abajo | Final |
  | --- | --- | --- | --- | --- | --- |
  | 1 | +25° | 0,040 | 0,010 → 0,025 | 0,004 | recto, en diagonal de 15° |
  | 2 | +75° | 0,050 | 0,010 → 0,025 | 0,011 | recto, en diagonal de 20° |

  Con abombado transversal de 0,003. 7 × 4 por tira.
- **Globo** (15): barrido circular, 60 lados × 24 secciones, una cara:

  | t | 0,55 | 0,62 | 0,68 | 0,79 | 0,91 | 1,04 | 1,21 | 1,32 | 1,44 | 1,56 | 1,67 | 1,75 | 1,80 | 1,85 | 1,90 |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | Fracción del largo | 0 | 0,05 | 0,10 | 0,18 | 0,27 | 0,36 | 0,49 | 0,57 | 0,66 | 0,75 | 0,83 | 0,89 | 0,93 | 0,96 | 1 |
  | Radio | 0,055 | 0,064 | 0,069 | 0,077 | 0,084 | 0,091 | 0,100 | 0,107 | 0,112 | 0,116 | 0,119 | 0,117 | 0,114 | 0,110 | 0,102 |

  Pliegues: 12 (0,004) que nacen en la goma y se apagan en t = 1,21; 10 (0,005) que nacen en el puño y se apagan en
  t = 1,60, más marcados hacia fuera (dos pliegues hundidos de 0,010 a a = ±60°, de t = 1,60 a 1,90). El lado del
  costado se aplasta lo necesario para la holgura de 0,020.
- **Puño** (16): banda lisa de t = 1,90 a 2,11 (0,050), radio 0,103 → 0,105, 60 × 3, grosor 0,002 con cantos vistos
  arriba y abajo (sobresale 0,0015 del globo y del volante); pespunte a 0,004 de cada borde (0,0012 × 0,0003).
- **Volante de arriba** (17): nace bajo el puño en t = 2,10 (radio 0,102) y llega a t = 2,295 (0,044 visto); filo de
  radio 0,126 con 16 ondas (amplitud 0,006 en radio, 0,004 en alto) y 32 frunces finos de 0,0015 que se apagan a media
  altura; 96 × 5, una cara con vuelta interior de 0,008.
- **Volante de abajo** (18): nace en t = 2,22 (radio 0,108) y llega a t = 2,395 (asoma 0,024); filo de radio 0,121 con
  16 ondas cuadradas (amplitud 0,006), desfasadas media onda; 96 × 3 por cara, dos caras; canto del filo con cordón
  de 0,0012. El radio de puño y volantes es al menos piel + 0,008.

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| menta | (0, 0, 0) | corpiño, paneles y sus costuras | `#a3c7be` |
| mangas | r (1, 0, 0) | crestas, gomas, lengüetas, globos, volantes de arriba | `#222222` |
| puños | g (0, 1, 0) | puños anchos | `#343434` |
| pechera | b (0, 0, 1) | pechera | `#b7cdc9` |
| ribetes | r+g (1, 1, 0) | cuello, ribetes de abertura, sisas y paneles | `#1f1f1f` |
| fajín y lazo | r+b (1, 0, 1) | fajín, nudo, aletas, colas | `#222121` |
| gasa | g+b (0, 1, 1) | volantes de abajo | `#484848` |

Medidos en la lámina: menta, media de `#b3d5ce` (corpiño de frente), `#a1c5bc` (paneles) y `#95bab1` (espalda), la misma
tela con distinta luz. La lámina no trae variantes.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**: corpiño, pechera, cuello, ribetes, costuras, fajín y paneles, de la piel más cercana (cuello: piel de cuello
  y hombros, sin cabeza); los paneles por debajo de la entrepierna reparten la franja central con `Hips`. Lazo: cada
  vértice, de la piel bajo su punto del recorrido; el nudo, de un solo punto (0; 1,381). Goma y cresta, de la piel del
  brazo; lengüetas, de su punto de la goma. Globo, puño y volantes, por `t`: `LeftUpperArm` hasta 0,85, mezcla con
  `LeftLowerArm` hasta 1,15, `LeftLowerArm` hasta 1,90 y hasta 0,3 de `LeftHand` en t = 2,395 (y los derechos).
- **Formas**: mapa con `sud.nearest_skin(..., 8, máscara)`; tronco y piernas sin brazos ni pies; globo, puño y volantes,
  anillo de piel a la misma `t` (tope 1,95). Formas del pecho propias, con cuelgue, en corpiño, pechera, ribete de la
  abertura, lazo y fajín.

| Parte | Vértices | Triángulos |
| --- | --- | --- |
| Corpiño | 3 800 | 7 200 |
| Costuras y pespuntes (todos) | 1 300 | 1 900 |
| Pechera | 250 | 420 |
| Ribete de la abertura | 350 | 560 |
| Ribetes de sisa | 900 | 1 700 |
| Cuello y tapeta | 1 100 | 2 000 |
| Fajín | 800 | 1 400 |
| Lazo | 800 | 1 400 |
| Paneles | 1 600 | 3 000 |
| Ribetes de los paneles | 1 500 | 2 600 |
| Gomas y crestas (dos) | 2 000 | 3 700 |
| Lengüetas (cuatro) | 260 | 420 |
| Globos (dos) | 2 900 | 5 700 |
| Puños (dos) | 900 | 1 700 |
| Volantes de arriba (dos) | 1 400 | 2 600 |
| Volantes de abajo (dos) | 1 500 | 2 800 |
| **Total** | **21 360 (máximo 25 000)** | **39 100** |

## 7. Fases de trabajo

1. **Medir el cuerpo**: puntos del apartado 1, envolvente, sisa y eje largo de cada brazo.
2. **Pieza principal**: corpiño (4.1), pechera (4.2) y paneles (4.7).
3. **Partes secundarias**: cuello (4.4), fajín (4.5), globos y puños (4.8).
4. **Volumen**: gomas, crestas, lengüetas y volantes (4.8) y lazo (4.6).
5. **Detalles**: ribetes de abertura, sisas y paneles, costuras, pespuntes y tapeta.
6. **Zonas**: marcar `COLOR_0` según el apartado 5.
7. **Pesos y formas**: apartado 6, `mapa.write_map` y formas del pecho propias.
8. **Pack**: `.glb`, `.glb.import`, `.mapa`, `pack.json` y filas de créditos, tamaño y `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: trama y brillo de las telas, sombras, maniquí, fondos y marcos. No hay logotipos. La gasa
  translúcida del volante de abajo se anota para más adelante: hoy es opaca en su zona.
- **No se ve**, con la medida más probable:
  - Cierre de la prenda y del fajín: no se ve; banda continua.
  - Interior de los paneles: no se ve; mismo color por las dos caras.
  - Cinta del lazo alrededor del cuello (despiece, alto 0,030): puesto no se distingue del cuello; el cuello hace de cinta.
  - Ancho de la tapeta trasera: no se ve (solo de perfil); 0,014.
  - Origen de las lengüetas: no se ve el nudo; nacen bajo la goma. Salen en las vistas y en el detalle 2, no en el despiece.
  - Brazo y mano dentro de la manga: no se ven.
- **Lo que no cabe tal cual**:
  - Delante, el cuello de la lámina llega a y = 1,450 y chocaría con el mentón (1,443): esquinas en 1,434.
  - La costura delantera del cuello (1,398 en la lámina) baja a 1,378, la base del cuello real; el nudo (1,406 a 1,381)
    baja con ella a 1,394–1,368.
  - Manga de la lámina: 0,75 de largo (cresta 0,034, globo 0,57, puño 0,050, volantes 0,068). Sobre el brazo real se
    acorta solo el globo, para que el puño quede en la muñeca (t = 1,90); radios, puño, cresta y volantes conservan sus
    medidas. El filo llega a t = 2,395; asoman los dedos (punta en 2,75).
  - Anchuras del fajín y de los paneles, a 0,00235 m por píxel para conservar su proporción con la cintura y la cadera.
- **Ambiguo en la lámina**:
  - Interior de la abertura: menta pálido (`#b7cdc9`), distinto del corpiño y de la piel (`#ecdfd2`); se toma como tela
    (pechera). Podría ser el maniquí con reflejo menta.
  - Delante: las vistas muestran la abertura; el despiece la dibuja cerrada, con dos tiras de 0,011 juntas en x = 0.
    Se siguen las vistas.
  - Detalle 1: bajo el pico sale una tira en diagonal y un trozo vertical; no aparece en las vistas. Se sigue la vista 1.
  - Cuello por detrás: la vista 1 deja ver un pico por el hueco; las vistas 4 y 5 y el despiece lo muestran cerrado con
    costura. Se sigue cerrado.
  - Colas del lazo: 0,187 en las vistas y 0,34 en el despiece, con corte en diagonal; se siguen las vistas.
  - Panel de detrás: en la vista 3 no se ve y asoma el glúteo; en las vistas 4 y 5 lo cubre. Se siguen las vistas 4 y 5.
  - Volantes del puño: lóbulos contados en la vista 1 (8 por delante); el detalle 5 muestra 7.
- Ante cualquier decisión visual no cubierta, Claude Code pregunta al usuario antes de decidir. Las decisiones técnicas
  puede tomarlas libremente.
