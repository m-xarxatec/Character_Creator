# Plano de modelado — Short de cuero negro de talle alto con fruncido y ligas al muslo

> Short corto y ceñido de cuero sintético negro: **pretina ancha** de talle alto con el canto de abajo en **V**
> delante, **fruncido** vertical en el centro de delante, espalda lisa con costura central, bajo con dobladillo y, en
> cada pierna, un **tirante** que baja del bajo a una **liga** al muslo con **anilla** de metal. Sale de
> `planos/short cuero.png`. Parientes: `claude_shorts/generar_shorts_deportivos.py` (corte del bajo por ángulo del
> muslo, ranura `ropa_piernas`), `claude_bodysuits/cortes.py` (piel recortada y separada) y
> `claude_traje_top/` (costuras, pespuntes, arrugas por desplazamiento, piezas rígidas con la piel de su punto).
> Se siguen las fases del apartado 7 en orden. La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

Generar por código el short con sus ligas en **una sola pieza** con cinco zonas de color, que sigue a la piel con mapa
del cuerpo, con **18 000 vértices como máximo**.

| Dato | Valor |
| --- | --- |
| Generador | `assets_3d_codex/claude_short_cuero/generar_short_cuero.py` (`~/.venvs/gamemolde_assets/bin/python`) |
| Pack | `godot/packs/claude_short_cuero/` (`short_cuero.glb`, `.glb.import`, `.mapa`, `pack.json`) |
| Pieza | id `short_cuero`, nombre «Short de cuero con ligas» |
| Ranura | `ropa_piernas`, `cubre: []` (como los shorts deportivos) |
| Seguir al cuerpo | `sigue_al_cuerpo: true`, con `.mapa` |
| Licencia | `CC0-1.0`, autor «GameMolde» |

| Parte | Método | De dónde |
| --- | --- | --- |
| Tela del short | Piel recortada por la cintura y el bajo, separada, una cara; tensa en el surco | `cut_skin`, `sheet` de `claude_bodysuits/cortes.py`; `hem_y`, `leg_theta` de `generar_shorts_deportivos.py` |
| Fruncido | Desplazamiento de la tela por crestas barridas, con la rejilla refinada en su zona | arrugas de `claude_traje_top`; `refine_near` de `cortes.py` |
| Pretina | Piel recortada entre dos curvas por ángulo, separada más que la tela, con escalón y canto redondo | cinturilla de `generar_shorts_deportivos.py` (`shell`, `offset`) |
| Cara de dentro | Franja de segunda cara en la boca de la pretina y en el bajo | `edge_sheet` de `vestido_mangas_2` |
| Dobladillo, costuras, pespuntes | Tiras finas barridas sobre la tela | ribetes y costuras de `claude_traje_top` |
| Ligas y tirantes | Tiras planas con grosor barridas sobre la piel del muslo | correas de `generar_botas_futuristas.py`; tiras de `generar_bodysuit_arnes.py` |
| Anillas | Tubos cerrados (barrido circular de sección redonda) | `ring_tube` de `generar_shorts_deportivos.py` |

## 1. Ejes, puntos del cuerpo y medidas generales

Metros; Y arriba; el personaje mira a +Z; +X es su izquierda. Todo se da para el lado izquierdo (+X); el derecho es su
reflejo en x. Alturas desde el suelo.

- **φ (tronco)**: ángulo alrededor del eje x = 0 con z por la tabla `AXIS_Z` de los shorts deportivos (z = 0,020 en
  y = 0,90; 0,045 en y = 0,97 y arriba); 0° delante, 90° costado izquierdo, 180° detrás.
- **θ (muslo)**: ángulo alrededor del centro de la rodaja del muslo a esa altura (tabla de abajo); 0° delante, 90° por
  fuera (+X), 180° detrás, 270° por dentro.

Cada punto (φ, y) o (θ, y) se proyecta sobre la piel y se separa su holgura.

| Punto medido en `cuerpo.glb` | Valor |
| --- | --- |
| Entrepierna (x = 0) | y = 0,780, z = 0,010 |
| Pliegue del glúteo en el centro | y = 0,800 (z = −0,030) |
| Media anchura del tronco, y = 1,03 / 1,00 / 0,98 / 0,94 / 0,90 / 0,86 / 0,82 / 0,80 | 0,129 / 0,135 / 0,141 / 0,148 / 0,155 / 0,165 / 0,175 / 0,179 |
| Centro delante, z en y = 1,03 / 0,98 / 0,94 / 0,90 / 0,86 / 0,82 | 0,133 / 0,138 / 0,134 / 0,128 / 0,121 / 0,106 |
| Centro detrás, z en y = 1,03 / 0,98 / 0,94 / 0,90 / 0,86 / 0,82 | −0,038 / −0,049 / −0,066 / −0,078 / −0,079 / −0,063 |
| Contorno del tronco, y = 1,03 / 0,98 / 0,90 / 0,84 | 0,707 / 0,762 / 0,879 / 0,965 |
| Muslo, centro (x; z) y semiejes (x; z) en y = 0,75 | (0,101; 0,038), (0,085; 0,085); contorno 0,535 |
| Muslo en y = 0,72 | (0,105; 0,043), (0,083; 0,083); contorno 0,522 |
| Muslo en y = 0,685 | (0,1095; 0,045), (0,0795; 0,0815); contorno 0,504 |

**Escala de la lámina** (fila 1, panel 1, de delante): canto de arriba de la pretina en px 68 → y 1,030; entrepierna
en px 340 → y 0,776; 0,00094 m/px a lo alto y a lo ancho.

| Medida general | Valor |
| --- | --- |
| Alto en el costado, de la pretina al bajo | 0,286 (y = 1,030 a 0,744) |
| Alto delante en el centro, de la pretina a la entrepierna | 0,244 (y = 1,022 a 0,778) |
| Pretina: ancho en el costado / en la punta de la V | 0,047 / 0,087 |
| Fruncido: alto × ancho máximo | 0,130 × 0,090 (y = 0,935 a 0,805) |
| Liga: alto de la banda / contorno | 0,013 / 0,518 |
| Tirante: largo visible (bajo a liga) | 0,052 |
| Anilla grande: diámetro exterior / sección | 0,022 / 0,0035 |
| Anilla pequeña: diámetro exterior / sección | 0,011 / 0,0022 |

| Zona | Holgura a lo de debajo |
| --- | --- |
| Tela a la piel | 0,0025; 0,0030 en los 0,010 del bajo |
| Tela entre los glúteos | puente: la costura central queda 0,006 por debajo de la recta entre los dos glúteos, nunca dentro del surco |
| Tela en la ingle y la entrepierna | 0,0025, alisada (sin marcar pliegues) |
| Fruncido a la piel | 0,0040 de base + crestas (4.3) |
| Pretina a la piel | 0,0040 (escalón de 0,0015 sobre la tela en su canto de abajo) |
| Dobladillo sobre la tela | 0,0015 |
| Costuras / pespuntes sobre la superficie | 0,0007 / 0,0005 |
| Liga a la piel del muslo | 0,0015 |
| Tirante a la piel | 0,0065 en el bajo (sobre tela y dobladillo) a 0,0035 sobre la liga |
| Anillas | centro de la sección a 0,0045 de la piel |

## 2. Lectura de la referencia

| Panel | Para qué sirve |
| --- | --- |
| Fila 1, 1 (delante) | Contorno, pretina en V, fruncido, bajo, tirantes en el costado, ligas, anilla grande delante y pequeña en el costado |
| Fila 1, 2 (tres cuartos delante) | Volumen del fruncido, costado, unión tirante-liga |
| Fila 1, 3 (lado) | Costura del costado, perfil del glúteo, tirante con lengüeta sobre el bajo |
| Fila 1, 4 (detrás) | Pretina de la espalda, costura central, bajo bajo el glúteo, anillas pequeñas en el costado |
| Fila 2, 1 y 2 | Delante y detrás sin ligas |
| Fila 2, detalle fruncido | Número y forma de los pliegues y canal central |
| Fila 2, detalle pretina | Costura y pespunte del canto de abajo de la pretina |
| Fila 2, detalle liga | Lengüeta del tirante, tirante, liga y anilla |
| Fila 2, muestra y fila 3, círculo | Tela: cuero sintético con grano fino y brillo |
| Fila 3, 1 a 3 | Delante, detrás y lado sin ligas a otra escala |
| Fila 3, 4 y 5 | Tirante suelto (0,011 × 0,052) y liga suelta con su anilla |

Estilo: prenda lisa, ceñida, tono sobre tono en negro, cantos redondeados; metal plateado envejecido solo en las anillas.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona | Sigue a |
| --- | --- | --- | --- | --- |
| 1 | tela | short completo de la pretina al bajo, con la entrepierna | (0,0,0) | piel |
| 2 | fruncido | pliegues en relieve a los dos lados de la costura central de delante | (0,0,0) | piel |
| 3 | pretina | banda ancha alrededor de la cintura, en V delante | r | piel |
| 4 | dobladillos (2) | canto redondeado del bajo de cada pierna | r | piel |
| 5 | cara de dentro | franja interior en la boca de la pretina y en el bajo | zona de su canto | piel |
| 6 | costuras | centro delante, centro detrás, costados, entrepierna, pretina (costados y centro detrás) | r+g | piel |
| 7 | pespuntes | bajo la pretina, sobre el dobladillo, cantos de la liga y lengüeta | r+g | piel |
| 8 | ligas (2) | banda alrededor del muslo, abierta delante en la anilla grande | g | piel |
| 9 | tirantes (2) | tira plana del bajo a la liga, en el costado | g | piel |
| 10 | lengüetas (2) | remate rectangular del tirante cosido sobre el bajo | g | piel |
| 11 | anillas grandes (2) | aro delante de la liga, une sus dos extremos | b | rígida, con la piel de su punto |
| 12 | anillas pequeñas (2) | aro en el costado de la liga donde acaba el tirante | b | rígida, con la piel de su punto |

## 4. Especificación de cada parte

### 4.1 Tela
Piel del tronco y de los muslos recortada por la cintura (canto de abajo de la pretina, 4.2) y por el bajo, una cara,
separada con las holguras del apartado 1. Grosor visible solo en el bajo: 0,002 (lo da el dobladillo). Entre los
glúteos y en la entrepierna la tela no sigue los pliegues: superficie alisada que hace puente.

**Bajo** (por θ alrededor del muslo; enlace suave, sin picos):

| θ | 0° | 45° | 90° | 135° | 180° | 225° | 270° | 315° |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| y | 0,756 | 0,749 | 0,744 | 0,747 | 0,752 | 0,763 | 0,772 | 0,765 |

Por dentro, el bajo de cada pierna se une al de la otra por la entrepierna: tira continua de tela de 0,040 de ancho
(|x| ≤ 0,020) en y = 0,776 a 0,780.

### 4.2 Pretina
Banda de la piel del tronco entre dos curvas por φ, a 0,0040 de la piel, con canto de arriba redondeado (radio 0,002)
y canto de abajo en escalón redondeado de 0,0015 sobre la tela. Simétrica en x.

| φ | 0° | 15° | 30° | 45° | 60° | 90° | 120° | 150° | 165° | 180° |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| y canto de arriba | 1,022 | 1,023 | 1,025 | 1,027 | 1,029 | 1,030 | 1,030 | 1,028 | 1,027 | 1,026 |
| y canto de abajo | 0,935 | 0,950 | 0,963 | 0,972 | 0,978 | 0,983 | 0,982 | 0,979 | 0,976 | 0,972 |

La punta de la V (φ = 0°) se redondea con radio 0,006. Costuras de la pretina: vertical en φ = 95° (de canto a canto)
y en φ = 180°, que sigue a la costura central de detrás.

### 4.3 Fruncido
Zona de delante bajo la punta de la V, de y = 0,935 a 0,805, a los dos lados de la costura central. La rejilla de la
tela se refina ahí a 0,003 entre vértices.

**Contorno de la zona** (media anchura):

| y | 0,935 | 0,920 | 0,900 | 0,880 | 0,860 | 0,840 | 0,820 | 0,805 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| |x| | 0,008 | 0,026 | 0,038 | 0,045 | 0,045 | 0,040 | 0,030 | 0,018 |

- **Base**: la zona entera sube a 0,0040 de la piel y vuelve a 0,0025 en una franja de 0,010 fuera del contorno.
- **Canal central**: hundimiento de 0,0015 y 0,004 de ancho sobre x = 0, de y = 0,935 a 0,805.
- **Pliegues**: 8 por lado. Cada uno es una cresta de sección en campana (alto 0,0028 junto al canal, 0 en su
  extremo; ancho 0,007) que nace en el canal y se abre hacia fuera y arriba en arco convexo hacia abajo: sube 0,012 a
  lo largo de su recorrido. Arranques en el canal: y = 0,925; 0,909; 0,893; 0,877; 0,861; 0,845; 0,829; 0,813. Largos
  (en |x|): 0,024; 0,033; 0,038; 0,042; 0,042; 0,038; 0,030; 0,018. Pliegues del lado derecho desplazados 0,004 hacia
  abajo respecto a los del izquierdo (alternos, como en el detalle).

### 4.4 Dobladillo del bajo
Tira de 0,007 de ancho y 0,0015 de alto sobre la tela, a lo largo de todo el bajo de cada pierna; canto exterior en
media caña que abraza el corte (0,002 por dentro). Pespunte a 0,006 del canto.

### 4.5 Costuras (tiras de 0,0016 de ancho)

| Costura | Recorrido |
| --- | --- |
| centro delante | x = 0, dentro del canal del fruncido de y = 0,935 a 0,805, y de ahí a la entrepierna (0,778) |
| centro detrás | x = 0, de y = 1,026 (canto de la pretina) a 0,780, con 0,006 de hundimiento en el puente del surco |
| costado | φ = 95°, de la pretina (y = 0,983) al bajo (θ = 100°, y = 0,745) |
| entrepierna | transversal en y = 0,778, de x = −0,020 a 0,020 |
| pretina | φ = 95° y φ = 180°, de canto a canto |
| unión pretina-tela | a lo largo de todo el canto de abajo de la pretina, al pie del escalón |

### 4.6 Pespuntes (tiras de 0,0008 de ancho, línea continua)
Sobre la tela a 0,004 bajo la pretina; sobre el bajo a 0,006 del canto; en cada liga a 0,002 de sus dos cantos; en la
lengüeta, rectángulo a 0,0015 de su borde con una diagonal de esquina a esquina.

### 4.7 Ligas
Banda alrededor del muslo a la altura y = 0,685 (canto de abajo 0,6785, canto de arriba 0,6915), 0,013 de alto ×
0,0022 de grueso, a 0,0015 de la piel, cantos redondeados (radio 0,0008). Abierta delante: los dos extremos llegan a
θ = ±3,5° y cada uno da la vuelta a la anilla grande en una presilla de 0,008 de largo que pasa por dentro del aro.
En θ = 90°, la banda pasa por la anilla pequeña.

### 4.8 Tirantes y lengüetas
- **Tirante**: tira plana de 0,011 × 0,0018, vertical en θ = 90°, de y = 0,745 (bajo) a y = 0,693 (anilla pequeña).
  Altura sobre la piel de 0,0065 arriba a 0,0035 abajo, en recta; abajo da la vuelta a la anilla pequeña con una
  presilla de 0,006 que vuelve por detrás 0,006.
- **Lengüeta**: rectángulo de 0,013 de ancho × 0,022 de alto × 0,0018, de y = 0,742 a 0,764 en θ = 90°, cosida sobre la
  tela y el dobladillo (sigue su escalón), esquinas de radio 0,0015. El tirante nace bajo ella.

### 4.9 Anillas
- **Anilla grande**: aro de diámetro exterior 0,022 y sección redonda de 0,0035, en θ = 0°, centro en y = 0,685, en el
  plano tangente al muslo (mira hacia fuera del muslo); centro de la sección a 0,0045 de la piel. Barrido circular de
  24 pasos con sección de 8 lados.
- **Anilla pequeña**: diámetro exterior 0,011, sección 0,0022, en θ = 90°, centro en y = 0,692 (sobre el canto de arriba
  de la liga), en el plano tangente al muslo. 16 pasos, sección de 6 lados.

### 4.10 Cara de dentro
Franja de 0,010 por dentro de la boca de la pretina (se ve desde arriba) y de 0,008 por dentro del bajo. El resto queda
sobre la piel y no se hace. Las ligas, tirantes y lengüetas no llevan cara de dentro (su grosor ya es cerrado).

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Referencia |
| --- | --- | --- | --- |
| tela | (0,0,0) | tela, fruncido | `#1E1E1F` |
| acabados | r | pretina, dobladillos | `#222223` |
| ligas | g | ligas, tirantes, lengüetas | `#1A1A1B` |
| metal | b | anillas grandes y pequeñas | `#8E8B84` |
| costuras | r+g | costuras, pespuntes | `#141414` |

Cara de dentro en la lámina: `#0E0E0E` (sombra); lleva la zona de su canto. Muestra de tela: `#1B1B1C`. Sin variantes.

## 6. Seguir al cuerpo y presupuesto

- Tela, fruncido, pretina, dobladillos, costuras, pespuntes, ligas, tirantes y lengüetas: pesos y formas de la piel
  cercana (8 anclas), mapa del cuerpo. Máscara por lado: lo de x > 0,02 solo con anclas de la pierna o cadera izquierda
  y lo de x < −0,02 con las de la derecha (sin cruzar de una pierna a la otra en la entrepierna). Ligas y tirantes solo
  con anclas del muslo de su lado.
- Anillas: rígidas, cada una como un bloque con las anclas de la piel de su centro (`LeftUpperLeg` / `RightUpperLeg`
  según esa piel).

| Parte | Vértices | Triángulos |
| --- | --- | --- |
| Tela | 4 800 | 9 200 |
| Fruncido (refinado de la tela) | 2 400 | 4 600 |
| Pretina | 1 600 | 3 000 |
| Cara de dentro | 500 | 800 |
| Dobladillos | 800 | 1 400 |
| Costuras y pespuntes | 2 600 | 3 800 |
| Ligas | 1 400 | 2 600 |
| Tirantes y lengüetas | 600 | 1 000 |
| Anillas (2 + 2) | 960 | 1 920 |
| **Total** | **15 660** (máximo 18 000) | **28 320** |

## 7. Fases de trabajo

1. **Medir el cuerpo**: los puntos del apartado 1, los centros del muslo de y = 0,68 a 0,78 y las alturas de piel de
   cada tabla.
2. **Tela**: corte de la cintura y del bajo, entrepierna, separación y puente del surco.
3. **Fruncido**: refinado de la zona, base, canal y pliegues.
4. **Pretina** y cara de dentro de su boca.
5. **Dobladillos** y cara de dentro del bajo.
6. **Costuras y pespuntes**.
7. **Ligas, tirantes y lengüetas**.
8. **Anillas**.
9. **Zonas** en `COLOR_0`.
10. **Pesos, formas y mapa**.
11. **Pack**: `.glb`, `.glb.import`, `.mapa`, `pack.json`; créditos.

## 8. Notas para resolver dudas

- La imagen manda en forma y estilo; el plano manda en nombres, medidas, zonas y presupuesto.
- No se modela: brillos, reflejos y grano del cuero, fondo, marcos de los paneles ni las muestras de tela. Para más
  adelante: el acabado brillante del cuero y el metal de las anillas.
- Deducido: la lámina no trae medidas; la escala sale de encajar el canto de la pretina y la entrepierna en el cuerpo.
  El grosor de la tela (0,002) solo se ve en el bajo.
- Ambiguo: qué vista es delante. La vista de lado (fila 1, panel 3) pone el fruncido en el lado opuesto al glúteo y la
  pretina en V acompaña al fruncido; se toma **fruncido y V delante**, espalda lisa con costura central. Si se quiere
  el fruncido detrás (como en los shorts de tipo «scrunch»), se cambian de lado 4.2 (canto de abajo) y 4.3.
- Ambiguo: posición de la anilla grande. Las vistas de delante y detrás la ponen delante del muslo con una anilla
  pequeña en el costado bajo el tirante; el detalle y la vista de lado la ponen bajo el tirante. Se toma la grande en
  θ = 0° y la pequeña en θ = 90°.
- No se ve: la cara de dentro de la liga y cómo se cierra (se toma cerrada en la anilla grande, sin hebilla); el remate
  del tirante por dentro del short (se toma cosido solo por fuera, bajo la lengüeta).
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes de
  decidir. Las decisiones técnicas puede tomarlas libremente.
