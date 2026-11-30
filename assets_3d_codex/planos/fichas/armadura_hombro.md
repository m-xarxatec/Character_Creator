# Plano de modelado — Armadura de hombros de acero con gola y hombreras de filas

> Pieza de acero que cubre la parte alta del tronco y los dos hombros: una **gola** (placa del cuello) con escote en V
> delante, punta en V abajo y bajo en alas de murciélago detrás, dos **aletas** que suben junto al cuello con forro de
> cuero, y dos **hombreras** grandes en campana: una **copa** arriba y **cuatro filas de placas rectangulares
> remachadas** que se solapan como tejas. Sale de la lámina `planos/Lámina técnica de armadura de hombro metálica.png`
> (tres vistas grandes, cinco vistas de giro, planta, vista desde abajo, perfil de la gola, nueve detalles, despiece,
> alambre y vistas en gris). Assets parecidos ya aprobados: la **hombrera** de la armadura modular
> (`claude_armadura_modular/generar_acero.py`: cúpula medida desde la articulación del hombro con bandas de láminas,
> `Dome`, `band`, `envelope`), los **guanteletes medievales** (`claude_guanteletes_medievales/`: placas rígidas con su
> hueso y formas de la piel de ese hueso), la **coraza** (`claude_coraza/`: envolvente lisa del tronco) y los **cascos
> medieval y cornudo** (`claude_casco_medieval/`, `claude_casco_cornudo/`: parches con grosor y borde ajustado al
> contorno, tiras, remaches). Se siguen las fases del apartado 7 en orden. La revisión visual la hace el usuario en el
> programa.

## 0. Objetivo y entregables

Generar por código una armadura de hombros simétrica (gola, aletas y dos hombreras de cuatro filas) que se lleva
**encima de la ropa** (deja aire para una manga abullonada), con las placas rígidas repartidas entre el tronco, la
clavícula y el brazo para que no choquen al moverlo, en una sola pieza con cuatro zonas de color.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_armadura_hombro/generar_armadura_hombro.py` (`~/.venvs/gamemolde_assets/bin/python`, numpy + scipy) |
| Pack | `godot/packs/claude_armaduras_hombro/` (`armadura_hombro.glb`, `armadura_hombro.glb.import`, `armadura_hombro.mapa`, `pack.json`) |
| Pieza | id `armadura_hombro`, nombre «Armadura de hombros de acero» |
| Ranura | `accesorio`, `cubre: []` (como los guanteletes: va encima de cualquier ropa y no quita nada) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`; pesos rígidos por hueso y formas con mapa del cuerpo (`guia_assets_con_mapa.md`) |
| Licencia | `CC0-1.0`, autor «GameMolde»; fila en `CREDITOS.md` y `godot/CREDITOS.txt`; tamaño en `CLAUDE_MAX_BYTES` de `probar_packs.gd` (PROVISIONAL) |

Herramientas que sirven (se importan, no se copian): `claude_bodysuits/cortes.py` (`sud`, `tr`, `bk`, `P0`;
`sud.nearest_skin`, `sud.ARM`, `sud.main_bone`, `sud.arm_w`, `sud.JN`), `claude_armadura_modular/generar_acero.py`
(`Dome`, `envelope`, `perp`, el reparto de cúpula y bandas), `claude_botas_medievales/generar_botas.py` (`grid_slab`,
`rivet`), `claude_casco_medieval/generar_casco_medieval.py` (`patch`: parche con grosor y borde llevado al contorno;
`slab`), `claude_traje/generar_traje.py` (`sweep` para tiras y tubos; `card`), `claude_guanteletes/generar_guanteletes.py`
(`write` con huesos por vértice, como lo usan los guanteletes medievales) y `herramientas/mapa.py` (`write_map`).

## 1. Ejes, puntos del cuerpo y medidas generales

- Metros; **Y arriba, el personaje mira a +Z, +X es su izquierda**. **Simétrica en x = 0**: se construye el lado
  izquierdo (+x) y el derecho es su espejo (x → −x, huesos `Left*` → `Right*`).
- El cuerpo base está en pose A: el brazo baja **48°** desde la horizontal. Todas las medidas de la hombrera se dan
  respecto a **J = articulación `LeftUpperArm`** y al **eje del brazo** `u` = de J al codo (unitario,
  (0,667; −0,745; 0,004)), largo 0,242 m. El generador los vuelve a medir sobre el cuerpo; no copia los números.
- **`t` del brazo**: 0 en J, 1 en el codo; `s` = t · 0,242 (distancia a lo largo de `u`).
- **`β`**: ángulo de una dirección que sale de J con el eje `u` (0° = hacia el codo; 90° = perpendicular al brazo;
  180° = hacia el cuello, arriba y adentro).
- **`a`**: ángulo alrededor del eje del brazo; 0° = lado de fuera y arriba (dirección (0,745; 0,667; 0)), +90° =
  delante (+z), −90° = detrás, ±180° = hacia el costado del tronco (axila).
- **`ρ`**: distancia al eje del brazo. **`R`**: distancia a J.
- La gola se mide respecto al **cuello** (articulación `Neck`) y en coordenadas del mundo.

Puntos del cuerpo base (medidos en `cuerpo.glb`):

| Punto | Posición (x; y; z) |
| --- | --- |
| Articulación `Neck` | (0; 1,414; 0,005) |
| Base del cuello delante (hueco del esternón) | (0; 1,400; 0,070) |
| Base del cuello detrás | (0; 1,435; −0,030) |
| Media anchura del cuello | 0,053 a y = 1,44 |
| Parte de abajo de la barbilla | y = 1,428 |
| Oreja (lóbulo) | x = ±0,084; y = 1,500 |
| Articulación `LeftShoulder` (inicio de la clavícula) | (0,023; 1,343; 0,022) |
| J, articulación `LeftUpperArm` | (0,170; 1,320; 0,019) |
| Codo, articulación `LeftLowerArm` | (0,331; 1,140; 0,020) |
| Línea del hombro (lo más alto de la piel) | y = 1,394 en x = 0,10; 1,372 en x = 0,16 |
| Acromion | x = 0,200; y = 1,360 |
| Radio de la piel del brazo (`ρ`, lado de fuera) | t = 0,1: 0,077 (deltoides); t = 0,3: 0,055; t = 0,5: 0,046 |
| Distancia de J a la piel (lado de fuera, a = 0) | β = 97° (arriba y fuera): 0,068; β = 61°: 0,081; β = 49°: 0,084 |

Medidas generales:

| Medida | Valor |
| --- | --- |
| Ancho total (de punta a punta de las hombreras) | 0,69 (x = ±0,345, en el bajo de la fila 4) |
| Alto de la copa | y = 1,440 sobre J (lo más alto de la hombrera) |
| Punta alta de las aletas | y = 1,485 |
| Punta baja de la gola delante | (0; 1,255) |
| Punta baja de la gola detrás | (0; 1,262) |
| Bajo de la hombrera (fila 4) | t = 0,58 |
| Grosor del acero | 0,003 la gola; 0,0028 copa, placas y aletas |
| Paso entre capas que se solapan | 0,004 (cara de fuera de la de abajo a la cara de dentro de la de encima: 0,0012) |

### Holguras (cara de dentro del acero a la piel) y aire para la ropa

| Zona | Holgura a la piel | Qué cabe debajo |
| --- | --- | --- |
| Gola, pecho y espalda | 0,014 (alisada: no marca el pecho ni los omóplatos) | Una prenda del tronco hasta 0,010 (el bolero previsto: 0,008 + 0,002 de tela) |
| Borde del cuello de la gola | ≥ 0,020 a la piel del cuello; ≥ 0,010 a la cara de fuera de un cuello alto de 0,010 | Cuello alto del bolero |
| Copa junto al corte del cuello (x = 0,115) | 0,028 | Hombro de una prenda (bolero: 0,015–0,030 en la copa de la manga) |
| Copa sobre el hombro (β = 90°–125°) | 0,060–0,072 (la exige la esfera de deslizamiento, ver 4.3) | Copa alta de una manga abullonada |
| Brazo por fuera, t = 0–0,45 (filas 1 a 3) | **`ρ` ≥ 0,100 desde el eje del brazo** (≥ 0,050 sobre la piel) | Manga abullonada hasta 0,095 desde el eje (la del bolero previsto: 0,095 en t = 0,12; 0,092 en t = 0,30; 0,088 en t = 0,45) con 0,005 libres |
| Brazo, t = 0,45–0,58 (fila 4) | `ρ` ≥ 0,100 (0,054–0,058 sobre la piel) | La manga abullonada cuando se recoge (0,075 en t = 0,56) |
| Aletas, cara de dentro | ≥ 0,033 a la piel del cuello | Cuello alto |

**Reparto del movimiento** (para que el acero no choque con el cuerpo ni consigo mismo al mover el brazo):

| Parte | Hueso | Por qué |
| --- | --- | --- |
| Gola y aletas | `UpperChest` | Placa del tronco; no se mueve con el brazo |
| Copa y fila 1 | `LeftShoulder` (y `RightShoulder`) | Siguen a la clavícula; quedan **encima** de las filas del brazo |
| Filas 2, 3 y 4 | `LeftUpperArm` (y `RightUpperArm`) | Giran con el brazo **por debajo** de la fila 1 y la copa |

Las caras que se deslizan (la cara de dentro de la copa y de la fila 1 en el lado de fuera, y la franja de arriba de la
fila 2) son **esferas centradas en J**: al girar el brazo alrededor de J, la fila 2 se mete bajo la fila 1 y la copa sin
tocarlas. Rango cubierto: del brazo 20° más bajo que la pose A (la fila 2 sigue tapada por la fila 1 en 20°) hasta la
pose T (48° más alto: la franja de arriba de la fila 2 llega a β = 124°, aún dentro de la esfera de la copa), y de 30°
hacia delante a 30° hacia atrás. Las filas no pasan de a = ±100° (el lado del costado queda abierto, como la vista desde
abajo de la lámina), así que el borde de las filas no entra en el tronco en la pose A ni al bajar el brazo 20°.

## 2. Lectura de la referencia

| Panel de la imagen | Para qué sirve |
| --- | --- |
| Fila 1: 3/4 izquierda, frente, 3/4 derecha | Silueta general: gola en V con arista central, aletas junto al cuello, hombreras en campana; número y orden de las filas (la de arriba encima, como tejas); placas con marco remachado |
| Fila 2: laterales, 3/4 traseros, espalda | Las filas rodean el hombro de delante a detrás; espaldar liso con bajo en alas de murciélago y punta en el centro; la aleta vista de lado |
| Fila 3: planta | Hueco del cuello ovalado con punta delante; la copa como placa grande por encima |
| Fila 3: desde abajo | La hombrera está abierta por el lado del costado; se ven las caras de dentro de las placas |
| Fila 3: perfil de la gola | Las aletas suben casi en vertical y se abren hacia fuera arriba; la gola baja en V entre ellas |
| Detalle 1 | Remache de cúpula |
| Detalle 2 | Borde enrollado con muescas (cordón) en el bajo y el cuello de la gola |
| Detalles 3, 4 y 5 | Marco remachado de cada placa; solape de filas y de placas vecinas; triángulo en relieve en el centro de las placas |
| Detalle 6 | Esquina de dentro oscura (sombra: no se modela) |
| Detalle 7 | Punta en V de la gola con reborde |
| Detalle 8 | Aleta con el borde de arriba enrollado hacia fuera y forro de cuero marrón por dentro |
| Detalle 9 | Interior de la hombrera: placas solapadas vistas desde dentro |
| Despiece | Piezas: gola, aletas, copa y placas sueltas en columnas (cuatro filas por lado) |
| Alambre y vistas en gris | Lisura de las superficies (rejilla gruesa) y que marcos y remaches son geometría |

**Estilo**: acero gris liso con bordes marcados y mucho remache, siluetas grandes y limpias (armadura de fantasía).
Las texturas de golpes y el brillo metálico no se modelan.

## 3. Lista de partes

Cada parte existe en los dos lados salvo la gola (una, centrada).

| N.º | Nombre | Descripción | Zona | Rígida (hueso) o sigue a la piel |
| --- | --- | --- | --- | --- |
| 1 | gola | Placa del cuello, delante y detrás en una, con escote en V, punta en V abajo, bajo de murciélago detrás y arista central | acero | Rígida, `UpperChest` |
| 2 | cordón de la gola | Borde enrollado con muescas en el cuello y en el bajo de la gola | ribete | Rígida, `UpperChest` |
| 3 | aletas | Dos placas que suben junto al cuello, abiertas hacia fuera arriba | acero | Rígida, `UpperChest` |
| 4 | borde de las aletas | Tubo enrollado por el borde de arriba de cada aleta | ribete | Rígida, `UpperChest` |
| 5 | forro de las aletas | Placa fina de cuero en la cara de dentro de cada aleta | cuero | Rígida, `UpperChest` |
| 6 | copas | Placa grande sobre cada hombro, del cuello a lo alto del brazo | acero | Rígida, `LeftShoulder` / `RightShoulder` |
| 7 | marco de las copas | Tira remachada a 0,010 del borde de cada copa | ribete | Rígida, como la copa |
| 8 | placas de la fila 1 | 5 placas por lado | acero | Rígida, `LeftShoulder` / `RightShoulder` |
| 9 | placas de las filas 2 a 4 | 5 placas por fila y lado | acero | Rígida, `LeftUpperArm` / `RightUpperArm` |
| 10 | marcos de las placas | Tira por los cuatro bordes de cada placa de las filas | ribete | Rígida, como su placa |
| 11 | triángulos | Relieve triangular en el centro de cada placa de las filas | acero | Rígida, como su placa |
| 12 | remaches | Cúpulas en marcos, copas y bajo de la gola | remaches | Rígida, como la placa en la que van |

## 4. Especificación de cada parte

### 4.1 Gola (parte 1)

- **Forma**: una sola placa que rodea la base del cuello: peto alto delante, espaldar alto detrás, unidos sobre los
  hombros hasta |x| = 0,150 (bajo la copa).
- **Contorno** (en el mundo; el generador lo pasa a la superficie con rayos desde el eje del cuello):
  - Borde del cuello: punta del escote en (0; 1,378) delante; recta hasta (±0,055; 1,418); curva alrededor del cuello
    con media anchura 0,078 en y = 1,432 a los lados; detrás, (0; 1,448). Visto desde arriba, óvalo con punta delante.
  - Bajo delante: recta de (0; 1,255) a (±0,150; 1,335) (V abierta).
  - Bajo detrás (alas de murciélago): (0; 1,262) punta → (±0,055; 1,305) → (±0,115; 1,280) → (±0,150; 1,290),
    con curvas suaves entre puntos salvo en la punta del centro.
  - Lados: el plano |x| = 0,150, que queda bajo la copa y las filas.
- **Método**: piel copiada, recortada e hinchada como el peto de la coraza: recortar la piel de `Chest`, `UpperChest`,
  `Neck` (solo bajo y = 1,450) y los dos `Shoulder` por el contorno de arriba; hinchar 0,014 hacia fuera; alisar
  (20 pasadas de Taubin, bordes quietos) para que sea una chapa lisa; volver a empujar donde quede a menos de 0,014.
  Cortar el borde por su línea (`claude_armadura_modular/zonas.py`) para que quede recto, sin escalera.
- **Arista central**: delante, de la punta del escote a la punta de abajo, una cresta en tejado de 0,006 de alto y
  ±0,030 de ancho (perfil en V con el vértice redondeado a 0,004); detrás, la misma con 0,003 de alto, de (0; 1,448)
  a la punta. Se hace desplazando la chapa hacia fuera, no con una pieza aparte.
- **Grosor**: 0,003 hacia fuera, con canto. **Cara de dentro**: sí (se ve por el cuello y por el bajo).
- **Altura sobre la superficie de debajo**: piel + 0,014.
- **Tapado**: la parte de la gola que queda más de 0,020 bajo la copa (|x| > 0,135 bajo la copa) se quita.

### 4.2 Cordón de la gola (parte 2)

- Tubo de radio 0,0035 barrido por el borde del cuello y por todo el bajo (delante y detrás), apoyado en el canto de
  la gola (la mitad sobre la cara de fuera). Termina en |x| = 0,135 (bajo la copa).
- **Muescas** (detalle 2): cada 0,012 de recorrido el radio baja a 0,0022 en un tramo de 0,003, con transición suave;
  en la punta en V de delante y en la de detrás, sin muesca a ±0,010 del vértice (reborde liso del detalle 7).
- **Método**: barrido de un perfil circular de 8 lados por la curva del borde (`sweep`), con el radio variable.
- Zona **ribete**. Cara de dentro: no (el tubo es cerrado).

### 4.3 Copas (parte 6)

- **Forma**: casquete grande sobre el hombro, del corte del cuello (plano x = ±0,115) hasta β = 88° por fuera, y de
  a = −100° (detrás) a a = +100° (delante). Sus bordes delantero y trasero son meridianos de `a` constante.
- **Radio de la cara de dentro, `R` desde J**:
  - β de 88° a 125°: **esfera R = 0,140** (zona de deslizamiento de la fila 2).
  - β de 125° al corte del cuello: baja con una curva suave (smoothstep) de 0,140 a (distancia de J a la piel en esa
    dirección + 0,028) en el corte; nunca menos que la cara de fuera de la gola + 0,008 (así, al bajar el hombro, la
    copa no pisa la gola).
- **Método**: rejilla en ángulos (β, a) alrededor de J como `Dome.band` de la hombrera de la armadura modular, con
  `R` de la regla de arriba en vez de la piel medida; el borde del cuello, llevado al plano x = 0,115 con el ajuste de
  contorno de `patch` del casco medieval. Grosor 0,0028 hacia fuera, con canto.
- **Medidas que salen**: lo más alto a y = 1,440; borde de fuera (β = 88°) a 0,140 de J; ancho de delante a detrás
  sobre el hombro 0,26.
- **Altura sobre la superficie de debajo**: la indicada (piel + 0,028 a 0,072). **Cara de dentro**: sí (se ve desde
  abajo y por el hueco del cuello).

### 4.4 Marco de las copas (parte 7)

- Tira de sección rectangular redondeada, 0,008 de ancho y 0,0015 de alto, a 0,010 hacia dentro del borde de la copa,
  siguiendo todo su contorno (un rectángulo curvo de esquinas redondeadas con radio 0,012).
- **Método**: tira fina barrida sobre la superficie de la copa (rayos desde J para apoyarla).
- **Remaches**: 12 por copa en el centro de la tira: uno en cada esquina y 8 repartidos a distancias iguales.

### 4.5 Placas de las filas (partes 8 y 9)

Cada fila es una banda alrededor del brazo, de a = −100° a +100°, partida en **5 placas** de 40° de `a` cada una, con
3° de solape con la vecina: la placa central (a de −20° a +20°) va encima de sus dos vecinas, y cada vecina encima de la
siguiente hacia el borde (las placas bajan hacia delante y hacia atrás como tejas). Columnas alineadas entre filas.

| Fila | Hueso | Arriba → abajo | Cara de dentro | Solape con la fila de encima |
| --- | --- | --- | --- | --- |
| 1 | `LeftShoulder` | β = 92° → 72° | Esfera R = 0,136 | Bajo la copa, 4° (0,010) |
| 2 | `LeftUpperArm` | β = 76° → 56° | Esfera R = 0,132 (en el borde de abajo, `ρ` = 0,109; t = 0,31) | Bajo la fila 1, 4° (0,010) |
| 3 | `LeftUpperArm` | t = 0,28 → 0,45 | Superficie de revolución alrededor de `u`: `ρ` = 0,103 → 0,106 | Bajo la fila 2, de t = 0,28 a 0,31 |
| 4 | `LeftUpperArm` | t = 0,42 → 0,58 | `ρ` = 0,100 → 0,104 | Bajo la fila 3, de t = 0,42 a 0,45 |

- **Campana**: las filas 3 y 4 se abren hacia abajo (`ρ` crece con t), como en la lámina; en cada una el borde de
  arriba queda 0,003 dentro del borde de abajo de la de encima, sin tocarse (paso 0,004).
- **Abombado**: cada placa sube 0,004 en su centro sobre su superficie guía (seno en `a` y en el alto), como el
  `bulge` de las placas de la armadura modular.
- **Método**: rejilla en (β, a) o en (t, a) sobre su superficie guía, 9 divisiones en `a` y 6 en el alto; grosor
  0,0028 hacia fuera con canto (`grid_slab`).
- **Medidas que salen**: placa de la fila 1, 0,094 × 0,048; de la fila 4, 0,073 × 0,039.
- **Cara de dentro**: sí (se ve desde abajo, detalle 9). La parte de cada placa que queda tapada por la de encima
  también se hace: se ve al mover el brazo.

### 4.6 Marcos de las placas (parte 10)

- En cada placa de las filas, tira de 0,007 × 0,0015 por los cuatro bordes, a 0,002 hacia dentro del canto, esquinas
  redondeadas con radio 0,006. Solo en la parte visible (el tramo del borde de arriba que queda bajo la placa de encima
  no lleva tira).
- **Método**: tira fina barrida sobre la cara de fuera de la placa.
- **Remaches**: 6 por placa: 4 en las esquinas del marco y 2 en el centro de los bordes largos (el de arriba solo si
  se ve; si queda tapado, se baja al centro de la placa, 0,010 bajo el solape).

### 4.7 Triángulos (parte 11)

- Un triángulo en relieve en el centro de cada placa de las filas, con la punta hacia abajo (hacia el codo): lado
  0,022 (fila 1) a 0,018 (fila 4), alto 0,0008 sobre la placa, cantos en bisel de 0,0015.
- **Método**: parche con grosor sobre la placa, con el borde ajustado a su contorno (`patch`).

### 4.8 Aletas (partes 3, 4 y 5)

- **Forma**: lámina vertical junto al cuello, como una vela de punta redondeada, que se abre hacia fuera arriba y
  termina enrollada hacia fuera (perfil de la gola y detalle 8).
- **Base**: la curva de la gola en |x| = 0,100, de z = −0,035 a z = +0,065 (largo 0,100), sobre la cara de fuera de
  la gola (y = 1,411 en el centro).
- **Alto**: perfil h(w) = 0,074 · (1 − w²)^0,6, con w de −1 (detrás) a +1 (delante); la punta en z = +0,015,
  y = 1,485.
- **Inclinación**: sube vertical hasta media altura y se abre 12° hacia fuera (lejos del cuello) en la mitad de arriba;
  los últimos 0,015 se enrollan hacia fuera con radio 0,010 (90°). Punta a |x| = 0,118.
- **Método**: barrido del perfil (recta + arco) a lo largo de la base, con la altura de cada sección dada por h(w);
  rejilla de 14 divisiones a lo largo y 10 a lo alto; grosor 0,0028 con canto.
- **Borde** (parte 4): tubo de radio 0,003 barrido por el borde de arriba (de la base delantera a la trasera), zona
  ribete.
- **Forro** (parte 5): placa de 0,0015 sobre la cara de dentro (la que mira al cuello), a 0,004 del borde, zona cuero.
- **Huecos**: cara de dentro a ≥ 0,033 de la piel del cuello; punta a 0,037 del lóbulo de la oreja; a 0,015 del borde
  de la copa (para que la copa suba con el hombro sin tocar la aleta).
- **Cara de dentro**: se ve, y es el forro.

### 4.9 Remaches (parte 12)

- Cúpula de radio 0,0035 y alto 0,002 (detalle 1), de 8 lados y 3 anillos (`rivet` de las botas medievales), apoyada
  sobre la superficie de su placa o tira.
- Reparto: 12 por copa (4.4), 6 por placa de las filas (4.6), y en el bajo de la gola, a 0,010 por dentro del cordón,
  cada 0,035: 9 delante y 10 detrás.
- Total: 2 × 12 + 40 × 6 + 19 = **283**.

## 5. Zonas de color

| Zona | Combinación `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| acero | (0,0,0) | gola, aletas, copas, placas, triángulos | `#8E9399` |
| ribete | r | cordón de la gola, borde de las aletas, marcos de copas y placas | `#AEB2B7` |
| remaches | g | remaches | `#C8CBCF` |
| cuero | b | forro de las aletas | `#5C3D27` |

La lámina trae una sola variante (acero gris con forro marrón); no hay tabla de variantes. Color de la pieza en el
`pack.json` (el que pinta hoy el shader): `[0.56, 0.58, 0.60]`.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**: 100 % de un hueso por vértice, el de su parte (tabla del apartado 3). Marcos, triángulos y remaches toman
  el hueso de la placa en la que van. Lado derecho: los `Right*` equivalentes.
- **Formas** (mapa del cuerpo, `guia_assets_con_mapa.md`): cada vértice cuelga de las 8 anclas más cercanas de la piel
  **de su zona** (como los guanteletes medievales con su máscara):
  - Gola y aletas: piel de `Chest`, `UpperChest`, `Neck` (bajo y = 1,450) y los dos `Shoulder`.
  - Copa y fila 1: piel de `LeftShoulder` y de `LeftUpperArm` con t < 0,25.
  - Filas 2 a 4: piel de `LeftUpperArm`.
  - Marcos, triángulos y remaches: las anclas promediadas de la placa en la que van (se mueven en bloque con ella;
    como `rigid=True` de los guanteletes), para que no se separen de la placa.
  - Mínimo de movimiento 0,002 (lo que se mueve menos queda quieto), como el acero de la armadura modular.
- **Presupuesto orientativo** (los dos lados):

| Parte | Vértices | Triángulos |
| --- | --- | --- |
| Gola con arista | 2 200 | 4 000 |
| Cordón de la gola | 3 400 | 6 900 |
| Aletas, borde y forro | 1 900 | 3 400 |
| Copas | 4 000 | 7 600 |
| Marcos de las copas | 600 | 1 100 |
| Placas de las filas (40) | 6 400 | 12 000 |
| Marcos de las placas | 8 000 | 13 000 |
| Triángulos | 1 600 | 2 800 |
| Remaches (283) | 7 100 | 10 200 |
| **Total** | **35 200** | **61 000** |

Superficies lisas con rejilla gruesa (las placas no necesitan más de 9 × 6); el detalle va en cordón, marcos y
remaches. Lo tapado sin remedio (gola bajo la copa, más de 0,020 dentro) se quita.

## 7. Fases de trabajo

1. **Medir el cuerpo**: J, codo, eje `u`, `Neck`, `LeftShoulder`, la piel del brazo (`ρ` por t y a), la distancia de J
   a la piel por dirección (β, a), la línea del hombro y la piel del cuello y del tronco alto. Lado izquierdo; el
   derecho por espejo.
2. **Gola**: chapa hinchada y alisada (4.1), su contorno cortado por la línea y la arista central.
3. **Copas**: superficie con la esfera de deslizamiento y la bajada hacia el cuello (4.3).
4. **Filas**: las 4 filas de 5 placas con sus superficies guía, solapes, campana y abombado (4.5).
5. **Aletas**: barrido, borde y forro (4.8).
6. **Detalles**: cordón con muescas de la gola, marcos de copas y placas, triángulos y remaches (4.2, 4.4, 4.6, 4.7,
   4.9).
7. **Zonas**: `COLOR_0` de cada parte según el apartado 5.
8. **Pesos y formas**: hueso de cada parte y anclas de su zona de piel (apartado 6); mapa con `write_map`.
9. **Pack**: `armadura_hombro.glb`, su `.glb.import`, `armadura_hombro.mapa` y la ficha del `pack.json` (ranura
   `accesorio`, `cubre: []`); fila de créditos y tamaño en `CLAUDE_MAX_BYTES`.

## 8. Notas para resolver dudas

- La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.
- **No se modela**: golpes y textura del metal, brillos y reflejos, la sombra oscura de dentro (detalle 6), el fondo,
  las líneas de alambre y el despiece (las piezas van montadas).
- **Tamaño**: la lámina muestra hombreras muy grandes; además, el aire pedido para una manga abullonada (`ρ` ≥ 0,100)
  y la esfera de deslizamiento las hacen anchas (0,69 de punta a punta, frente a 0,40 de hombros del cuerpo). Si se
  quieren más pequeñas, hay que renunciar a parte del aire para la manga: lo decide el usuario.
- **Deslizamiento**: la esfera de R = 0,140 deja 0,072 de aire sobre lo alto del hombro; no es para ropa, es lo que
  permite que la fila 2 entre bajo la copa al subir el brazo hasta la pose T sin chocar.
- **Límites del movimiento**: más allá del rango del apartado 1 (brazo por encima de la pose T, o pegado al cuerpo más
  de 20° bajo la pose A) se abre una rendija entre la fila 1 y la 2 o el borde de las filas 3 y 4 roza pecho o
  espalda. Al encoger mucho los hombros la piel del trapecio (con `Shoulder`) puede llegar a la gola (con
  `UpperChest`), y al inclinar la cabeza de lado más de 20° la oreja puede llegar a la punta de la aleta.
- **Ranura**: va en `accesorio`, como los guanteletes. Si el núcleo solo deja una pieza por ranura, no se podrá llevar
  a la vez que otro accesorio (guanteletes, falda plisada…); es un asunto del núcleo, no de esta pieza.
- **Deducido o ambiguo**:
  - El número de placas por fila (5) y que las columnas vayan alineadas sale del despiece y de las vistas de lado; el
    orden de solape entre placas vecinas (la central encima) no se distingue en la lámina.
  - Que las aletas sean parte de la gola (y no de la copa) sale del perfil de la gola de la fila 3, donde salen juntas.
  - El forro de cuero solo se ve en las aletas; el resto de las caras de dentro es acero (lo oscuro es sombra).
  - El cordón con muescas (detalle 2) se pone en el cuello y en el bajo de la gola; en las placas se ve un marco plano.
  - La altura de las aletas se bajó un poco respecto a la lámina (punta en y = 1,485) para no tocar las orejas.
  - No hay logotipos ni marcas en la lámina.
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes de
  decidir. Las decisiones técnicas puede tomarlas libremente.
