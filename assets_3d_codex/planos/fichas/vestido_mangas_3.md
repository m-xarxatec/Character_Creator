# Plano de modelado — Conjunto gris pizarra y rojo: chaleco corto de cuello alto, short con aberturas y mangas abullonadas sueltas

> Conjunto de una pieza: **chaleco corto sin mangas** de cuello alto, abierto delante con los bajos redondos, **banda
> bajo el pecho** que cierra los costados, **short** de cinturilla lisa con **abertura en cada cadera**, **ribetes
> rojos** en todos los bordes y **mangas sueltas abullonadas** con volante fruncido arriba, puño gris y dos volantes
> abajo. Sale de `planos/vestido mangas 3.png` (cinco vistas, despiece y seis detalles). Parientes:
> `claude_vestido_mangas/generar_vestido_mangas.py` (ficha `vestido_mangas.md`) y
> `claude_vestido_mangas_2/generar_vestido_mangas_2.py` (ficha `vestido_mangas_2.md`). Sirven además el short
> (`claude_shorts/generar_shorts_deportivos.py`: piel recortada de talle y perneras, abertura de costado, grosor) y el
> bolero (`claude_bolero_luna/generar_bolero_luna.py`: piel recortada, `closed_tube`, rayos). Se siguen las fases del
> apartado 7 en orden. La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código el conjunto completo en **una sola pieza** con cinco zonas de color, que sigue a la piel con mapa
del cuerpo, con 28 000 vértices como máximo.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_vestido_mangas_3/generar_vestido_mangas_3.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_vestido_mangas_3/` (`vestido_mangas_3.glb`, `.glb.import`, `.mapa`, `pack.json`) |
| Pieza | id `vestido_mangas_3`, nombre «Conjunto gris y rojo con mangas abullonadas» |
| Ranura | `ropa_torso`, `cubre: ["ropa_piernas"]` (como los parientes) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`, con `.mapa`; formas del pecho propias (`FORMAS_PROPIAS`) |
| Licencia | `CC0-1.0`, autor «GameMolde»; fila en `CREDITOS.md` y `godot/CREDITOS.txt`; tamaño en `CLAUDE_MAX_BYTES` (PROVISIONAL) |

Qué es igual y qué cambia respecto a los parientes:

| Parte | Igual o cambia |
| --- | --- |
| Eje largo del brazo (`lax_at`, `skin_radius`, `arm_tris`), `bell_weights`, `tube`, `tube_mesh`, `clear_body`, hoja (`Sheet`, `resample`, `relax`, `ribbon`, `inner_path`), escritura del `.glb` y del mapa | **Igual** (2) |
| Cuello | Mismo método de rejilla `phi` × altura (2); **cambia**: abierto delante 0,020 con cantos rectos, ribete rojo y puente rojo |
| Chaleco (antes peto y espalda) | Mismo método de piel recortada; **cambia** el contorno: abertura entera, bajos redondos, sin faldones |
| Banda bajo el pecho y costados | **Nuevo** |
| Sisas | Mismo centro y método; **cambia**: ribete plano rojo en vez de cordón |
| Volantes de hombro, cordones, falda, cinta | **No están** |
| Short con cinturilla, aberturas de cadera y ribetes | **Nuevo** |
| Mangas | Globo como en 2; **cambian** perfil (sección ovalada), volante fruncido en pie arriba, puño liso gris y dos volantes del mismo color |
| Zonas de color | **Cambia**: cinco nuevas |

## 1. Ejes, puntos del cuerpo y medidas generales

- Metros; **Y arriba, mira a +Z, +X es su izquierda**. Todo es simétrico en x = 0.
- **Acimut `phi`** alrededor del eje vertical (x = 0, z = 0,03): 0° delante, ±90° costados, 180° detrás.
- **`t` del brazo**: 0 en `LeftUpperArm`, 1 en `LeftLowerArm`, 2 en `LeftHand`; largos 0,242 y 0,238.
  **Ángulo `a`** alrededor del brazo, como en los parientes.
- **Escala de la lámina**: 0,0021 m por píxel en las cinco vistas (borde del hombro en y = 1,385; entrepierna del short
  en y = 0,761). Los anchos del maniquí son menores que los del cuerpo en costillas y cintura: los |x| de las tablas ya
  están llevados al cuerpo (misma fracción de la media anchura a esa altura).
- Pose A, antebrazo hacia delante, piernas abiertas.

Puntos medidos en `cuerpo.glb` (el generador los vuelve a medir):

| Punto | Valor |
| --- | --- |
| `LeftUpperArm` / `LeftLowerArm` / `LeftHand` | (0,170; 1,320; 0,019) / (0,331; 1,140; 0,020) / (0,453; 1,016; 0,183) |
| `Neck` / `Head` / `Hips` | (0; 1,414; 0,005) / (0; 1,515; 0,044) / (0; 0,874; 0,013) |
| `LeftUpperLeg` | (0,101; 0,866; 0,005) |
| Cuello a y = 1,41 / 1,43 / 1,45 (radio desde z = 0,03, a 90°) | 0,053–0,075 / 0,050–0,059 / 0,051 |
| Cuello detrás (180°) a y = 1,41 / 1,46 | 0,058 / 0,045 |
| Mentón (punto más bajo) | (0; 1,443; 0,107); mandíbula a 45°: y = 1,445, radio 0,053 |
| Alto del hombro en x = 0,14 / 0,15 / 0,17 / 0,18 / 0,20 | y = 1,384 / 1,382 / 1,372 / 1,371 / 1,360 |
| Unión brazo-tronco (anillo) | x 0,132–0,196; y 1,236–1,384; z −0,046–0,098 |
| Tronco sin brazos, y = 1,30 / 1,24 | media anchura 0,160 / 0,159; z −0,075–0,109 / −0,070–0,141 |
| Punta del pecho / bajo del pecho | (±0,070; 1,209; 0,152) / y = 1,150 |
| Tronco a y = 1,19 / 1,17 / 1,14 | media anchura 0,144 / 0,138 / 0,132; z −0,057–0,146 / −0,053–0,141 / −0,048–0,142 |
| Cintura a y = 1,05 / 1,02 | media anchura 0,125 / 0,131; z −0,038–0,136 / −0,041–0,135 |
| Cadera a y = 0,95 / 0,90 / 0,86 | media anchura 0,147 / 0,155 / 0,165; z a 0,90: −0,089–0,128 |
| Muslo a y = 0,80 / 0,76 / 0,72 | media anchura por fuera 0,179 / 0,185 / 0,188; por dentro a 0,76 / 0,72 / 0,70: 0,013 / 0,022 / 0,026 |
| Entrepierna | y = 0,771 |
| Radio del brazo a t = 0,45 / 0,7 | 0,046 (máx. 0,053) / 0,042 (máx. 0,048) |
| Mano desde el eje a t = 2,0 / 2,17 / 2,25 | 0,028 / 0,075 / 0,094 (pulgar) |

Medidas generales:

| Medida | Valor |
| --- | --- |
| Cuello: costura con el chaleco | delante (phi = ±10°) y = 1,386; costados 1,412; detrás 1,412 |
| Cuello: borde de arriba | detrás 1,462; costados 1,452; ±35° 1,437; esquina de delante (±10°) 1,427 |
| Abertura del cuello | x = ±0,010 de y = 1,427 a 1,386 |
| Chaleco: borde de la sisa en el hombro | x = ±0,172, y = 1,385 |
| Chaleco: bajo redondo de cada delantero (punto más bajo) | (±0,121; 1,157) |
| Chaleco: bajo de la espalda | centro y = 1,155; lados 1,144 |
| Banda bajo el pecho, delante en el centro | y = 1,168 a 1,190 |
| Banda: bajo en el costado / detrás en el centro | y = 1,132 / y = 1,138 |
| Cinturilla, arriba | delante 1,042; costados 1,053; detrás 1,043 |
| Cinturilla, abajo | delante 1,009; costados 1,021; detrás 1,007 |
| Short: punta de la abertura de cadera | phi = ±90°, y = 0,876 |
| Short: bajo | costado y = 0,782; dentro delante 0,709, detrás 0,704 |
| Short: entrepierna | y = 0,761 |
| Ribetes rojos (todos) | 0,011 de ancho |
| Manga: filo del volante de arriba a filo del último volante | t = 0,314 a 2,32 |
| Grosor de la tela | 0,002 (volantes 0,0012) |

Holguras (cara de dentro a la piel):

| Zona | Holgura |
| --- | --- |
| Chaleco: hombros, pecho y espalda | 0,005 (0,008 en los 0,030 junto al borde de la sisa, arriba y detrás) |
| Chaleco bajo el pecho (y < 1,20) | 0,004 sobre la banda |
| Cuello | 0,006 a 0,010; ≥ 0,008 al mentón y a la mandíbula |
| Banda y costados | 0,003 |
| Cinturilla | 0,004 |
| Short: cadera y glúteos / entrepierna / bajo | 0,005 / 0,006 / 0,010 |
| Volante de arriba de la manga | ≥ 0,006 a la piel del brazo; ≥ 0,005 al chaleco |
| Frunce elástico (t = 0,45) | 0,004 |
| Globo | ≥ 0,008 a la piel; ≥ 0,020 al chaleco y al short |
| Puño gris y volantes de abajo | ≥ 0,008 a la muñeca y a la mano |

## 2. Lectura de la referencia

| Panel | Para qué sirve |
| --- | --- |
| Fila 1, vista 1 (frente) | Alturas, contorno de los delanteros, banda, cinturilla, aberturas, bajos, perfil de la manga de fuera a dentro |
| Fila 1, vista 2 (tres cuartos delante) | Bajo redondo que sube por el costado hasta la sisa; costado oscuro |
| Fila 1, vista 3 (perfil) | Sisa, costura de hombro, delantero que se cierra en el costado, perfil de la manga de delante a detrás |
| Fila 1, vista 4 (tres cuartos detrás) | Esquina redonda de la espalda, costuras centrales, abertura vista por detrás |
| Fila 1, vista 5 (detrás) | Espalda, bajo, banda que asoma, short por detrás |
| Fila 2, chaleco delante y detrás | Cuello, sisa, costuras, banda |
| Fila 2, short delante y detrás | Aberturas, línea roja del costado, interior del bajo |
| Fila 2, mangas | Volante de arriba, puño y dos volantes |
| Fila 2, aro y tira curva | Cinturilla (aro con costura detrás) y banda bajo el pecho (arqueada) |
| Detalles 1 a 3 | Esquina del cuello a inglete y puente rojo; sisa en gota con interior oscuro; bajo del delantero sobre la banda |
| Detalles 4 a 6 | Cinturilla con pespuntes y arranque de la abertura; puño con volantes; tela de la manga (solo color) |

**Estilo**: tela mate, líneas limpias, bordes rojos planos; volumen solo en las mangas.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona de color | Rígida o sigue a la piel |
| --- | --- | --- | --- | --- |
| 1 | chaleco | Dos delanteros de bajo redondo y espalda corta, unidos por los hombros y bajo el brazo | tela | Sigue a la piel |
| 2 | cuello | Cuello alto abierto delante | tela | Sigue a la piel |
| 3 | costuras del chaleco | Base del cuello, hombros, centro de la espalda, pinzas del pecho, pespuntes | tela | Sigue a la piel |
| 4 | ribete de abertura | Borde de arriba del cuello, cantos de la abertura, bajo redondo y subida al costado, en una tira | ribetes | Sigue a la piel |
| 5 | ribetes de sisa | Uno cerrado por sisa | ribetes | Sigue a la piel |
| 6 | ribete de espalda | Bajo de la espalda con esquinas redondas que suben a la sisa | ribetes | Sigue a la piel |
| 7 | puente del cuello | Tira roja corta que une los cantos en la base del cuello | ribetes | Sigue a la piel |
| 8 | banda y costados | Banda bajo el pecho en todo el contorno y costados hasta la sisa | bandas | Sigue a la piel |
| 9 | cinturilla | Aro liso de la cintura | bandas | Sigue a la piel |
| 10 | short | Panel de delante y de detrás, con perneras cortas | tela | Sigue a la piel |
| 11 | costuras del short | Centrales de delante y de detrás; pespuntes de la cinturilla y su costura de detrás | tela y bandas | Sigue a la piel |
| 12 | ribetes de abertura de cadera | Borde de delante y de detrás de cada abertura | ribetes | Sigue a la piel |
| 13 | vivos de costado | Línea roja de la punta de la abertura al bajo | ribetes | Sigue a la piel |
| 14 | ribetes del bajo | Uno cerrado por pernera | ribetes | Sigue a la piel |
| 15 | volantes de arriba | Volante en pie sobre el frunce elástico | mangas | Sigue a la piel del brazo |
| 16 | globos | Manga abullonada | mangas | Sigue al brazo por `t` |
| 17 | puños | Banda lisa gris | puños | Sigue al brazo por `t` |
| 18 | volantes del puño | Primer y segundo volante | mangas | Sigue al brazo por `t` |

## 4. Especificación de cada parte

### 4.1 Chaleco (parte 1)

- **Método**: piel del tronco copiada (sin brazos ni cabeza) de y = 1,13 a 1,43, recortada con `tr.clip` por los
  contornos de abajo, separada por la holgura, alisada y tensa entre los pechos; dos caras y canto (0,002): el interior
  se ve por las sisas y por la abertura.
- **Borde de la abertura y bajo redondo de cada delantero** (canto de fuera del ribete):

  | y | Media anchura del borde de dentro | Media anchura del borde del costado |
  | --- | --- | --- |
  | 1,386 | 0,0100 | — |
  | 1,354 | 0,0126 | — |
  | 1,328 | 0,0147 | — |
  | 1,303 | 0,0170 | — |
  | 1,278 | 0,0190 | — |
  | 1,253 | 0,0235 | — |
  | 1,240 | 0,0260 | arranque en la sisa (z = 0,059) |
  | 1,228 | 0,0300 | 0,159 (z = 0,061) |
  | 1,215 | 0,0360 | 0,157 (z = 0,064) |
  | 1,202 | 0,0450 | 0,153 (z = 0,067) |
  | 1,190 | 0,0565 | 0,149 (z = 0,072) |
  | 1,177 | 0,0714 | 0,144 (z = 0,082) |
  | 1,165 | 0,0950 | 0,137 (z = 0,097) |
  | 1,157 | 0,121 (punto más bajo) | 0,121 |

  Curva continua sin esquinas.
- **Sisa** (en el plano z, y): gota de centro (0,009; 1,313), semiejes 0,069 (z) y 0,072 (y) por arriba; por debajo se
  estrecha hasta la cuna:

  | y | z delante | z detrás | Media anchura vista de frente |
  | --- | --- | --- | --- |
  | 1,385 | 0,009 | 0,009 | 0,172 |
  | 1,366 | 0,053 | −0,035 | 0,171 |
  | 1,341 | 0,073 | −0,054 | 0,167 |
  | 1,313 | 0,078 | −0,060 | 0,161 |
  | 1,290 | 0,076 | −0,057 | 0,156 |
  | 1,265 | 0,070 | −0,046 | 0,151 |
  | 1,242 | 0,059 | −0,031 | 0,146 |
  | 1,228 | 0,015 (cuna) | 0,015 (cuna) | 0,155 |

  Visto por detrás, |x| del canto de fuera: 0,172 en 1,385; 0,165 en 1,358; 0,155 en 1,308; 0,147 en 1,273; 0,141 en
  1,240.
- **Espalda**: de la costura del cuello y los hombros al bajo; bajo en arco suave: y = 1,155 en x = 0, 1,152 en
  |x| = 0,060, 1,144 en |x| = 0,115. Esquina de abajo redonda (radio 0,030), de (|x| = 0,115; y = 1,144) sube por el
  costado: z = −0,040 en y = 1,175; −0,033 en 1,205; −0,031 en 1,242 (sisa).
- **Bajo el brazo**: entre los dos bordes de costado (z de −0,031 a 0,059) no hay tela de chaleco: lo cierra el costado
  oscuro (4.5). La cuna de la sisa la forma el borde de arriba de ese costado.

### 4.2 Cuello y puente (partes 2 y 7)

- **Cuello**: rejilla `phi` × altura, 72 columnas × 7 filas, de phi = 10° a 350°; dos caras, grosor 0,002. Base 0,003
  metida bajo el chaleco.

  | phi | y costura | y borde de arriba | Radio abajo | Radio arriba |
  | --- | --- | --- | --- | --- |
  | 10° | 1,386 | 1,427 | 0,056 | 0,062 |
  | 35° | 1,394 | 1,437 | 0,062 | 0,063 |
  | 90° | 1,412 | 1,452 | 0,079 | 0,063 |
  | 135° | 1,413 | 1,458 | 0,072 | 0,060 |
  | 180° | 1,412 | 1,462 | 0,066 | 0,056 |

- Cantos de delante verticales en x = ±0,010 (abertura de 0,020); esquina de arriba viva, a inglete.
- **Puente**: tira plana de x = −0,016 a 0,016, y = 1,384 a 1,395, grosor 0,0012, 0,0015 por dentro de los cantos;
  sus extremos quedan tapados por los ribetes. Sobre él se ve el interior oscuro del cuello; debajo, la piel.

### 4.3 Costuras del chaleco (parte 3)

Tiras barridas, ancho 0,0020, alto 0,0006:

| Costura | Recorrido |
| --- | --- |
| Base del cuello | todo el contorno, de canto a canto, en la altura de la tabla 4.2 |
| Hombro | de (±0,080; y = 1,410; z = 0,000) al ribete de la sisa en (±0,165; 1,383; 0,005) |
| Centro de la espalda | x = 0, de y = 1,412 a 1,166; sube por el cuello hasta 1,450 por dentro (no se ve por fuera) |
| Pinza del pecho (una por lado) | de (±0,103; y = 1,251) a (±0,098; 1,215) y (±0,094; 1,185) |
| Pespunte del cuello por dentro | 0,008 bajo el borde de arriba y en la costura de la base |
| Pespunte de los ribetes | a 0,0015 de su canto de dentro, sobre el ribete (ancho 0,0010, alto 0,0003) en abertura y sisas |

### 4.4 Ribetes del chaleco (partes 4, 5 y 6)

- **Método**: tira plana de 0,011 × 0,0012 que abraza el canto: cara de fuera 0,011, canto (0,002 + 0,0012 por lado) y
  vuelta interior de 0,006; un vértice cada 0,007 (0,004 en las curvas), contorno alisado, esquinas a inglete.
- **Abertura** (4): una tira continua: borde de arriba del cuello en todo el contorno, inglete en la esquina
  (±0,010; 1,427), canto del cuello, abertura, bajo redondo y costado hasta la sisa. En el cruce con la costura de la
  base del cuello hay una línea de unión (y = 1,386).
- **Sisas** (5): tira cerrada por la gota del 4.1; pasa por encima de los extremos de 4 y 6.
- **Espalda** (6): de sisa a sisa por el costado, la esquina redonda y el bajo.

### 4.5 Banda y costados (parte 8)

- **Método**: piel recortada y separada 0,003, una cara con canto y vuelta interior de 0,006 en los bordes libres. Va
  por debajo del chaleco; se quita lo tapado a más de 0,015 del borde del chaleco.
- **Bajo de la banda**:

  | Posición | y |
  | --- | --- |
  | delante, x = 0 | 1,168 |
  | media anchura = 0,063 | 1,166 |
  | media anchura = 0,092 | 1,161 |
  | media anchura = 0,116 | 1,150 |
  | media anchura = 0,133 | 1,141 |
  | phi = ±90° | 1,132 |
  | detrás, media anchura = 0,115 | 1,130 |
  | detrás, x = 0 | 1,138 |

- **Arriba, delante**: y = 1,190 en x = 0, 1,190 en |x| = 0,050, bajo los delanteros desde |x| = 0,056. Entre los
  pechos salva el hueco recta.
- **Costado**: entre el borde de costado del delantero y el de la espalda sube hasta la cuna de la sisa (y = 1,228).
- **Costura de la banda**: línea paralela al bajo, 0,022 por encima, en delante y costados (ancho 0,0020, alto 0,0006).
- Detrás asoma 0,014–0,017 bajo el ribete de la espalda.

### 4.6 Cinturilla (parte 9)

- **Método**: rejilla `phi` × altura, 96 columnas × 5 filas sobre la envolvente + 0,004; una cara, cantos de arriba y
  abajo de 0,002 y vuelta interior de 0,008 arriba y abajo. Alturas del apartado 1 (curva suave); alto 0,033.
- Pasa entera por encima de las aberturas de cadera. Relieve 0,0015 sobre el short.
- **Pespuntes**: a 0,003 de los bordes de arriba y de abajo (ancho 0,0010, alto 0,0003). **Costura de detrás**: x = 0,
  de borde a borde (ancho 0,0015, alto 0,0005).

### 4.7 Short (partes 10 a 14)

- **Método**: piel de cadera y muslos recortada con `tr.clip` (como `generar_shorts_deportivos.py`), holguras del
  apartado 1, alisada (el pliegue entre los glúteos se salva, la tela marca la curva del glúteo); dos caras y canto en
  los 0,040 del bajo y en los 0,010 junto a las aberturas; una cara en el resto.
- **Abertura de cadera** (|x| del borde, canto de fuera del ribete; por encima la cierra la cinturilla):

  | y delante | Media anchura delante | y detrás | Media anchura detrás |
  | --- | --- | --- | --- |
  | 1,009 | 0,1035 | 1,009 | 0,099 |
  | 0,996 | 0,104 | 0,992 | 0,100 |
  | 0,984 | 0,107 | 0,976 | 0,104 |
  | 0,971 | 0,112 | 0,959 | 0,112 |
  | 0,959 | 0,121 | 0,942 | 0,121 |
  | 0,946 | 0,131 | 0,925 | 0,130 |
  | 0,934 | 0,140 | 0,908 | 0,137 |
  | 0,921 | 0,148 | 0,895 | 0,147 |
  | 0,908 | 0,154 | 0,885 | 0,157 |
  | 0,896 | 0,159 | 0,876 | punta, phi = ±90° |
  | 0,876 | punta, phi = ±90° | | |

  Punta aguda (radio 0,004). Dentro se ve la piel.
- **Bajo** (canto de fuera del ribete, por pernera):

  | Media anchura | y delante | y detrás |
  | --- | --- | --- |
  | 0,188 (costado) | 0,782 | 0,782 |
  | 0,170 | 0,770 | 0,762 |
  | 0,130 | 0,749 | 0,741 |
  | 0,085 | 0,733 | 0,726 |
  | 0,018 (dentro) | 0,709 | 0,704 |

  Por dentro de la pernera une 0,709 con 0,704. Media anchura en el costado: 0,171 a y = 0,86; 0,186 a 0,80; 0,190 a
  0,785. El hueco entre las perneras es una V de la entrepierna (0; 0,761) a (±0,018; 0,709).
- **Ribetes de abertura** (12): tira plana de 0,011 × 0,0012 por los dos bordes; abajo los dos ribetes se unen en la
  punta, arriba entran 0,003 bajo la cinturilla. Vuelta interior 0,005.
- **Vivos de costado** (13): tira de 0,004 × 0,0010 en phi = ±90°, de y = 0,876 al ribete del bajo.
- **Ribetes del bajo** (14): tira cerrada de 0,011 × 0,0012 con vuelta interior de 0,008 (se ve el interior rojo
  oscuro por delante).
- **Costuras** (11): centrales en x = 0, de la cinturilla a la entrepierna, delante y detrás (ancho 0,0020, alto
  0,0006).

### 4.8 Mangas (partes 15 a 18)

Dos mangas simétricas, sueltas: entre la sisa y el volante de arriba se ve la piel del hombro. Barridos por el eje
suave del brazo; radios impuestos, sin alisar después. Sección ovalada: **radio lateral** en el plano fuera-dentro del
brazo y **radio delantero** de delante a detrás; entre los dos, elipse.

- **Frunce elástico**: t = 0,45, radio 0,056 (≥ piel + 0,004 + grosor); línea hundida 0,003 entre volante y globo.
- **Volante de arriba** (15): de t = 0,45 a 0,314 (0,033), radio 0,056 → 0,069; 12 ondas, amplitud de radio 0,006 y de
  filo 0,003 en alto; 12 frunces de 0,002 en la base; 72 × 5 por cara, dos caras (0,0012). En el lado del costado se
  aplasta lo necesario para la holgura al chaleco (0,005).
- **Globo** (16): 56 lados × 26 secciones, una cara:

  | t | Fracción del largo | Radio lateral | Radio delantero |
  | --- | --- | --- | --- |
  | 0,450 | 0,00 | 0,056 | 0,057 |
  | 0,667 | 0,16 | 0,063 | 0,069 |
  | 0,829 | 0,28 | 0,075 | 0,076 |
  | 0,965 | 0,38 | 0,084 | 0,080 |
  | 1,144 | 0,51 | 0,097 | 0,087 |
  | 1,323 | 0,64 | 0,105 | 0,095 |
  | 1,502 | 0,77 | 0,112 | 0,102 |
  | 1,613 | 0,85 | 0,119 | 0,101 |
  | 1,681 | 0,90 | 0,118 | 0,099 |
  | 1,750 | 0,95 | 0,115 | 0,096 |
  | 1,820 | 1,00 | 0,109 | 0,094 |

  Pliegues: 16 (alto 0,004 en el frunce) que se apagan en t = 1,05; 6 hondas anchas (0,003) de t = 1,05 a 1,60; 10
  (0,004) que nacen en el puño y suben hasta t = 1,60. El lado de dentro baja casi recto y se aplasta lo necesario para
  la holgura de 0,020.
- **Puño** (17): banda lisa de t = 1,82 a 2,00 (0,043), radio lateral 0,111 → 0,109 y delantero 0,096 → 0,093; 56 × 4,
  una cara, canto de arriba y de abajo de 0,002; 0,002 por fuera del globo. Línea de pespunte a 0,003 de cada borde
  (ancho 0,0010, alto 0,0003).
- **Primer volante** (18): de t = 2,00 a 2,18 (0,043), radio lateral 0,107 → 0,133, delantero 0,092 → 0,118; 16 ondas
  en el filo (amplitud 0,006), 16 frunces de 0,002 bajo el puño; 96 × 5, una cara con vuelta interior de 0,008;
  pespunte del filo: no se modela aparte.
- **Segundo volante** (18): nace bajo el primero en t = 2,10 (0,118 / 0,104) y llega a t = 2,32, asomando 0,034;
  radio del filo 0,139 / 0,125; 16 ondas (amplitud 0,007, desfasadas media onda); 96 × 5 por cara, dos caras (0,0012).
- Los dos volantes guardan ≥ 0,008 a la mano (pulgar).

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| tela | (0, 0, 0) | chaleco, cuello, short y sus costuras | `#323a41` |
| mangas | r (1, 0, 0) | volantes de arriba, globos, volantes del puño | `#2e363d` |
| ribetes | g (0, 1, 0) | ribetes, puente y vivos de costado | `#9d434e` |
| bandas | b (0, 0, 1) | banda y costados, cinturilla, sus costuras | `#353e45` |
| puños | r+g (1, 1, 0) | puños | `#525a60` |

Colores medidos en la lámina (mediana de cada zona). La lámina no trae variantes.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**: chaleco, cuello, banda, cinturilla, short, ribetes y costuras, de la piel más cercana (4 influencias,
  suman 1; el cuello con la piel de cuello y hombros, sin cabeza; el chaleco y la banda sin piel de brazo con peso de
  `LeftUpperArm` > 0,5). Volante de arriba: piel del brazo a t = 0,45. Globo, puño y volantes por `t`: `LeftUpperArm`
  hasta 0,85, mezcla con `LeftLowerArm` hasta 1,15, `LeftLowerArm` hasta 1,90 y hasta 0,3 de `LeftHand` en t = 2,32
  (y los derechos en la otra manga).
- **Formas**: mapa con `sud.nearest_skin(..., 8, máscara)`; tronco y piernas sin brazos ni pies; volante de arriba, con
  la piel del brazo; globo, puño y volantes, anillo de piel a la misma `t` (tope 1,95). Formas del pecho propias, con
  cuelgue, en chaleco, ribetes y banda.

| Parte | Vértices | Triángulos |
| --- | --- | --- |
| Chaleco | 4 600 | 8 800 |
| Cuello y puente | 1 100 | 2 000 |
| Costuras (todas) | 1 200 | 1 800 |
| Ribetes del chaleco | 3 000 | 5 200 |
| Banda y costados | 1 400 | 2 500 |
| Cinturilla | 900 | 1 600 |
| Short | 3 600 | 6 900 |
| Ribetes y vivos del short | 2 200 | 3 800 |
| Volantes de arriba (dos) | 1 450 | 2 700 |
| Globos (dos) | 2 900 | 5 600 |
| Puños (dos) | 700 | 1 200 |
| Primeros volantes (dos) | 1 350 | 2 500 |
| Segundos volantes (dos) | 1 950 | 3 700 |
| **Total** | **26 350 (máximo 28 000)** | **48 300** |

## 7. Fases de trabajo

1. **Medir el cuerpo**: puntos del apartado 1, envolvente de la cintura, sisa y eje largo de cada brazo.
2. **Pieza principal**: chaleco (4.1) y short (4.7).
3. **Partes secundarias**: cuello y puente (4.2), banda y costados (4.5), cinturilla (4.6).
4. **Mangas**: volante de arriba, globo, puño y volantes (4.8).
5. **Detalles**: ribetes (4.4 y 4.7), vivos y costuras (4.3, 4.5, 4.6 y 4.7).
6. **Zonas**: marcar `COLOR_0` según el apartado 5.
7. **Pesos y formas**: apartado 6, `mapa.write_map` y formas del pecho propias.
8. **Pack**: `.glb`, `.glb.import`, `.mapa`, `pack.json` y filas de créditos, tamaño y `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: el dibujo tono sobre tono de la tela del chaleco y del short (textura, para más adelante), trama,
  brillos, sombras, maniquí, fondos y marcos. No hay logotipos.
- **No se ve**, con la medida más probable:
  - Cierre del chaleco y del short: no se ve; sin cierre.
  - Borde de arriba del costado oscuro (bajo el brazo): no se ve (lo tapa la manga); y = 1,228.
  - Encuentro del ribete de abertura y del de espalda con la sisa: no se ve del todo; acaban bajo el ribete de sisa en
    y = 1,242, z = 0,059 y −0,031.
  - Extremos del puente del cuello: no se ven; tapados por los ribetes.
  - Piel bajo la cinturilla en la abertura: no se ve; la cinturilla pasa suelta, sin tela detrás.
  - Interior de las mangas, brazo y mano: no se ven.
- **Lo que no cabe tal cual**:
  - La manga de la lámina mide 0,737 (volante de arriba 0,033, globo 0,583, puño 0,043, primer volante 0,043, segundo
    0,034), colgando de un maniquí sin brazos a la vista; sobre el brazo real acabaría en t = 3,39, pasada la punta de
    los dedos (2,75). Se acorta solo el largo del globo a 0,328 (puño en la muñeca), como en `vestido_mangas_2`;
    radios, puño y volantes conservan sus medidas.
  - El borde del hombro de la lámina está en x = 0,180; sobre el brazo en pose A la tela montaría en el deltoides: se
    usa 0,172.
- **Ambiguo en la lámina**:
  - Delantero: en las vistas 1, 2 y 3 el bajo redondo sube por el costado hasta la sisa; en el despiece la tira roja
    va hasta la esquina de abajo de la banda. Se siguen las vistas.
  - Espalda: esquina redonda en la vista 4; en la vista 5 y el despiece el ribete llega recto al borde, con una
    diagonal roja en la esquina. Se sigue la vista 4.
  - Sisa: cerrada en gota en el detalle 2 y en el despiece; en las vistas la manga tapa la parte de abajo. Cerrada.
  - Vivo rojo del costado del short: se ve en el despiece (los dos paneles), no en las vistas (lo tapa la manga o
    queda de canto); va incluido.
  - Bajo del costado del short: 0,785 en la vista 1 y 0,768 en la 5; se usa 0,782.
  - Pespunte y bordes de la cinturilla: se ven en el detalle 4, no en las vistas; van incluidos.
- Ante cualquier decisión visual no cubierta, Claude Code pregunta al usuario antes de decidir. Las decisiones técnicas
  puede tomarlas libremente.
