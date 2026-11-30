# Plano de modelado — Vestido largo negro palabra de honor con mangas campana sueltas

> Vestido largo negro de tela mate: **corpiño palabra de honor** (sin tirantes) con escote corazón y costuras de
> princesa, **falda de tubo hasta el tobillo** abierta con **cuatro aberturas altas** (dos por lado) que dejan un panel
> delante, uno detrás y una **tira estrecha** colgando en cada costado, y **mangas campana sueltas** (sin unir al
> corpiño) que empiezan en un **puño fruncido** en lo alto del brazo y se abren hasta la mano. Sale de la lámina
> `planos/vestido mangas.png` (cinco vistas del conjunto, despiece de corpiño, falda, mangas y tiras, y cinco
> detalles). El asset parecido ya aprobado es el **vestido qipao** (`claude_vestido/generar_vestido.py`): la tela
> envuelve el cuerpo rodaja a rodaja (envolvente convexa sin brazos), cae sin meterse bajo el pecho y los glúteos, se
> recorta sobre la rejilla (ángulo × altura) y las formas del pecho «cuelgan» (formas propias). Las mangas salen del
> **top blanco** (`claude_bodysuits/generar_top_arnes.py`: `ArmAxis`/`axis`, eje del brazo suave con el codo
> redondeado, y el canalé del puño por ángulo) y del **mono largo** (`claude_mono/generar_mono_largo.py`: manga ancha
> que pasa de la mano, radio impuesto tras alisar). Las costuras en relieve y el vivo, de las tiras y tubos del top
> blanco y del bolero. Se siguen las fases del apartado 7 en orden. La revisión visual la hace el usuario en el
> programa.

## 0. Objetivo y entregables

Generar por código un vestido largo negro ceñido, sin tirantes, con aberturas altas y dos mangas campana sueltas, en
**una sola pieza** con cuatro zonas de color, que sigue a la piel con mapa del cuerpo.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_vestido_mangas/generar_vestido_mangas.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_vestido_mangas/` (`vestido_mangas.glb`, `vestido_mangas.glb.import`, `vestido_mangas.mapa`, `pack.json`) |
| Pieza | id `vestido_mangas`, nombre «Vestido negro con mangas campana» |
| Ranura | `ropa_torso`, `cubre: ["ropa_piernas"]` (como el qipao: el vestido llega al tobillo) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`, con `.mapa` (receta de `guia_assets_con_mapa.md`); las formas del pecho, propias (`FORMAS_PROPIAS`, como el qipao) |
| Licencia | `CC0-1.0`, autor «GameMolde»; fila en `CREDITOS.md` y `godot/CREDITOS.txt`; tamaño en `CLAUDE_MAX_BYTES` de `probar_packs.gd` (PROVISIONAL) |

Herramientas que sirven (se importan, no se copian): del qipao, `hull_radius`, `envelope` (con la caída `CAIDA`),
`radius`, `surf`, el cuelgue del pecho (`HANG`, `HOLD`, `BUST`) y su `write_glb` con `mapa.write_map` (si importar
`generar_vestido.py` genera el qipao al cargarse, esas funciones se pasan a un módulo común
`claude_vestido/envolvente.py` que usen los dos); del top blanco, `axis(side)` (`ArmAxis.frame`: `t`, centro y ángulo
alrededor del brazo), `smooth_line` y `torus`; de la sudadera, `sud.nearest_skin`, `sud.joint_pos`, `sud.bone_weight`,
`sud.taubin`, `sud.laplacian`; `claude_armadura_modular/zonas.py` (`split`, `lerp`, `lerp_skin`) para cortar la malla
por la línea de una zona; `herramientas/mapa.py` (`write_map`) y `tr.card(..., mapa=mapa)`.

## 1. Ejes, puntos del cuerpo y medidas generales

- Metros; **Y arriba, el personaje mira a +Z, +X es su izquierda**. Todo es simétrico en x = 0.
- **Acimut `phi`** alrededor del eje vertical del tronco (x = 0, z = `ZC` = 0,03, el del qipao): 0° = delante,
  ±90° = costados, 180° = detrás.
- **`t` del brazo** (convención del top blanco): 0 en `LeftUpperArm` (hombro), 1 en `LeftLowerArm` (codo), 2 en
  `LeftHand` (muñeca); más allá de 2 sigue la dirección del antebrazo. Largos: brazo 0,242, antebrazo 0,238.
  **Ángulo `a` alrededor del brazo**: 0 = fuera y arriba, ±180° = lado del costado, positivo hacia delante.
- El cuerpo base está en **pose A** con las piernas abiertas (los tobillos en x = ±0,18) y el antebrazo hacia delante.

Puntos del cuerpo base (medidos en `cuerpo.glb`; el generador los vuelve a medir, no los copia):

| Punto | Posición (x; y; z) |
| --- | --- |
| Articulación `LeftUpperArm` (hombro) | (0,170; 1,320; 0,019) |
| Articulación `LeftLowerArm` (codo) | (0,331; 1,140; 0,020) |
| Articulación `LeftHand` (muñeca) | (0,453; 1,016; 0,183) |
| Punta del dedo corazón (`LeftMiddleDistal`) | (0,507; 0,917; 0,297) |
| Punta del pecho | (±0,070; 1,209; 0,152) |
| Tronco a la altura de la axila (sin brazos) | y = 1,27: media anchura 0,150; z de −0,064 a 0,128 |
| Bajo del pecho | y = 1,150 |
| Cintura (lo más estrecho) | y = 1,050: media anchura 0,118 |
| `Hips` | (0; 0,874; 0,013) |
| Entrepierna | y = 0,771 |
| `LeftUpperLeg` | (0,101; 0,866; 0,005) |
| `LeftLowerLeg` (rodilla) | (0,143; 0,474; 0,037) |
| `LeftFoot` (tobillo) | (0,181; 0,069; 0,022) |
| Radio de la piel del brazo | t = 0,1: 0,059 (0,077 en el deltoides); t = 0,3: 0,048; t = 0,5–0,9: 0,041 |

Medidas generales:

| Medida | Valor |
| --- | --- |
| Borde de arriba del corpiño | delante en el centro y = 1,240; picos y = 1,285 en phi = ±35°; costado (phi = ±90°) y = 1,240; espalda y = 1,225 de phi = ±115° a 180° |
| Bajo del corpiño (línea de zona) | delante en el centro y = 0,975; costado y = 1,000; espalda en el centro y = 0,985 |
| Arranque de las aberturas (punta redondeada) | y = 0,930 |
| Bajo de la falda (paneles de delante y de detrás) | y = 0,090 |
| Punta de las tiras | y = 0,120 en el canto de fuera; y = 0,165 en el de dentro |
| Panel de delante y de detrás: media anchura en x | 0,085 en y ≤ 0,80; se ensancha hasta cerrar la abertura en y = 0,930 |
| Tira del costado: ancho sobre la superficie | 0,065 arriba (y = 0,80), 0,055 abajo, centrada en phi = ±90° |
| Grosor de la tela | 0,002 |
| Manga: puño fruncido | t = 0,30 a 0,68 (0,092 m de largo) |
| Manga: campana | t = 0,68 a 2,35 (el bajo pasa 0,083 m de la muñeca) |

Holguras (hueco de la cara de dentro a la piel o a la envolvente):

| Zona | Holgura |
| --- | --- |
| Corpiño | 0,004 a la envolvente (`GAP_TORSO` del qipao); salva el hueco entre los pechos (no se mete) |
| Borde de arriba del corpiño | 0,003 a la piel en todo el borde (palabra de honor: se ciñe) |
| Cintura y cadera | 0,004 → 0,006 (transición del qipao entre y = 0,91 y 0,86) |
| Falda bajo la cadera | 0,006 a la envolvente de las dos piernas, con caída (`CAIDA` = 0,25 m por m); por debajo de y = 0,16 cae recta (no se abre sobre el pie) |
| Puño fruncido | 0,010 a la piel del brazo, más 0,003 de relieve de los frunces |
| Campana | radio impuesto desde el eje (tabla del 4.4); ≥ 0,030 a la piel del brazo y de la mano; ≥ 0,020 a la tela del vestido en la pose A |

## 2. Lectura de la referencia

| Panel | Para qué sirve |
| --- | --- |
| Fila 1, vista 1 (frente) | Escote corazón, corpiño ceñido, panel de delante estrecho hasta el suelo, aberturas hasta la cadera, tiras en los costados, mangas campana con puño alto |
| Fila 1, vistas 2 y 4 (tres cuartos) | Las aberturas a cada lado de la tira; la tira cuelga suelta; la campana se abre hacia fuera y abajo |
| Fila 1, vista 3 (perfil) | Falda de tubo ceñida; la tira cuelga del costado de la cadera; largo de la manga |
| Fila 1, vista 5 (espalda) | Borde de arriba recto detrás; panel de detrás igual que el de delante; costura central del corpiño |
| Fila 2, corpiño delante y detrás | Forma del borde de arriba (dos picos y bajada en el centro), bajo en curva, costuras de princesa |
| Fila 2, falda delante y de lado | Panel de delante recto que se ensancha arriba; silueta de tubo de lado |
| Fila 2, mangas | Puño fruncido corto y campana en cono recto con el bajo en curva |
| Fila 2, tiras | Tiras estrechas, rectas, con la punta cortada en diagonal hacia fuera |
| Detalle 1 (escote) | Borde del escote con vivo y bajada en V suave en el centro; costuras verticales |
| Detalle 2 (puño) | Frunces verticales (a lo largo del brazo) y borde de arriba ondulado |
| Detalle 3 (abertura) | Arranque de la abertura redondeado |
| Detalle 4 (bajo de la manga) | Bajo de la campana con grosor; el interior se ve |
| Detalle 5 (tela) | Textura de crepé mate: **no se modela** |

**Estilo**: prenda de tela lisa y mate, líneas limpias, sin adornos; volumen solo en las mangas. Encaja con el estilo
anime del programa sin detalle de tejido.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona de color | Rígida o sigue a la piel |
| --- | --- | --- | --- | --- |
| 1 | corpiño | Del escote corazón al bajo del corpiño, ceñido, con grosor visible solo en el borde de arriba | corpiño | Sigue a la piel |
| 2 | vivo del escote | Cordón fino a lo largo del borde de arriba | corpiño | Sigue a la piel |
| 3 | costuras del corpiño | Dos de princesa delante, dos detrás y una central detrás, en relieve | corpiño | Sigue a la piel |
| 4 | falda | Del bajo del corpiño al bajo, continua con el corpiño (misma malla); paneles de delante y de detrás bajo las aberturas | falda | Sigue a la piel |
| 5 | tiras | Panel estrecho de cada costado, entre dos aberturas, con la punta en diagonal | tiras | Sigue a la piel |
| 6 | puños fruncidos | Banda elástica alrededor de lo alto del brazo, con frunces | mangas | Sigue a la piel |
| 7 | campanas | Cono que nace del puño y se abre hasta pasada la muñeca, con dos caras | mangas | Sigue al brazo (pesos de `LeftUpperArm`/`LeftLowerArm`/`LeftHand` por `t`) |

## 4. Especificación de cada parte

### 4.1 Corpiño y falda (partes 1, 4 y 5): la envolvente

- **Método**: superficie medida sobre el cuerpo, como el qipao: rejilla en ángulo × altura sobre la envolvente
  convexa de cada rodaja del cuerpo **sin brazos, sin cabeza y sin pies** (piel con peso de `LeftFoot`, `LeftToes` y
  sus derechos < 0,3), más la holgura del apartado 1.
  1. Tabla de radios con `envelope` desde y = 0,08 hasta y = 1,30, cada 0,005, con 361 ángulos; suavizada en altura y
     con la caída del qipao (`CAIDA` = 0,25 desde `Y_CAIDA` = 1,30 hacia abajo: bajo el pecho y los glúteos la tela
     no se mete). Por debajo de y = 0,16, cada fila copia la de y = 0,16 (la falda cae recta sobre el tobillo).
  2. Rejilla: 128 columnas en phi (múltiplo de 4: hay columna en 0°, ±90° y 180°); filas cada 0,010 de y = 1,30 a
     y = 0,50 y cada 0,015 de y = 0,50 al bajo (la pantorrilla es lisa).
  3. Borde de arriba: la fila de cada columna se recorta en la altura de la tabla del apartado 1 (interpolada en phi
     con curva suave, sin esquinas: la bajada del centro delante es una V redondeada de radio 0,02). En el borde, la
     tela baja a 0,003 de la piel (mezcla lineal con la envolvente en los 0,015 de debajo del borde).
  4. Aberturas: cuatro, en phi = ±(90° − α) y ±(90° + α), recortadas sobre la rejilla. La media anchura de cada panel
     de delante y de detrás es \|x\| ≤ 0,085 en y ≤ 0,80; la tira ocupa 0,065 (y = 0,80) → 0,055 (bajo) medidos sobre
     la superficie alrededor de phi = ±90°. Entre y = 0,80 y 0,93 cada abertura se cierra en curva suave (los bordes
     se juntan con una punta redonda de radio 0,010 en y = 0,930, como el detalle 3). Las columnas se ajustan al
     contorno de cada borde (la última columna del panel sigue el borde, sin dientes).
  5. Bajo: recto en y = 0,090 en los paneles; en las tiras, la punta en diagonal (0,120 fuera, 0,165 dentro) con la
     esquina de fuera redondeada (radio 0,008).
  6. Grosor: **dos caras y canto** (0,002) en la falda por debajo de y = 0,95 y en las tiras (por las aberturas se ve
     el interior); por encima de y = 0,95 la falda y el corpiño solo tienen la cara de fuera, salvo una **vuelta
     interior de 0,020** bajo el borde de arriba del corpiño (se ve desde arriba).
  7. Línea de zona del corpiño (bajo del corpiño del apartado 1): se corta la malla por esa curva con `zonas.split`
     para que el corpiño y la falda tengan el borde de color nítido. La tira empieza en y = 0,930 (su zona se corta
     por la horizontal que une las dos puntas de sus aberturas).
- **Posición**: centrada en x = 0, eje vertical en z = 0,03.
- **Forma del pecho**: la envolvente salva el hueco entre los pechos (corpiño rígido); con las formas del pecho la tela
  «cuelga» como en el qipao (`HANG`/`HOLD`, formas propias).

### 4.2 Vivo del escote (parte 2)

- **Método**: tubo barrido por el borde de arriba del corpiño (la curva del borde alisada con `smooth_line`), radio
  0,0025, 8 lados, apoyado sobre el borde (su centro 0,0015 por fuera de la cara de fuera). Cerrado en anillo.
- La cara que queda contra la tela no se ve, pero el tubo es cerrado (8 lados): se deja así.

### 4.3 Costuras del corpiño (parte 3)

- **Método**: tiras finas barridas sobre la superficie del corpiño, ancho 0,003, alto 0,0008 sobre la cara de fuera,
  del borde de arriba (bajo el vivo) a la línea del bajo del corpiño.
- Recorrido (x a cada altura, sobre la superficie):
  - Princesa de delante (dos): \|x\| = 0,075 arriba (en el pico), 0,068 en y = 1,15, 0,060 en y = 1,05, 0,058 en el
    bajo.
  - Princesa de detrás (dos): \|x\| = 0,070 arriba, 0,060 en y = 1,05, 0,058 en el bajo.
  - Central de detrás: x = 0, del borde de arriba al bajo del corpiño.

### 4.4 Mangas: puño fruncido y campana (partes 6 y 7)

Dos mangas iguales (izquierda y derecha, simétricas), sueltas: entre el borde del corpiño y el puño se ve la piel del
hombro.

- **Puño fruncido** (parte 6). **Método**: piel del brazo copiada, recortada entre t = 0,30 y t = 0,68 e hinchada 0,010
  por la normal (alisada con `sud.taubin`, bordes quietos), más el relieve de los frunces: 0,003 · (0,5 + 0,5 ·
  cos(18 · a)) por fuera (18 frunces alrededor, a lo largo del brazo, como el canalé del top blanco). El borde de
  arriba se ondula con los frunces (sube 0,004 en cada cresta). Solo cara de fuera, con una vuelta interior de 0,010 en
  el borde de arriba (se ve el hueco). Rejilla: 72 alrededor × 14 a lo largo.
- **Campana** (parte 7). **Método**: barrido de un perfil circular por el **eje suave del brazo** (`axis(side)` del top
  blanco; radio de curvatura en el codo ≥ 0,16, mayor que el radio de la campana allí, para que la tela no se
  cruce), con el radio impuesto por `t` (no se alisa después: alisar la encoge, como en el mono largo):

  | t | Radio desde el eje |
  | --- | --- |
  | 0,68 (unión con el puño) | 0,058 |
  | 1,00 (codo) | 0,075 |
  | 1,50 | 0,100 |
  | 2,00 (muñeca) | 0,125 |
  | 2,35 (bajo) | 0,140 |

  1. Secciones perpendiculares al eje, 64 lados, 32 secciones (más juntas en los 0,05 del bajo).
  2. Ondas suaves del bajo: radio × (1 + 0,06 · cos(6 · a)), con fuerza 0 en t = 1,6 y entera en el bajo (las ondas
     anchas de la vista de frente).
  3. Junto al puño, el radio de la campana se une al del puño fruncido en los primeros 0,015 (la tela sale de debajo
     del puño; el puño tapa la unión).
  4. Bajo perpendicular al eje en t = 2,35, con canto redondeado de 0,002 (detalle 4).
  5. **Dos caras** (0,002 de grosor): el interior se ve por la boca de la campana. La cara de dentro nace en t = 0,72
     (lo de arriba lo tapa el puño).
  6. Lado del costado (a = ±180°): nunca a menos de 0,020 de la tela del vestido en la pose A; si una sección se
     acerca más, se aplasta solo ese lado (como `GLOBE_SIDE` del top blanco).
- La mano asoma por el bajo (las yemas quedan en t ≈ 2,75): así se ve en la imagen.

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| falda | (0, 0, 0) | falda (paneles y parte de arriba hasta el corpiño) | `#151515` |
| mangas | r (1, 0, 0) | puños fruncidos, campanas | `#151515` |
| tiras | g (0, 1, 0) | tiras de los costados | `#151515` |
| corpiño | b (0, 0, 1) | corpiño, vivo del escote, costuras del corpiño | `#151515` |

La imagen trae un único color (negro): no hay tabla de variantes. Las zonas siguen el despiece de la fila 2 (corpiño,
falda, mangas, tiras) para poder darles otro color más adelante; hoy todas tienen el mismo negro.

## 6. Seguir al cuerpo y presupuesto

- **Pesos**:
  - Corpiño, vivo, costuras y falda por encima de la entrepierna: de la piel más cercana (4 influencias, suman 1),
    como el qipao.
  - Falda por debajo de la entrepierna: de la piel de la pierna más cercana; en los paneles de delante y de detrás, la
    franja \|x\| < 0,04 se reparte entre las dos piernas y `Hips` (como el centro de la falda del qipao), para que no
    se rasgue al abrir las piernas.
  - Tiras: de la piel del costado del muslo y de la pierna (lado de fuera).
  - Puño fruncido: de la piel del brazo.
  - Campana: por `t` sobre el eje: `LeftUpperArm` hasta t = 0,85; mezcla lineal con `LeftLowerArm` de 0,85 a 1,15;
    `LeftLowerArm` hasta t = 1,9; mezcla con `LeftHand` hasta 0,3 en el bajo (y los derechos en la otra manga).
- **Formas** (mapa del cuerpo, `sud.nearest_skin(..., 8, máscara)`):
  - Corpiño y falda: anclas en la piel del tronco y de las piernas (máscara sin brazos ni pies), como el qipao.
  - Formas del pecho (`breast`, `cupsize`, `firmness`): **propias**, con el cuelgue del qipao (`FORMAS_PROPIAS`).
  - Puño: anclas en la piel del brazo cercana.
  - Campana: cada sección se ancla al anillo de piel del brazo a la misma `t` (8 anclas alrededor del eje), sin altura:
    se mueve con el largo y el grosor del brazo, sin deformarse.
- **Presupuesto orientativo**:

  | Parte | Vértices | Triángulos |
  | --- | --- | --- |
  | Corpiño (una cara + vuelta) | 4 200 | 8 000 |
  | Vivo del escote | 1 000 | 2 000 |
  | Costuras del corpiño | 600 | 1 000 |
  | Falda (una cara arriba, dos caras bajo y = 0,95) | 9 000 | 17 000 |
  | Tiras (dos caras) | 1 800 | 3 400 |
  | Puños fruncidos (dos) | 2 200 | 4 000 |
  | Campanas (dos, dos caras) | 8 200 | 16 000 |
  | **Total** | **≈ 27 000** | **≈ 51 000** |

  Sin caras ocultas: la falda y el corpiño sin cara de dentro por encima de y = 0,95 (salvo la vuelta del escote), la
  campana sin cara de dentro bajo el puño. La pantorrilla con filas cada 0,015.

## 7. Fases de trabajo

1. **Medir el cuerpo**: puntos del apartado 1 (`sud.joint_pos`, rodajas del tronco y de las piernas), envolvente sin
   brazos, cabeza ni pies, y el eje suave de cada brazo (`axis`).
2. **Pieza principal**: corpiño y falda en una rejilla (4.1): envolvente, borde de arriba, aberturas, bajo y puntas de
   las tiras, grosor donde toca y vuelta del escote.
3. **Partes secundarias**: puños fruncidos y campanas (4.4).
4. **Detalles**: vivo del escote (4.2) y costuras del corpiño (4.3).
5. **Zonas**: cortar la malla por el bajo del corpiño y por el arranque de las tiras (`zonas.split`) y marcar
   `COLOR_0` según el apartado 5.
6. **Pesos y formas**: pesos del apartado 6; mapa con `sud.nearest_skin` y `mapa.write_map`; formas del pecho propias.
7. **Pack**: `vestido_mangas.glb` + `.glb.import` + `.mapa` + `pack.json` (`tr.card(..., mapa=mapa)`), fila en
   `CREDITOS.md` y `godot/CREDITOS.txt`, tamaño en `CLAUDE_MAX_BYTES` (PROVISIONAL) y fila en la tabla de
   `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: la textura de crepé mate (detalle 5), brillos, sombras, el maniquí invisible, fondos, marcos de
  los paneles ni el despiece de la fila 2 (sirve solo para leer las formas). Material mate: para más adelante.
- **Diseño**: es un vestido gótico genérico; no copia a ningún personaje ni marca conocida y no trae logotipos.
- **Deducido porque no se ve**: el interior del vestido (sin forro de otro color); la unión del corpiño con la falda
  (sin costura de cintura visible: misma malla, solo cambia la zona); de dónde cuelgan las tiras (de la cadera, entre
  las aberturas: en la imagen su arranque queda tapado por la manga).
- **Lo que no cabe**: el cuerpo base tiene las piernas abiertas; una falda de tubo hasta el suelo que las envolviera
  enteras abriría el bajo a ±0,23 m sobre los pies. Por eso la falda cae recta por debajo de y = 0,16, el bajo queda
  sobre el tobillo y los paneles de delante y de detrás cuelgan entre las piernas. Las campanas, en la pose A, no
  tocan el vestido; al bajar los brazos en una animación chocarán con la falda (hoy son rígidas al brazo; la física de
  la tela, para más adelante).
- **Ambiguo y decidido aquí**: las tiras son los paneles del costado de la falda (no lazos aparte); el puño fruncido
  va a 7–16 cm del hombro, dejando el hombro al aire (en la imagen el maniquí no tiene brazos); el largo de la manga
  se mide sobre el brazo y no colgando como en el maniquí.
- **Decidido por defecto (a revisar por el usuario)**:
  - Bajo de la falda en y = 0,090 (sobre el tobillo), no hasta el suelo.
  - Aberturas hasta y = 0,930 (cadera alta, 16 cm sobre la entrepierna), como la imagen.
  - Panel de delante y de detrás de 0,17 m de ancho; tiras de 0,065 → 0,055 m.
  - Campana hasta t = 2,35 (8 cm pasada la muñeca; la mano asoma), radio 0,140 en el bajo, con 6 ondas suaves.
  - 18 frunces en el puño.
  - Vivo en el borde del escote y cinco costuras en relieve en el corpiño (ninguna en la falda).
  - Cuatro zonas (corpiño, falda, mangas, tiras) todas en `#151515`.
  - Una sola pieza (no modular), aunque las mangas sean sueltas; si se quieren poner por separado, iría en un pack
    con dos piezas (vestido y mangas).
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes
  de decidir. Las decisiones técnicas puede tomarlas libremente.
