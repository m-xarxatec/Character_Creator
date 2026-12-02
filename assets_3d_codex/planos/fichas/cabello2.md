# Plano de modelado — Melena corta rizada y despeinada

> Peinado sacado de `planos/cabello2.png`: melena corta por capas (tipo «shag»), muy abultada, con ondas y rizos en
> toda la superficie, flequillo largo sobre la frente, puntas abiertas en los lados y nuca en puntas que tapa las
> orejas. Un solo color (azul celeste). Ejemplo y herramienta: `claude_pelo/generar_cabello.py` y `claude_pelo/pelo.py`
> (cáscara continua con grosor, crestas, borde en puntas, mechones que nacen dentro de la cáscara, mapa del cuerpo).
> Se siguen las fases en orden. La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

- Un peinado de una sola pieza, una zona de color.
- Generador `assets_3d_codex/claude_pelo/generar_cabello2.py`; pack `godot/packs/claude_pelo/` (CC0-1.0, autor
  «GameMolde»; se añade a las piezas que ya hay en `pack.json`).
- Pieza: id `cabello_rizado`, nombre «Melena corta rizada». Ranura y tipo `pelo`, `cubre: []`,
  `sigue_al_cuerpo: true`.

## 1. Ejes, puntos del cuerpo y medidas generales

Metros; Y arriba; mira a +Z; +X es su izquierda. Azimut alrededor del eje vertical por C: 0° delante, +90° a su
izquierda, ±180° detrás. Alturas en y del mundo. Puntos medidos (los de `cabello.md`):

| Punto | Valor |
| --- | --- |
| C, centro del cráneo | (0; 1,560; 0,053) |
| Coronilla (piel) | y = 1,659 |
| Remolino | piel en (0; 1,652; 0,025), azimut 180°, 1,5 cm detrás de la cima |
| Línea del pelo en la frente | y = 1,625 (z = 0,123) |
| Cejas / ojos | y = 1,575 / y = 1,555 |
| Orejas | azimut ±99°, y 1,508–1,558 |
| Parte trasera del cráneo | z = −0,041 en y = 1,54 |
| Nuca (piel, x = 0) | y = 1,46, z = −0,015 |

Medidas generales del peinado (cara de fuera de la cáscara):

| Medida | Valor |
| --- | --- |
| Altura máxima (cima de la cáscara, sin rizos sueltos) | y = 1,694 |
| Ancho máximo (x), en y = 1,53 | ±0,135 (0,27 m) |
| Delante del todo (flequillo) | z = 0,160 en y = 1,57 |
| Detrás del todo | z = −0,100 en y = 1,50 |
| Puntas más bajas (nuca) | y = 1,395 |

Altura de la cara de fuera sobre la piel (holgura): cima 35 mm; lados (y = 1,56) 40 mm; detrás (y = 1,54) 45 mm;
línea del pelo en la frente 15 mm. Cara de dentro de la cáscara: 4 mm sobre la piel donde la toca; ningún vértice a
menos de 1,5 mm de la piel.

## 2. Lectura de la referencia

| Panel | Para qué sirve |
| --- | --- |
| Arriba a la izquierda (frente) | Ancho, flequillo, puntas que salen por los lados, nuca vista por debajo |
| Arriba a la derecha (perfil, lado derecho, cara hacia la izquierda de la imagen) | Hueco de la cara, borde de abajo por azimut, largo detrás, remolino |
| Abajo a la izquierda (perfil, lado izquierdo) | Lo mismo en el otro lado (simétrico) |
| Abajo a la derecha (detrás) | Puntas de la nuca, reparto de las ondas desde el remolino |

Estilo: pelo de ilustración con muchas hebras; se traduce a cáscara con crestas onduladas y mechones aplanados en punta,
sin hebras sueltas.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona | Seguimiento |
| --- | --- | --- | --- | --- |
| 1 | cáscara | Masa continua con grosor, crestas onduladas y borde en puntas | pelo | `Head`, mapa del cuerpo |
| 2 | flequillo | 11 mechones ondulados sobre la frente | pelo | `Head`, mapa del cuerpo |
| 3 | puntas laterales | 2 × 7 mechones cortos que salen hacia fuera | pelo | `Head`, mapa del cuerpo |
| 4 | capa de la nuca | 12 mechones en punta que cuelgan bajo el borde | pelo | `Head`, mapa del cuerpo |
| 5 | rizos de la cima | 9 rizos cortos que se levantan en la coronilla | pelo | `Head`, mapa del cuerpo |

No hay adornos ni piezas que no sean pelo.

## 4. Especificación de cada parte

**1. Cáscara.** Superficie implícita sobre la piel de la cabeza: para cada dirección desde C, radio de la piel + la
altura de la tabla; rejilla en ángulos (azimut × ángulo polar desde la cima), 64 × 28. Grosor 3 mm (cara de fuera y
cara de dentro unidas por el borde).

- Altura de la cara de fuera sobre la piel por zona: cima 35 mm; transición lisa a 40 mm en los lados (y = 1,56) y
  45 mm detrás (y = 1,54); delante baja a 15 mm en la línea del pelo.
- Por debajo del cráneo (y < 1,52) la cáscara no se pega al cuello: baja casi vertical y se abre hacia fuera.
  Distancia horizontal al eje de C en el borde: 0,125 a ±90°, 0,115 a ±45°, 0,135 a 180° (z = −0,082).
- Borde de abajo (base de las puntas) por azimut:

| Azimut | 0° | ±30° | ±60° | ±80° | ±100° | ±140° | 180° |
| --- | --- | --- | --- | --- | --- | --- | --- |
| y | 1,585 | 1,575 | 1,540 | 1,490 | 1,455 | 1,445 | 1,440 |

  Entre 0° y ±80° el borde forma el hueco de la cara (sigue la frente, la sien y baja por delante de la oreja); de
  ±100° a 180° tapa las orejas y la nuca.
- Puntas del borde: 48 dientes de sierra repartidos en todo el contorno, de 2,5 y 4,5 cm de largo alternos (los de
  0° a ±30° de 1,5 cm, quedan bajo el flequillo). Cada punta se curva 5 mm hacia fuera en su último tercio.
- Crestas en relieve: 40 crestas redondas de 6–8 mm de alto y 1,5–2,5 cm de ancho, con surcos en V de 3 mm entre
  ellas. Nacen en el remolino y bajan en todas direcciones: las de delante (azimut −60° a +60°) pasan sobre la cima y
  caen hacia la frente; las demás bajan hacia el borde de su azimut. Recorrido en S: onda lateral de 1,0 cm de
  amplitud y 5 cm de periodo, con fase distinta en cada cresta; 12 de ellas (repartidas) acaban en un giro en C de
  1,2 cm de radio antes del borde (los rizos que se ven en la superficie). Cada cresta acaba en una de las puntas del
  borde.

**Mechón (sección común a las partes 2–5).** Cinta barrida por una curva guía: sección en lente aplanada de 6 vértices,
ancho `w`, grueso `t`; el ancho baja a 0 en el último 30 % (punta afilada) y el grueso a 1 mm. La raíz nace 1 cm dentro
de la cáscara. Ancho tangente a la superficie de debajo.

**2. Flequillo.** 11 mechones, azimut de la punta −50° a +50° cada 10°.
- Raíz: dentro de la cáscara, en su azimut, a y = 1,650 (pasan sobre la cima desde el remolino como continuación de
  las crestas de delante).
- Recorrido: suben 1,5 cm sobre la cáscara en la frente y caen sobre ella; 12 mm sobre la piel en la línea del pelo y
  10 mm en la punta. Punta curvada 5 mm hacia la piel en los últimos 2 cm.
- Altura de la punta: 0° 1,550; ±10° 1,556; ±20° 1,548; ±30° 1,558; ±40° 1,552; ±50° 1,545.
- Ancho 2,0 cm en la raíz, 2,6 cm en la frente; grueso 4 mm; solape 25 %. Una onda lateral de 0,8 cm de amplitud;
  los mechones pares se inclinan 8° hacia +X y los impares hacia −X (puntas que se cruzan).

**3. Puntas laterales.** 7 mechones por lado, azimut ±70° a ±130° cada 10°.
- Raíz dentro de la cáscara a y = 1,520–1,560 (alternas), 1 cm bajo la cara de fuera.
- Salen hacia fuera y abajo, 30° bajo la horizontal; asoman 4–6 cm fuera de la cáscara (alternos), hasta x = ±0,150.
- Ancho 1,5 cm, grueso 3 mm; la punta se curva 1 cm hacia arriba.

**4. Capa de la nuca.** 12 mechones, azimut de 120° a 240° cada 10,9°.
- Raíz dentro de la cáscara a y = 1,490, en su azimut.
- Bajan pegados a la cara de fuera (5 mm sobre ella) y siguen bajo el borde hasta la punta en y = 1,395–1,415
  (alternos); quedan 1 cm por fuera de la línea de puntas de la cáscara.
- Largo 8–9 cm, ancho 2,0 cm, grueso 4 mm; onda lateral de 1,0 cm de amplitud y 4 cm de periodo; punta afilada
  curvada 8 mm hacia fuera.

**5. Rizos de la cima.** 9 rizos cortos alrededor del remolino (en un círculo de 3 cm de radio en planta centrado en
x = 0, z = 0,025).
- Raíz dentro de la cáscara a y = 1,685.
- Suben 2–3 cm sobre la cáscara y se enrollan hacia atrás en un arco de 180° de 1,2 cm de radio; cada uno sale en el
  azimut de su raíz.
- Ancho 1,0 cm, grueso 2,5 mm, punta afilada.

Caras ocultas: la cara de dentro de la cáscara solo se hace donde se ve desde abajo (de y = 1,52 al borde); arriba
queda contra la piel. La cara de abajo de los mechones se quita donde queda a menos de 2 mm de la cáscara.

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| pelo | (0,0,0) | cáscara, flequillo, puntas laterales, capa de la nuca, rizos de la cima | #22A5D8 |

La imagen no trae variantes de color.

## 6. Seguir al cuerpo y presupuesto

- Pesos: 100 % `Head` en todos los vértices.
- Formas: mapa del cuerpo, como `cabello_trenza` (cada vértice sigue a la piel más cercana sin brazos).

| Parte | Triángulos | Vértices |
| --- | --- | --- |
| cáscara (con crestas, puntas y borde) | 10 800 | 5 500 |
| flequillo (11) | 2 200 | 1 200 |
| puntas laterales (14) | 1 300 | 700 |
| capa de la nuca (12) | 2 000 | 1 100 |
| rizos de la cima (9) | 800 | 450 |
| **Total** | **17 100** | **8 950** |

Mechones: 6 vértices por sección, una sección cada 1,5 cm (cada 1 cm en ondas, rizos y puntas).

## 7. Fases de trabajo

1. Medir la cabeza: C, remolino, línea del pelo, orejas, nuca y la función de radio de la piel por dirección.
2. Cáscara: superficie con su tabla de alturas, falda bajo el cráneo, borde por azimut y 48 puntas.
3. Crestas onduladas y surcos sobre la cáscara, con los 12 giros en C.
4. Flequillo.
5. Puntas laterales.
6. Capa de la nuca.
7. Rizos de la cima.
8. Zona en `COLOR_0`; quitar caras ocultas.
9. Pesos 100 % `Head` y mapa del cuerpo.
10. Escribir `cabello_rizado.glb`, su mapa y la ficha en `pack.json` de `godot/packs/claude_pelo/`.

## 8. Notas para resolver dudas

- La imagen manda en forma y estilo; este plano manda en nombres, medidas, zonas y presupuesto.
- No se modelan: hebras finas, brillos, sombras ni el fondo.
- Escala: la hoja no trae medidas ni cuerpo; se fijó la cima de la cáscara en y = 1,694 y la punta del flequillo a la
  altura de los ojos (≈ 0,5 mm por píxel), y de ahí salen el ancho (0,27 m) y las puntas de la nuca (y = 1,395).
- Vistas: se interpretó arriba a la izquierda como frente (por debajo se ve la nuca), las dos con hueco como perfiles y
  abajo a la derecha como la espalda.
- Flequillo: tapa la frente y llega a los ojos (y = 1,545–1,558); la hoja no enseña la cara, así que la altura exacta
  es deducida.
- Orejas: no se ven en ninguna vista; quedan tapadas por la cáscara (borde en y = 1,455 a ±100°).
- Remolino: el de la vista de perfil, en la coronilla algo atrás; se usa el mismo punto que en `cabello.md`.
- Número de crestas (40), puntas (48) y mechones de cada grupo: contados de forma aproximada en las vistas.
- Las puntas que salen por los lados en la vista de frente se tomaron como mechones sueltos (parte 3) y las hebras
  sueltas de la cima como rizos (parte 5).
- No hay logotipos ni marcas.
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes de
  decidir. Las decisiones técnicas puede tomarlas libremente.
