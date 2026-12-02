# Plano de modelado — Medias de danza altas de canalé con estribo

> Par de medias negras de punto de canalé que suben hasta medio muslo, con puño de canalé fino arriba y **estribo**
> abajo: talón al aire (abertura ovalada) y una tira bajo el arco del pie; los dedos y la planta delantera, fuera.
> Sale de `planos/medias danza.png`. Parientes: las medias de `claude_bodysuits/generar_traje_plumas.py` (tela a 1,2 mm
> de la piel, por debajo de los maillots), las rodajas y el eje de la pierna de
> `claude_botas_medievales/generar_botas.py`, el caparazón medido por rodajas de
> `claude_brazos_roboticos/` y `herramientas/mapa.py` (mapa del cuerpo). No es calzado (no tiene suela ni forma propia):
> la regla de la horma no aplica; la tela va pegada a la piel. Se siguen las fases del apartado 7 en orden. La revisión
> visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código el par de medias en **una sola pieza** con dos zonas de color, que sigue a la piel con mapa del
cuerpo, con **24 000 vértices como máximo**.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_medias_danza/generar_medias_danza.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_medias_danza/` (`medias_danza.glb`, `.glb.import`, `.mapa`, `pack.json`) |
| Pieza | id `medias_danza`, nombre «Medias de danza con estribo» |
| Ranura | `accesorio`, sin `cubre` (conviven con leotardos, maillots, shorts y calzado) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`, con `.mapa` |
| Licencia | `CC0-1.0`, autor «GameMolde» |

Método de cada parte:

| Parte | Método | De dónde |
| --- | --- | --- |
| Caña y pie con estribo | Superficie paramétrica en rejilla (ángulo φ, largo s) alrededor de un eje que baja por la pierna y se curva hacia el pie; radio medido con rayos sobre la piel + holgura; una cara | eje y rodajas de `generar_botas.py`; rayos de `horma.cast` |
| Canalé | Desplazamiento de la rejilla hacia fuera por columnas | nuevo |
| Abertura del talón | Recorte de la rejilla por un contorno elíptico, borde ajustado al contorno | `tr.clip` |
| Puño | Rejilla (φ, s) con grosor, canto enrollado y cara de dentro corta | cuello de `traje_futurista` |
| Cantos del estribo | Cordón barrido sobre el borde de la tela | `ribbon` de `vestido_mangas_2` |

## 1. Ejes, puntos del cuerpo y medidas generales

Metros; Y arriba; el personaje mira a +Z; +X es su izquierda. Todo lo que sigue es de la media izquierda; la derecha se
refleja en x. Alturas desde el suelo (planta del pie en y = 0). Cuerpo medido: 1,659 de alto.

| Punto medido en `cuerpo.glb` | Valor |
| --- | --- |
| Entrepierna (punto más bajo, x = 0) | y = 0,771 |
| Articulación de cadera (`LeftUpperLeg`) | (0,101; 0,866; 0,005) |
| Rodilla (`LeftLowerLeg`) | (0,143; 0,474; 0,037) |
| Tobillo (`LeftFoot`) | (0,181; 0,069; 0,022) |
| Dedos (`LeftToes`) | (0,186; 0,009; 0,139) |
| Pie: talón / punta (z) | −0,027 / 0,205 |
| Sección del pie en z = 0,090 | y de 0 a 0,062; x de 0,153 a 0,226 |

Ángulo φ alrededor del eje de la pierna: 0° delante (+z), 90° fuera (+x), 180° detrás, 270° dentro (hacia la otra
pierna).

Rodajas de la pierna (centro y medio ancho de la piel en x y en z; perímetro de la piel):

| y | cx | cz | hx | hz | Perímetro |
| --- | --- | --- | --- | --- | --- |
| 0,74 | 0,102 | 0,040 | 0,085 | 0,085 | 0,531 |
| 0,70 | 0,108 | 0,044 | 0,081 | 0,082 | 0,512 |
| 0,65 | 0,114 | 0,045 | 0,074 | 0,078 | 0,480 |
| 0,60 | 0,119 | 0,044 | 0,066 | 0,071 | 0,436 |
| 0,55 | 0,126 | 0,043 | 0,059 | 0,063 | 0,382 |
| 0,49 | 0,136 | 0,039 | 0,054 | 0,057 | 0,344 |
| 0,43 | 0,153 | 0,016 | 0,053 | 0,055 | 0,336 |
| 0,35 | 0,164 | 0,007 | 0,057 | 0,057 | 0,352 |
| 0,30 | 0,167 | 0,007 | 0,053 | 0,053 | 0,333 |
| 0,25 | 0,172 | 0,009 | 0,046 | 0,048 | 0,293 |
| 0,20 | 0,178 | 0,011 | 0,037 | 0,042 | 0,248 |
| 0,14 | 0,184 | 0,014 | 0,027 | 0,037 | 0,202 |
| 0,12 | 0,185 | 0,017 | 0,025 | 0,037 | 0,197 |
| 0,10 | 0,185 | 0,020 | 0,025 | 0,040 | 0,204 |

**Escala de la lámina**: vista de frente de la fila 1, la media mide 615 px del canto de arriba al suelo; la rodilla
cae al 43 % de ese largo. Con el cuerpo real (rodilla en y = 0,474, estribo en y = 0) el largo es de 0,73 a 0,75.

| Medida general | Valor |
| --- | --- |
| Canto de arriba: φ = 0 / 90 / 180 / 270 | y = 0,725 / 0,740 / 0,735 / 0,715 |
| Canto de arriba, distancia a la entrepierna por dentro | 0,056 |
| Puño: alto | 0,035 |
| Abertura del talón: alto en la espalda del talón / largo en la planta | de y = 0 a 0,090 / de z = −0,047 a 0,037 |
| Estribo (tira bajo el arco): de z = 0,037 a 0,090 | 0,053 de ancho |
| Canto delantero (fin de la media sobre el empeine) | plano z = 0,090 |
| Canalé de la caña: costillas por vuelta | 40 (paso 0,013 en el muslo, 0,005 en el tobillo) |
| Canalé del puño: costillas por vuelta | 80 |

| Zona | Holgura a lo de debajo |
| --- | --- |
| Tela de la caña y del pie (valle del canalé) | 0,0012 a la piel |
| Cresta del canalé | 0,0020 a la piel (0,0008 sobre el valle) |
| Puño, cara de dentro | 0,0010 a la piel; grosor 0,0025 |
| Tira del estribo bajo el arco | 0,0012 bajo la planta (queda en y = −0,0012 a −0,0020) |

## 2. Lectura de la referencia

| Panel | Sirve para |
| --- | --- |
| Fila 1, vista 1 (par de frente) | Silueta, alto del puño, canalé recto, canto de arriba casi horizontal |
| Fila 1, vistas 2 y 3 (perfil y tres cuartos) | Inclinación del canto de arriba (más alto fuera y detrás), forma de la rodilla, abertura del talón y estribo |
| Fila 1, vista 4 (detrás) | Abertura del talón vista de espaldas: ocupa todo el ancho del talón |
| Fila 1, detalle 1 | Puño: canalé fino y canto enrollado |
| Fila 1, detalle 2 | Canalé de la caña |
| Fila 1, detalle 3 | Estribo puesto: talón al aire, tira bajo el arco, canto limpio |
| Fila 2, despiece | Contorno plano: boca ancha, caña que se estrecha, estribo en U |
| Fila 2, detalles 1 a 3 | Canalé, elasticidad y grosor del punto |
| Fila 3, dibujos técnicos | Las mismas vistas en línea; cotas sin números (largo, boca, estribo) |
| Fila 3, muestras | Variantes de color: negro y gris claro |

Estilo: punto de canalé elástico, mate, liso, sin costuras a la vista ni adornos.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona | Sigue a |
| --- | --- | --- | --- | --- |
| 1 | caña (2) | Tubo de canalé de bajo el puño al tobillo | tela | piel de la pierna |
| 2 | pie con estribo (2) | Continuación del tubo sobre el empeine y bajo el arco, con el talón abierto | tela | piel del pie |
| 3 | puño (2) | Banda de canalé fino en la boca, con canto enrollado y vuelta interior | puño | piel del muslo |
| 4 | cantos del estribo (2) | Cordón del borde de la abertura del talón y del canto delantero | tela | piel del pie |

## 4. Especificación de cada parte

### 4.1 Eje de la media

Curva suave (centro de cada rodaja del apartado 1) de y = 0,74 a y = 0,105, con los centros (cx, cz) de la tabla; en
y = 0,105 pasa a un cuarto de círculo de radio 0,070 con centro en (0,186; 0,105; 0,090) que gira de «hacia abajo» a
«hacia +z» y acaba en (0,186; 0,035; 0,090). El centro de la curva queda por encima del empeine (y = 0,062 en
z = 0,090), así ningún rayo se cruza con otro. Parámetro s: 0 en el canto de arriba, longitud de arco a lo largo del
eje.

### 4.2 Caña y pie con estribo (tela)

- **Rejilla**: 160 columnas en φ (4 por costilla) × 64 filas en s. Filas cada 0,012 en tramos rectos, cada 0,006 en la
  rodilla (y = 0,42 a 0,53) y en la curva del eje.
- **Radio**: rayo perpendicular al eje en cada (φ, s); radio = distancia a la piel + 0,0012. Se suaviza a lo largo de
  φ (ventana de 3 columnas) para que la tela no marque los huecos de la corva ni de los tendones del tobillo.
- **Canalé**: cada columna sube sobre el valle 0,0008 · c(φ), con c = 1 en las dos columnas de cresta y 0 en las dos
  de valle, en escalón suavizado (perfil trapecio). 40 costillas por vuelta, constante: se ensanchan en el muslo y se
  estrechan en el tobillo, como el punto estirado. En la curva del eje las costillas siguen las columnas y pasan sobre
  el empeine.
- **Arriba**: la rejilla empieza bajo el puño (canto de arriba de la tabla del apartado 1 menos 0,035, interpolado en φ
  con curva suave) y pisa el puño 0,004.
- **Abajo, canto delantero**: la última fila es el plano z = 0,090; la media acaba ahí sobre el empeine, los lados y la
  planta. Los dedos y la planta delantera quedan fuera.
- **Abertura del talón**: se quita la tela cuyos puntos (y, z) caen dentro de la elipse de centro (y = 0,030;
  z = −0,005), medio eje 0,042 en z y 0,060 en y, en todo el ancho del talón (cualquier x). Queda la tira del estribo
  bajo el arco, de z = 0,037 a 0,090, y el borde de la abertura sube por la espalda del talón hasta y = 0,090. El borde
  se ajusta al contorno de la elipse (`tr.clip`), sin dientes.
- **Cara de dentro**: no se ve puesta (la tela va a 1,2 mm de la piel); no se hace.

### 4.3 Puño (puño)

Banda cerrada en rejilla de 160 columnas × 6 filas, de s = 0 a 0,035 (alto 0,035), sobre la piel + 0,0010 por dentro
y con 0,0025 de grosor.

- **Canalé fino**: 80 costillas por vuelta, una columna de cresta y una de valle, 0,0005 de relieve.
- **Canto de arriba enrollado**: media vuelta de radio 0,00125 (3 filas) que une la cara de fuera con la de dentro.
- **Cara de dentro**: solo 0,012 bajo el canto (se ve por la boca); el resto no se ve y no se hace.
- **Canto de abajo**: la caña pisa el puño 0,004 por fuera; no lleva costura a la vista.

### 4.4 Cantos del estribo (tela)

Cordón de sección semicircular, radio 0,0010, barrido sobre el borde de la tela por toda la vuelta de la abertura del
talón y por el canto delantero (plano z = 0,090). Apoyado sobre la piel + 0,0012, por la cara de fuera.

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| tela | (0,0,0) | 1, 2, 4 | `#1E1E20` |
| puño | r | 3 | `#1E1E20` |

Variantes de la lámina (solo como dato; no se exportan aparte):

| Zona | Negro | Gris |
| --- | --- | --- |
| tela | `#1E1E20` | `#C2C0CA` |
| puño | `#1E1E20` | `#C2C0CA` |

## 6. Seguir al cuerpo y presupuesto

- **Pesos**: de la piel más cercana de su lado (máscara: `LeftUpperLeg`, `LeftLowerLeg`, `LeftFoot`, `LeftToes`; la
  derecha con los suyos), 4 influencias que suman 1. Sin partes rígidas.
- **Formas**: mapa del cuerpo con `sud.nearest_skin(puntos, 8, máscara)`, con su altura sobre la piel (la del canalé
  incluida) y `mapa.write_map`. El puño, de la piel del muslo bajo él.

| Parte | Vértices | Triángulos |
| --- | --- | --- |
| Caña y pie con estribo (2) | 20 000 | 39 000 |
| Puños (2) | 2 900 | 5 400 |
| Cantos del estribo (2) | 900 | 1 600 |
| **Total** | **23 800 (máximo 24 000)** | **46 000** |

El canalé es desplazamiento de las columnas: no añade vértices. La abertura del talón quita unos 1 400 vértices de la
rejilla (incluidos en la cuenta).

## 7. Fases de trabajo

1. **Medir el cuerpo**: rodajas de la pierna, sección del pie y articulaciones del apartado 1; eje de la media (4.1).
2. **Pieza principal**: caña y pie (4.2), con rayos, holgura y abertura del talón.
3. **Partes secundarias**: puño (4.3).
4. **Detalles**: canalé de la caña y del puño, cantos del estribo (4.4).
5. **Zonas**: marcar `COLOR_0` según el apartado 5.
6. **Pesos y formas**: apartado 6 y `mapa.write_map`.
7. **Pack**: reflejar la media derecha, `.glb`, `.glb.import`, `.mapa`, `pack.json`, créditos, tamaño y fila de
   `plan_assets.md`.

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.**
- **No se modela**: trama del punto, brillo, sombras, maniquí blanco del pie, manos del detalle de elasticidad, fondos
  y marcos. No hay logotipos.
- **Medidas que el cuerpo obliga a ajustar**:
  - Alto: con la proporción de la lámina (rodilla al 43 %) el canto de arriba caería en y = 0,80, por encima de la
    entrepierna (0,771). Se baja a 0,715–0,740 (0,056 bajo la entrepierna por dentro).
  - Tira del estribo: el pie del cuerpo es plano y apoya en y = 0; la tira bajo el arco queda 1,2–2,0 mm bajo el suelo.
- **No se ve**, con la medida más probable:
  - Dedos y planta delantera: el maniquí no tiene dedos; el estribo acaba en z = 0,090 (mitad del pie), como el
    despiece en U.
  - Cara de dentro y costuras: no se ven; sin costura trasera.
  - Número de costillas: en la vista de frente se cuentan unas 20 en media vuelta; se toman 40 por vuelta y el doble
    en el puño (en el detalle 1 el canalé del puño es más fino).
- **Ambiguo en la lámina**:
  - Inclinación del canto de arriba: horizontal en la vista de frente, más alto detrás y fuera en las de perfil. Se
    inclina 0,025 entre dentro y fuera.
  - Ranura: `accesorio` para que las medias convivan con leotardos y maillots (en `ropa_piernas` los quitaría
    `cubre: ["ropa_piernas"]`). Con maillots que bajan al tobillo (traje rosa, mono largo, traje futurista) la tela de
    los dos se cruza.
  - Puño de otro color: en la lámina es del mismo color que la tela; va en su propia zona por si se pinta aparte.
- Ante cualquier decisión visual no cubierta, Claude Code pregunta al usuario antes de decidir. Las decisiones técnicas
  puede tomarlas libremente.
