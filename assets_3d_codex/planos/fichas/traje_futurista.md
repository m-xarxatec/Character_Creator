# Plano de modelado — Traje futurista azul de cuerpo entero con emblema luminoso

> Traje de cuerpo entero ceñido (tipo mono de una pieza, como un maillot largo), de tela azul claro brillante con
> **paneles azul oscuro** (canesú de los hombros, costados, espalda alta, triángulos de la ingle, bandas en espiral en
> las piernas y puños), **costuras finas oscuras**, **cuello alto**, mangas hasta la muñeca con **puño oscuro
> acampanado**, perneras hasta el tobillo y **emblemas rosas luminosos**: uno grande en la espalda (hexágono central,
> cuatro hexágonos alargados, cuatro rectángulos y cuatro trazos), una placa en el pecho y un rombo en el puño. Sale de
> la lámina `planos/Hoja técnica de traje futurista brillante.png` (seis vistas: frente, 3/4 delante, lado, espalda,
> otro lado, 3/4 detrás; cuatro detalles: cuello y pecho, puño, cadera, espalda). **Es una sola prenda**, no un
> conjunto: va en una sola pieza (no modular). Los assets parecidos ya aprobados son los de la **familia de maillots**
> (`claude_bodysuits/cortes.py`, la piel recortada y separada, pegada al cuerpo) y, sobre todo, el **mono largo
> utilitario** (`claude_mono/generar_mono_largo.py`: mono ceñido hasta el tobillo con paneles de otro color cortados
> por su línea con `claude_armadura_modular/zonas.py`). Se siguen las fases del apartado 7 en orden.
> La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código un traje ceñido de cuerpo entero (cuello a tobillos y muñecas) con paneles de color de borde
nítido, costuras en relieve, puños y emblemas en relieve, en **una sola pieza** con cinco zonas de color, que sigue a
la piel con mapa del cuerpo.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_traje_futurista/generar_traje_futurista.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_traje_futurista/` (`traje_futurista.glb`, `traje_futurista.glb.import`, `traje_futurista.mapa`, `pack.json`) |
| Pieza | id `traje_futurista`, nombre «Traje futurista azul» |
| Ranura | `ropa_torso`, `cubre: ["ropa_piernas"]` (como el mono largo y los bodysuits: una prenda de cuerpo entero que sustituye a lo del tronco y quita lo de las piernas) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`, con `.mapa` (receta de `guia_assets_con_mapa.md`); `own=()` (sin formas propias) |
| Licencia | `CC0-1.0`, autor «GameMolde»; fila en `CREDITOS.md` y `godot/CREDITOS.txt`; tamaño en `CLAUDE_MAX_BYTES` de `probar_packs.gd` (PROVISIONAL) |

**Reparto en ranuras**: la imagen es un único traje sin piezas separables (sin calzado, guantes ni casco), así que no
se reparte. Pies y manos quedan con la piel a la vista; el calzado se pone aparte en `ropa_pies`.

Herramientas que sirven (se importan, no se copian): `claude_bodysuits/cortes.py` (`cut_skin`, `sheet` con
`thick=False`, `neck_top`, `sleeve`, `refine_near`, `build` con `extras` y `zone_of`, `min_move`),
`claude_mono/generar_mono_corto.py` y `generar_mono_largo.py` (corte de la pernera con `cg.leg_frame`, paneles por
ángulo en la pierna `LEG_PANELS`, `collar`, `path_on` para barrer tiras sobre la tela, `cuff`, `extrude` para placas
con canto), `claude_armadura_modular/zonas.py` (cortar la malla por la línea de cada zona), `claude_cargo/generar_cargo.py`
(`leg_frame`, `AXIS_Z`), `claude_bodysuits/generar_top_arnes.py` (`axis`, `phi_of`, rayos desde el eje),
`claude_bodysuits/generar_bodysuit_dorado.py` (cuello alto bajo la barbilla con hueco mínimo a la cabeza y franjas en
relieve), `claude_bodysuits/generar_jersey_rosa.py` (cuello alto) y `herramientas/mapa.py` (`write_map`).

## 1. Ejes, puntos del cuerpo y medidas generales

- Metros; **Y arriba, el personaje mira a +Z, +X es su izquierda**. Simétrico en x = 0, **salvo la placa del pecho**
  (en el lado izquierdo del personaje, +X) **y el rombo del puño** (solo en el puño izquierdo).
- El cuerpo de `cuerpo.glb` tiene los brazos en pose A: las medidas del brazo van **a lo largo de su eje**.
- **`t` del brazo** (como el mono largo): 0 en `LeftUpperArm` (hombro), 1 en `LeftLowerArm` (codo), 2 en `LeftHand`
  (muñeca). Largo: brazo 0,242; antebrazo 0,239. **Ángulo `a` alrededor del brazo**: 0 = fuera y arriba, ±180° = hacia
  el costado, positivo hacia delante (criterio de `STRIP_ANG` del top blanco).
- **`t` de la pierna** (`cg.leg_frame`): 0 en `LeftUpperLeg` (cadera), 1 en `LeftLowerLeg` (rodilla), 2 en `LeftFoot`
  (tobillo). **Ángulo `b` alrededor de la pierna**: 0 = por fuera, +90° = delante, ±180° = por dentro, −90° = detrás.
- **Acimut `phi` alrededor del eje del tronco** (`ta.phi_of`): 0 = delante, ±90° = costados, 180° = detrás.
- Las medidas en (x; y) de delante o de detrás se proyectan sobre la tela con rayos desde el eje del tronco
  (`cg.AXIS_Z`) hacia +Z (delante) o −Z (detrás).

Puntos del cuerpo base (medidos en `cuerpo.glb`; el generador los vuelve a medir, no los copia):

| Punto | Posición (x; y; z) |
| --- | --- |
| Articulación `Hips` | (0; 0,874; 0,013) |
| Articulación `Chest` | (0; 1,020; −0,010) |
| Articulación `UpperChest` | (0; 1,095; −0,008) |
| Articulación `Neck` | (0; 1,414; 0,005) |
| Parte de abajo de la barbilla | y = 1,428 (z > 0,06) |
| Base del cuello delante / detrás | (0; 1,400; 0,070) / (0; 1,435; −0,030) |
| Articulación `LeftUpperArm` / `LeftLowerArm` / `LeftHand` | (0,170; 1,320; 0,019) / (0,331; 1,140; 0,020) / (0,453; 1,016; 0,183) |
| Articulación `LeftUpperLeg` / `LeftLowerLeg` / `LeftFoot` | (0,101; 0,866; 0,005) / (0,143; 0,474; 0,037) / (0,181; 0,069; 0,022) |
| Cima del pecho | (±0,070; 1,209; 0,152) |
| Media anchura del tronco | y = 1,30: 0,196 (con hombro); 1,20: 0,146; 1,10: 0,128; cintura 1,05: 0,123; 1,00: 0,136; 0,90: 0,155 |
| Delante / detrás del tronco (z) | y = 1,20: 0,151 / −0,056; 1,05: 0,136 / −0,037; 0,90: 0,121 / −0,090 (glúteos) |
| Entrepierna | y = 0,770 |
| Alto del cuerpo base | 1,659 |

Medidas generales del traje:

| Medida | Valor |
| --- | --- |
| Tela | Piel recortada y separada 0,0025, **de una cara** (`thick=False`, bordes que bajan a la piel), como el mono largo |
| Cuello alto | Borde de arriba de y = 1,500 detrás a y = 1,440 delante |
| Manga | Hasta la muñeca: la tela acaba en `t` = 1,57 (bajo el puño); el puño, de `t` = 1,55 a 1,97 |
| Pernera | Hasta el tobillo: corte en `t` de la pierna = 1,93, perpendicular a la pierna (`LEG_T` del mono largo) |
| Relieve de las costuras | Ancho 0,0016, alto 0,0007 |
| Relieve de los emblemas | Marco 0,0015 sobre la tela; interior 0,0010 |

Holguras (hueco de la cara de dentro a la piel):

| Zona | Holgura |
| --- | --- |
| Tronco, brazos y piernas (tela) | 0,0025 (pegada: marca el cuerpo); ≥ 0,0015 con cada forma |
| Cuello alto | 0,004 a la piel del cuello; **≥ 0,008 a la piel de la cabeza** (barbilla y mandíbula) |
| Puño, parte de arriba (`t` = 1,55–1,74) | 0,005 |
| Puño, parte de abajo acampanada (`t` = 1,74–1,97) | de 0,007 a 0,012 en la boca |
| Costuras y emblemas | Sobre la tela (0,0025 + su relieve) |

## 2. Lectura de la referencia

| Panel | Para qué sirve |
| --- | --- |
| Frente | Panel central claro del pecho al pubis; canesú oscuro de los hombros que baja por los costados; triángulos oscuros en la ingle; dos costuras verticales delante; placa del pecho; banda oscura del muslo que va de la ingle a la rodilla; puños |
| 3/4 delante | Cómo el panel oscuro del costado se ensancha en la cintura; la banda en espiral de la pierna pasa de dentro a delante de la rodilla |
| Lado (dos vistas) | Costado oscuro del sobaco a la cadera; banda oscura de atrás del muslo que baja a la pantorrilla y acaba en punta; cuello alto |
| Espalda | Panel oscuro de la espalda alta con el emblema; la espalda baja clara sube en punta en el centro; costuras en V sobre los glúteos; bandas oscuras de atrás de las piernas |
| 3/4 detrás | El rombo rosa del puño (lado de fuera del puño izquierdo) |
| Detalle cuello y pecho | Cuello alto liso con muesca en V en la base; canesú oscuro con costura junto a la sisa; costuras delante; placa del pecho (marco oscuro, relleno rosa, centro claro) |
| Detalle puño | Puño oscuro con borde de arriba en pico por fuera, franja clara y costura paralela encima; escalón a media altura; boca acampanada; rombo alargado rosa |
| Detalle cadera | Triángulo oscuro de la ingle separado del costado oscuro por una franja clara que sube del muslo hasta la cintura en punta |
| Detalle espalda | Disposición y forma exacta del emblema de la espalda; tira clara y costura entre el panel oscuro y la manga |

**Estilo**: traje ceñido y liso, de líneas limpias y curvas largas; el brillo de látex y el resplandor del rosa son
efectos de ilustración. Encaja con el estilo anime del programa: todo plano, con los colores por zona.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona de color | Rígida o sigue a la piel |
| --- | --- | --- | --- | --- |
| 1 | tela | La piel recortada (cuello a tobillos y muñecas) y separada, de una cara | clara | Sigue a la piel |
| 2 | canesú y costados | Panel oscuro de los hombros delante que baja por los costados hasta la cadera | paneles | Sigue a la piel |
| 3 | panel de la espalda | Panel oscuro de la espalda alta, del cuello a la cintura, con la punta clara abajo | paneles | Sigue a la piel |
| 4 | triángulos de la ingle | Dos triángulos oscuros delante, de la cintura a la entrepierna | paneles | Sigue a la piel |
| 5 | bandas de las piernas | Dos bandas oscuras en espiral por pierna (delante: ingle → rodilla; detrás: cadera → pantorrilla) | paneles | Sigue a la piel |
| 6 | cuello alto | Banda alrededor del cuello, con canto redondeado arriba | clara | Sigue a la piel |
| 7 | puños | Banda oscura de la muñeca a medio antebrazo, con escalón y boca acampanada | paneles | Sigue a la piel |
| 8 | costuras | Tiras finas en relieve: delante, sisas, base del cuello, glúteos, sobre el puño | costuras | Sigue a la piel |
| 9 | placa del pecho | Placa pequeña con marco oscuro, relleno rosa y centro claro | paneles, rosa y luz | Sigue a la piel (un juego de anclas) |
| 10 | emblema de la espalda | Hexágono, 4 hexágonos alargados, 4 rectángulos y 4 trazos, en relieve | rosa y luz | Sigue a la piel |
| 11 | rombo del puño | Hexágono alargado sobre el puño izquierdo | rosa y luz | Sigue a la piel (un juego de anclas) |

Las partes 2 a 5 **no son geometría aparte**: son la misma tela cortada por su línea con `zonas.py` (el color cambia
justo en el borde, sin escalera), como los paneles del mono largo.

## 4. Especificación de cada parte

### 4.1 Tela (parte 1)

- **Método**: generador de maillots, como el mono largo.
  1. `ct.sheet` de una cara en y = 0,05–1,52, separación 0,0025, con los cortes: `ct.neck_top(1.415)` (la tela acaba
     bajo el cuello alto, que la tapa 0,010); `ct.sleeve("Left"/"Right", t = 1,57)` (dentro del puño, que la tapa
     0,020); pernera cortada en `t` = 1,93 con `cg.leg_frame` (como `leg_cut` del mono).
  2. `ct.refine_near` a 0,006 entre vértices cerca de todas las líneas de zona (partes 2 a 5) y de las costuras, para
     que los cortes de `zonas.py` sigan la curva.
  3. **Bajo el puño y el cuello no hay tela de más**: lo que queda tapado (más de 0,010 dentro) se quita.
- **Altura sobre la superficie de debajo**: la piel, 0,0025.
- **Cara de dentro**: no se hace (una cara; los bordes bajan a la piel y quedan bajo el cuello y el puño). En el
  tobillo el borde baja a la piel sin ribete (la imagen no enseña ribete).

### 4.2 Canesú y costados (parte 2)

- **Método**: campo con signo sobre la tela (> 0 en el panel) cortado por su línea con `zonas.py`; zona paneles.
- **Delante** (rayos hacia +Z; media anchura `W` del panel central claro por altura, interpolada en y). Es oscuro todo
  lo de delante que queda fuera de `W` y por encima de la línea de la sisa (4.8), hasta el costado:

| y | `W` (borde del panel central claro) |
| --- | --- |
| 1,410 (base del cuello) | 0,045 |
| 1,360 | 0,080 |
| 1,300 | 0,100 |
| 1,220 | 0,115 (por fuera del pecho) |
| 1,120 | 0,095 |
| 1,050 | 0,082 (cintura) |
| 1,000 | 0,088 |

- **Por detrás del costado**: el panel llega a phi = 115° en y = 1,05–1,30 y a phi = 105° en y = 0,95 (sobre la cadera
  se estrecha y acaba en y = 0,90 en punta sobre la banda de atrás de la pierna, 4.5).
- **Arriba**: del borde del cuello (y = 1,415) por encima del hombro hasta 0,012 antes de la costura de la sisa (4.8):
  entre el panel y la costura queda una tira clara de 0,012 (se ve en los detalles del pecho y de la espalda).
- **Abajo** (por debajo de y = 1,02): el borde de dentro del costado lo marca la **franja clara de la cadera**: una
  franja clara que sube desde el muslo y acaba en punta en (±0,105; 1,020) delante; media anchura 0,000 en y = 1,020,
  0,018 en y = 0,960, 0,030 en y = 0,900 y se abre en el muslo claro en y = 0,860. Por dentro de esta franja está el
  triángulo de la ingle (4.4); por fuera, el costado.

### 4.3 Panel de la espalda (parte 3)

- **Método**: el mismo que 4.2, con rayos hacia −Z; zona paneles. Une con el canesú por encima de los hombros y con los
  costados.
- **Arriba**: del borde del cuello por detrás hasta 0,012 antes de la costura de la sisa.
- **Abajo**: la espalda baja clara sube en punta por el centro hasta (0; 1,080); su borde va a (±0,050; 1,040),
  (±0,090; 0,990) y (±0,115; 0,950), donde se junta con el costado. Por debajo de ese borde, la espalda baja y los
  glúteos son claros.
- El emblema de la espalda (4.10) va todo sobre este panel.

### 4.4 Triángulos de la ingle (parte 4)

- **Método**: el mismo que 4.2, delante; zona paneles.
- Entre el panel central claro y la franja clara de la cadera, de y = 1,020 a la entrepierna. Borde de dentro (el del
  panel central): `W` = 0,088 en y = 1,000, 0,075 en 0,950, 0,045 en 0,880, 0,015 en 0,800 y 0,000 en la entrepierna
  (0,770): el panel central claro acaba en punta entre las piernas.
- Borde de fuera: la franja clara de la cadera (4.2). Por debajo de y = 0,860 el triángulo sigue sin corte en la banda
  de delante de la pierna (4.5).

### 4.5 Bandas de las piernas (parte 5)

- **Método**: paneles por ángulo `b` alrededor de la pierna, interpolados en `t` (como `LEG_PANELS` del mono largo pero
  con el centro que gira: banda en espiral); borde cortado con `zonas.py`; zona paneles. Las puntas acaban en 0,04 de
  `t` (los dos bordes se juntan en curva, sin escalón).
- **Banda de delante** (de la ingle a la rodilla):

| `t` | Centro `b` | Media anchura |
| --- | --- | --- |
| 0,05 (ingle, une con el triángulo) | 160° | 35° |
| 0,40 | 135° | 38° |
| 0,75 | 100° | 45° |
| 1,00 (rodilla) | 75° | 45° |
| 1,20 | 70° | 25° |
| 1,30 (punta) | 70° | 0° |

- **Banda de atrás** (de la cadera a la pantorrilla; une con el costado en y = 0,90):

| `t` | Centro `b` | Media anchura |
| --- | --- | --- |
| 0,00 | −10° | 20° |
| 0,30 | −70° | 30° |
| 0,70 | −110° | 40° |
| 1,00 (corva) | −120° | 50° |
| 1,30 | −125° | 35° |
| 1,45 (punta en la pantorrilla) | −125° | 0° |

- Donde las dos bandas se tocan (dentro de la rodilla) quedan unidas en una sola zona oscura; entre ellas, delante de
  la espinilla y por fuera del muslo, la tela es clara.

### 4.6 Cuello alto (parte 6)

- **Método**: el cuello del jersey rosa o del mono corto (`collar`): banda medida con rayos desde el eje del cuello a
  la piel (+0,004), liso, sin pliegues.
- **Medidas**: de y = 1,405 (cubre 0,010 el borde de la tela) hasta el borde de arriba, que va en un plano de
  y = 1,500 detrás a y = 1,440 delante. Donde la piel de la cabeza (barbilla, mandíbula) quede a menos de 0,008, el
  borde baja hasta dejar 0,008 (como el bodysuit negro y dorado).
- Grosor 0,002; canto de arriba redondeado (radio 0,001). **Cara de dentro**: solo 0,010 bajo el borde de arriba (lo
  que se ve de lado); el resto no se ve.
- 48 divisiones alrededor, 8 a lo alto. Zona clara.

### 4.7 Puños (parte 7)

- **Método**: barrido de un perfil por el anillo de la piel del antebrazo (rayos desde el eje del brazo, `cuff` del mono
  corto), con el radio interior = piel + holgura del 1 en cada `t`. Zona paneles.
- **Forma**: de `t` = 1,55 a 1,97 (0,100 m).
  - Borde de arriba en `t` = 1,55, salvo un **pico** por fuera: sube a `t` = 1,48 en a = 0 y vuelve a 1,55 en a = ±30°
    (bordes rectos: punta en V hacia el codo).
  - Parte de arriba, `t` = 1,55–1,74: holgura 0,005, grosor 0,002.
  - **Escalón** en `t` = 1,74: la parte de abajo sale 0,0015 más, con un canto de 0,001.
  - Parte de abajo, `t` = 1,74–1,97: la holgura crece de 0,007 a 0,012 en la boca (acampanada).
  - Boca en `t` = 1,97, perpendicular al eje del brazo, con canto redondeado (radio 0,0015).
- **Cara de dentro**: solo 0,015 hacia dentro desde la boca (se ve por ella).
- 40 divisiones alrededor, 14 a lo largo.

### 4.8 Costuras (parte 8)

- **Método**: tiras finas barridas sobre la tela (`path_on` del mono corto: curva de control proyectada con rayos y
  alisada), perfil de media caña de 0,0016 × 0,0007. Zona costuras. 6 divisiones del perfil; un punto cada 0,006 de
  la curva.
- **Costuras de delante** (dos, simétricas; rayos hacia +Z): de la base del cuello a la ingle, por
  (±0,030; 1,405), (±0,055; 1,330), (±0,070; 1,260), (±0,062; 1,170), (±0,048; 1,090), (±0,045; 1,030),
  (±0,058; 0,960) y acaban en el borde del triángulo de la ingle en (±0,060; 0,930).
- **Sisas** (una por brazo): anillo alrededor del brazo en `t` = 0,06, de a = −120° a a = +120° (por arriba; no pasa
  por la axila, donde se arrugaría). Junto a ella, por dentro, la tira clara de 0,012 (4.2 y 4.3).
- **Base del cuello**: tira alrededor del borde de abajo del cuello alto (y = 1,405), con una muesca en V delante: baja
  a (0; 1,388) entre x = ±0,018.
- **Glúteos** (dos, simétricas; rayos hacia −Z): de (±0,115; 0,950) a (±0,060; 0,900) y a (0; 0,865) (arriba del
  surco): una V sobre los glúteos.
- **Sobre el puño**: paralela al borde de arriba del puño (pico incluido), 0,006 más hacia el codo (entre las dos
  queda una franja clara de 0,005).

### 4.9 Placa del pecho (parte 9)

- **Posición**: lado izquierdo del personaje, sobre el borde del canesú; centro en (0,088; 1,335), rayo hacia +Z.
- **Forma**: rectángulo de 0,045 × 0,016 con las esquinas cortadas a 45° (0,003), girado 20° (el extremo de fuera
  más alto).
  - Marco: el contorno entero, alto 0,0015 sobre la tela, borde de 0,003 de ancho. Zona paneles.
  - Relleno: el hueco del marco (0,039 × 0,010), alto 0,0012. Zona rosa.
  - Centro: rectángulo de 0,030 × 0,004 en el centro del relleno, alto 0,0014. Zona luz.
- **Método**: parches con grosor sobre la tela (`extrude` del mono corto: contorno extruido en un solo marco, canto de
  0,0005). Cara de debajo, no (pegada a la tela).

### 4.10 Emblema de la espalda (parte 10)

- **Posición**: sobre el panel de la espalda; todas las medidas en (x; y) con rayos hacia −Z. Lados vistos **desde
  atrás**: +X (izquierda del personaje) queda a la izquierda de la imagen.
- **Método**: parches con grosor sobre la tela (como la placa del pecho). Cada forma con marco rosa (zona rosa) y,
  si es hueca, interior claro (zona luz) un poco más bajo. Sin cara de debajo.

| Forma | Centro (x; y) | Medidas | Giro | Relleno |
| --- | --- | --- | --- | --- |
| Hexágono central | (0; 1,245) | 0,034 entre lados planos (vértices arriba y abajo) | 0° | Marco 0,005, interior luz |
| Hexágono alargado arriba (dos) | (±0,052; 1,292) | 0,072 × 0,030, puntas en cuña de 0,012 | Eje a 40°: la punta de dentro más alta | Marco 0,005, interior luz |
| Hexágono alargado abajo (dos) | (±0,052; 1,198) | 0,072 × 0,030 | Eje a 40°: la punta de dentro más baja | Marco 0,005, interior luz |
| Rectángulo arriba (dos) | (±0,098; 1,340) | 0,014 × 0,022 | 35° (inclinado hacia fuera) | Lleno, rosa |
| Rectángulo abajo (dos) | (±0,098; 1,150) | 0,014 × 0,022 | −35° | Lleno, rosa |
| Trazo arriba (dos) | De (±0,040; 1,392) a (±0,022; 1,362) y de ahí a (±0,012; 1,368) | Ancho 0,004 | — | Lleno, rosa |
| Trazo abajo (dos) | De (±0,045; 1,155) a (±0,012; 1,138) y de ahí a (±0,055; 1,105) | Ancho 0,004 | — | Lleno, rosa |

- Los cuatro hexágonos alargados forman un rombo alrededor del central (sus ejes son tangentes a él).
- Alturas: marco 0,0015 sobre la tela; interior 0,0010; formas llenas 0,0015. Canto de 0,0005.

### 4.11 Rombo del puño (parte 11)

- **Posición**: sobre la parte de abajo del puño izquierdo, lado de fuera hacia atrás (a = −30°), centrado en
  `t` = 1,85.
- **Forma**: hexágono alargado a lo largo del brazo, 0,036 × 0,016, puntas en cuña de 0,008. Marco rosa de 0,003
  (alto 0,0012 sobre el puño); interior luz (0,0008).
- **Método**: parche con grosor sobre el puño (rayos desde el eje del brazo).

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| clara | (0, 0, 0) | tela, cuello alto | `#2E9FD8` |
| paneles | r (1, 0, 0) | canesú y costados, panel de la espalda, triángulos de la ingle, bandas de las piernas, puños, marco de la placa del pecho | `#16306E` |
| costuras | g (0, 1, 0) | costuras | `#0F2557` |
| rosa | b (0, 0, 1) | marcos y formas llenas de los emblemas, relleno de la placa del pecho | `#FF2D8C` |
| luz | r + b (1, 0, 1) | interiores de los emblemas, centro de la placa del pecho | `#FFE3F1` |

La imagen trae un único juego de colores: no hay tabla de variantes. Las costuras son zona aparte de los paneles
(hoy casi del mismo azul oscuro) para poder darles otro color más adelante.

## 6. Seguir al cuerpo y presupuesto

**Pesos y formas**

- Tela, paneles, cuello, puños y costuras: anclas de la piel con `sud.nearest_skin(puntos, 8, máscara)` (como
  `ct.build`; máscara del tronco, del brazo o de la pierna según la zona) y pesos de la piel cercana (máximo 4
  influencias, suman 1). Formas con el **mapa del cuerpo** (`write_map`, `own=()`), con `min_move` de 0,0005 como el
  mono corto.
- Cuello: pesos de la piel del cuello (mezcla `Neck`/`UpperChest`). Puños: los de la piel del antebrazo en su `t`
  (`LowerArm`, con `Hand` en la boca según la piel).
- **Placa del pecho y rombo del puño**: cada uno con **un solo juego** de anclas y pesos, el del punto de la tela bajo
  su centro (se mueven en bloque y no se deforman).
- **Emblema de la espalda**: cada forma sigue a la piel vértice a vértice (es grande y se apoya en la espalda, que se
  dobla); los marcos son finos y no se rompen.
- Las costuras siguen a la tela con su altura sobre la piel.

**Presupuesto orientativo**

| Parte | Triángulos | Vértices |
| --- | --- | --- |
| Tela con los paneles (una cara, refinada cerca de las líneas) | 44 000 | 23 000 |
| Cuello alto | 1 800 | 1 000 |
| Puños (los dos) | 3 400 | 1 800 |
| Costuras | 4 000 | 2 600 |
| Placa del pecho | 300 | 200 |
| Emblema de la espalda | 2 400 | 1 500 |
| Rombo del puño | 200 | 130 |
| **Total** | **≈ 56 000** | **≈ 30 200** |

Con mapa del cuerpo el `.glb` no lleva formas: se espera de 1,5 a 2,5 MB (el mono corto, con mapa, 1,66 MB). El ajuste
debe quedar en `fit_primera_s` ≤ 1 s con 4 hilos: si pasa, se baja el refinado lejos de las líneas antes de quitar
detalle. Sin caras ocultas: la tela bajo el cuello y bajo el puño se quita; los parches no llevan cara de debajo.

## 7. Fases de trabajo

1. **Medir el cuerpo**: articulaciones del 1, eje del tronco (`cg.AXIS_Z`), ejes de brazos y piernas, `t`, `a`, `b` y
   `phi` de cada vértice de la piel; eje y radio del cuello por altura; piel de la cabeza cerca del cuello.
2. **Tela**: `ct.sheet` de una cara con los cortes del cuello, las mangas y las perneras; refinado cerca de las líneas.
3. **Paneles**: campos del canesú y costados, la espalda, los triángulos de la ingle y las bandas de las piernas;
   cortar la tela por cada línea con `zonas.py`.
4. **Cuello alto y puños**.
5. **Costuras**: delante, sisas, base del cuello con muesca, glúteos y sobre los puños.
6. **Emblemas**: placa del pecho, emblema de la espalda y rombo del puño izquierdo.
7. **Zonas**: `COLOR_0` de la tabla del 5 (cada zona en su propia geometría o en su lado del corte).
8. **Pesos y formas**: anclas de la piel, juego único para la placa y el rombo, mapa del cuerpo.
9. **Pack**: `traje_futurista.glb` con su `.import` y `.mapa`, `pack.json` (ranura `ropa_torso`,
   `cubre: ["ropa_piernas"]`, `sigue_al_cuerpo: true`, licencia `CC0-1.0`), créditos y tamaño en `probar_packs.gd`;
   fila en la tabla de `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: el brillo de látex y los reflejos, el resplandor de los emblemas (emisión: para más adelante,
  cuando haya materiales; hoy la zona luz es solo un color claro), sombras, fondos y marcos de los paneles.
- **Una sola prenda**: no hay piezas separables (ni guantes, ni botas, ni casco), así que no se reparte en ranuras ni
  va en pack modular. Si se quisiera calzado a juego, sería otro asset en `ropa_pies` (con horma propia).
- **Cuerpo neutro**: la lámina dibuja un cuerpo muy femenino; el traje sigue a la piel con el mapa, así que tomará la
  forma de cada cuerpo (no se modela pecho ni cadera propios).
- **Deducido porque no se ve**: los pies (la lámina corta las piernas en el tobillo: el traje acaba en el tobillo, sin
  pie); el interior de la boca del puño (oscuro, zona paneles); el recorrido de las bandas de la pierna por dentro de
  la rodilla (se unen).
- **Decidido por defecto (a revisar por el usuario)**:
  - Perneras hasta el tobillo, sin pie ni calcetín (lo más sencillo; la lámina no enseña los pies).
  - Manos libres: la manga acaba en la boca del puño (la imagen no enseña guantes).
  - Rombo rosa solo en el puño **izquierdo**, por fuera (solo se ve en una vista); el derecho, liso.
  - Placa del pecho solo en el lado **izquierdo** del personaje (como el frente).
  - Paneles oscuros a ras de la tela (cortados por su línea), sin escalón: la imagen no enseña grosor en sus bordes.
  - Bandas de las piernas simplificadas a dos espirales por pierna con las tablas del 4.5 (la imagen cambia algo de
    una vista a otra).
  - Trazos del emblema de la espalda simplificados a dos segmentos cada uno.
  - El interior claro de los emblemas y del centro de la placa es una zona aparte («luz»), no blanco pintado.
  - Costuras como zona aparte del azul oscuro de los paneles.
  - Sin costura en la axila (la sisa solo por arriba) para que no se arrugue al mover el brazo.
- **Lo que no cabe**: el cuello delante no puede llegar tan alto como en la lámina sin entrar en la barbilla: delante
  acaba en y = 1,440 y baja donde la cabeza quede a menos de 0,008.
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes
  de decidir. Las decisiones técnicas puede tomarlas libremente.
