# Plano de modelado — Peinado largo con trenza trasera, flequillo recto y mechones laterales

> Peinado anime tipo VRoid sacado de `planos/cabello.png`: flequillo recto en puntas, dos mechones finos y ondulados
> delante de las orejas con anilla dorada, el resto del pelo barrido desde la coronilla hacia la nuca (algo a la
> izquierda) y recogido en una trenza de tres cabos que baja por la espalda y acaba en una coleta ondulada suelta.
> No hay peinados hechos todavía: sirven de herramienta `claude_orejas/generar_orejas.py` (cráneo medido con
> `head_radius`), `claude_colas/` (mechones aplanados en punta, solapados) y `claude_sombrero/` (formas afines por la
> caja de la cabeza). Se siguen las fases en orden. La revisión visual la hace el usuario en el programa.

## 0. Objetivo y entregables

- Un peinado de una sola pieza con dos zonas de color (pelo y anillas doradas).
- Generador `assets_3d_codex/claude_pelo/generar_cabello.py`; pack `godot/packs/claude_pelo/` (CC0-1.0, autor «GameMolde»).
- Pieza: id `cabello_trenza`, nombre «Trenza larga con flequillo». Ranura `pelo`, tipo `pelo`, `cubre: []`,
  `sigue_al_cuerpo: true`.

## 1. Ejes, puntos del cuerpo y medidas generales

Metros; Y arriba; mira a +Z; +X es su izquierda. **Azimut** alrededor del eje vertical que pasa por C: 0° delante
(+Z), +90° a su izquierda (+X), ±180° detrás. Alturas en y del mundo. Medido sobre `godot/datos/humana/cuerpo.glb`
(vértices con peso `Head` > 0,5).

| Punto | Valor |
| --- | --- |
| C, centro del cráneo | (0; 1,560; 0,053) |
| Coronilla (piel) | y = 1,659 en (0; 0,040) |
| Remolino (origen de los mechones) | piel en (0; 1,652; 0,025), azimut 180°, 1,5 cm detrás de la cima |
| Línea del pelo en la frente | y = 1,625 (z = 0,123) |
| Cejas / ojos | y = 1,575 / y = 1,555; frente más saliente z = 0,144 en y = 1,575 |
| Orejas | x = ±0,0835, y 1,508–1,558, z 0,028–0,053 (azimut ±99°) |
| Parte trasera del cráneo | z = −0,041 en y = 1,54 |
| Nuca (piel, x = 0) | y = 1,46, z = −0,015; y = 1,38, z = −0,037 |
| Barbilla | y = 1,435 |
| Hombros (arriba) | y = 1,384 |
| Espalda (x = 0) | y = 1,25, z = −0,072; cadera y = 0,90, z = −0,090 |

Radio de la piel desde C (en planta) para encajar el casquete:

| y | 0° | 30° | 60° | 90° | 150° | 180° |
| --- | --- | --- | --- | --- | --- | --- |
| 1,63 | (frente) | 0,068 | 0,062 | 0,058 | — | 0,085 |
| 1,59 | 0,089 | 0,086 | 0,072 | 0,069 | — | 0,101 |
| 1,55 | (cara) | 0,087 | 0,076 | 0,078 | 0,092 | 0,098 |

Holguras (a la piel): casquete 4 mm; superficie de fuera del pelo en la cima 18 mm (y = 1,677), a los lados 12 mm,
detrás 15 mm; flequillo 6 mm en la raíz y 10 mm en la punta (frente); mechones laterales 8 mm a la mejilla;
trenza 15 mm a la nuca y a la espalda; coleta 15 mm a la espalda y a los glúteos.

## 2. Lectura de la referencia

| Panel | Para qué sirve |
| --- | --- |
| Fila de arriba, 5 vistas (frente, ¾ delante, perfil, ¾ detrás, detrás) | Silueta, largos, recorrido de la trenza, anillas |
| Fila central 1: flequillo aislado | Número de mechones del flequillo, puntas, largo en los lados |
| Fila central 2–3: mechones laterales aislados | Forma ondulada y largo de los dos mechones |
| Fila central 4: casquete desde arriba | Remolino y reparto radial de los mechones |
| Fila central 5: trenza aislada | Tres cabos, número de cruces, estrechamiento |
| Fila central 6: coleta aislada | Ondas de la punta suelta |
| Fila central 7: casquete por detrás | Capa de mechones en punta bajo la capa barrida |
| Fila de abajo 1–3: primeros planos | Remolino, cruce de la trenza, ondas (solo estilo) |
| Fila de abajo 4–5: esquemas en malla | Curvas guía de la coronilla a la recogida; separación de piezas |

Estilo: anime, mechones como cintas anchas y aplanadas con punta, sin hebras sueltas. Un solo color rojo.

## 3. Lista de partes

| N.º | Nombre | Descripción | Zona | Seguimiento |
| --- | --- | --- | --- | --- |
| 1 | casquete | Superficie que tapa el cuero cabelludo, con borde en puntas | pelo | Rígida, `Head` |
| 2 | capa barrida | Mechones de la coronilla a la recogida de la nuca | pelo | Rígida, `Head` |
| 3 | flequillo | 9 mechones rectos en punta sobre la frente | pelo | Rígida, `Head` |
| 4 | flequillo lateral | 2 mechones más largos en las sienes | pelo | Rígida, `Head` |
| 5 | mechones laterales | 2 mechones finos ondulados delante de las orejas | pelo | `Head` (cuelgan: cadena del núcleo) |
| 6 | anillas laterales | 1 anilla dorada en cada mechón lateral | anillas | `Head` (con su mechón) |
| 7 | trenza | Trenza de 3 cabos de la nuca a la espalda | pelo | `Head` (cuelga: cadena del núcleo) |
| 8 | anilla de la trenza | Atadura dorada al final de la trenza | anillas | `Head` (con la trenza) |
| 9 | coleta | Punta suelta y ondulada bajo la atadura | pelo | `Head` (cuelga: cadena del núcleo) |

## 4. Especificación de cada parte

**1. Casquete.** Superficie implícita sobre la piel de la cabeza: para cada dirección desde C, radio de la piel + 4 mm.
Rejilla en ángulos (azimut × ángulo polar desde la cima), 48 × 20. Borde de abajo: delante sigue la línea del pelo
(y = 1,625 en 0°, baja a y = 1,585 en ±60°); por los lados pasa sobre la oreja (y = 1,560 en ±99°) y detrás baja a la
nuca (y = 1,455 en 180°). El borde se recorta en 40 puntas de 1,2 cm de largo (dientes de sierra, panel central 7).
Solo cara de fuera; grosor 0 (lo tapan las capas de encima). Sin cara de dentro.

**Mechón (sección común a las partes 2–5 y 9).** Cinta barrida por una curva guía sobre la superficie: sección en
lente aplanada (6 vértices: dos aristas laterales, una cresta arriba y otra abajo) de ancho `w` y grueso `t`; el ancho
baja a 0 en los últimos 25 % del largo (punta afilada); el grueso baja a 1 mm en la punta. La cinta se orienta con su
ancho tangente a la superficie de debajo. Caras de dentro: solo donde el mechón se separa de lo de debajo más de 5 mm.

**2. Capa barrida.** 16 mechones que nacen en el remolino y bajan por la superficie del casquete (altura sobre él
6–14 mm, más en la cima: volumen) hasta el punto de recogida R = (+0,030; 1,455; −0,040), detrás de la nuca, 3 cm a la
izquierda del centro.
- Reparto en el remolino: azimuts de salida cada 22,5° desde 90° hasta 270° pasando por 180° (los que salen hacia
  delante son el flequillo, parte 3).
- Recorrido: los del lado derecho (−X) cruzan en diagonal la parte de atrás hacia R (curva en S suave, 2 cm de
  flecha); los del lado izquierdo bajan casi rectos. Los de los lados pasan por encima de la mitad de arriba de la
  oreja (y > 1,533) y la dejan ver por abajo.
- Ancho 3,0 cm en el centro del recorrido, 2,0 cm en el remolino, 1,8 cm en R; grueso 5 mm. Se solapan 30 % con los
  vecinos. Sin punta: acaban metidos 1 cm dentro de la raíz de la trenza.
- Tres mechones de la sien derecha (−X, azimut −100° a −130°) bajan algo sueltos sobre la oreja derecha y acaban en
  punta en y = 1,500 (vista ¾ detrás): mismo ancho, punta normal.

**3. Flequillo.** 9 mechones que nacen en el remolino, pasan por la cima y caen sobre la frente.
- Azimuts de la punta: −48°, −36°, −24°, −12°, 0°, +12°, +24°, +36°, +48°.
- Altura de la punta: 1,565 en el centro; ±12° 1,562; ±24° 1,568; ±36° 1,560; ±48° 1,552 (corte recto, de ceja a
  medio párpado, con puntas desiguales en 6 mm).
- Ancho 2,2 cm en la frente (y = 1,61), 1,6 cm en la raíz; grueso 4 mm; solape 15 %; quedan dos huecos de 4 mm sin
  solape a −18° y +30° (se ve la frente, panel central 1).
- Separación: 6 mm sobre la piel en la línea del pelo y 10 mm en la punta; la punta se curva 5 mm hacia la piel en los
  últimos 2 cm.

**4. Flequillo lateral.** 2 mechones (uno por lado), azimut ±62° en la punta, nacen en el remolino como el flequillo.
Punta en y = 1,515 (pómulo), 1,0 cm delante de la piel. Ancho 2,0 cm, grueso 4 mm. Ligera curva hacia la cara (8 mm
de flecha) en el tercio de abajo.

**5. Mechones laterales.** 2 mechones finos, raíz bajo el flequillo lateral, en la sien: azimut ±82°, y = 1,585,
sobre el casquete. Bajan delante de la oreja (8 mm a la mejilla y 6 mm delante del borde de la oreja), pasan junto a
la mandíbula y siguen por delante de la clavícula hasta la punta en (±0,095; 1,280; 0,090).
- Largo 0,33 m. Ancho 1,4 cm en la raíz, 1,8 cm en la mitad, punta los últimos 6 cm; grueso 4 mm.
- Ondas: desde y = 1,46 hacia abajo, onda lateral (en x) de 1,2 cm de amplitud y 8 cm de periodo, que crece a 1,6 cm
  al final; la cinta gira 20° con cada onda. Punta curvada hacia fuera 1,5 cm.

**6. Anillas laterales.** Una en cada mechón lateral, centrada en y = 1,480. Tubo de torno con sección rectangular
redondeada: alto 6 mm, pared 1,5 mm, radio de dentro = media sección del mechón + 0,5 mm (lo abraza). Eje del anillo
alineado con la curva del mechón ahí. 16 lados.

**7. Trenza.** Trenza de 3 cabos desde R hasta la atadura en y = 1,200.
- Eje: R = (+0,030; 1,455; −0,040) → (+0,022; 1,38; −0,068) → (+0,012; 1,30; −0,090) → (+0,008; 1,20; −0,102) (15 mm
  de aire a la nuca y la espalda más el medio grueso de la trenza). Largo del eje 0,27 m.
- Cada cabo: mechón (sección de 8 vértices, elipse aplanada) barrido por una curva en ocho que cruza el eje
  alternando de lado, desfase de 1/3 entre cabos. 9 cruces por lado (paso de un cabo: 3,0 cm).
- Sección de la trenza: ancho 5,5 cm arriba → 3,5 cm abajo; grueso 3,0 cm → 2,2 cm. Cada cabo: ancho 2,4 → 1,6 cm,
  grueso 1,2 → 0,9 cm.
- Cada lóbulo lleva 2 surcos longitudinales de 1 mm (las hebras del primer plano) como desplazamiento de la sección,
  no como mechones aparte. La cara que mira a la espalda sí se hace (se ve al moverse).

**8. Anilla de la trenza.** Atadura en y = 1,200 sobre el eje: tubo de torno, alto 8 mm, pared 2 mm, radio de dentro
= sección de la trenza ahí (1,75 × 1,1 cm, elíptico) + 0,5 mm. 20 lados.

**9. Coleta.** Pelo suelto bajo la atadura, de y = 1,200 a y = 0,950.
- 12 mechones que nacen dentro de la atadura (repartidos en la elipse de 3,5 × 2,2 cm) y se abren en abanico: ancho
  total 11 cm en y = 1,06, 9 cm en las puntas. El conjunto queda 15 mm detrás de la espalda (z = −0,105 en y = 1,10,
  z = −0,120 en y = 0,95, por los glúteos).
- Cada mechón: largo 0,20–0,27 m (escalonados; los del centro más largos); ancho 1,8–2,6 cm; grueso 4 mm; ondas en x
  y z de 1,5 cm de amplitud y 7 cm de periodo, con fase distinta por mechón; giro de 25° por onda; punta curvada 2 cm
  hacia fuera o hacia dentro, alternando.
- 4 mechones van por delante (lado de la espalda) y 8 por detrás; los de delante, más cortos (0,20 m).

## 5. Zonas de color

| Zona | `COLOR_0` | Piezas | Color de referencia |
| --- | --- | --- | --- |
| pelo | (0,0,0) | casquete, capa barrida, flequillo, flequillo lateral, mechones laterales, trenza, coleta | #C8101E |
| anillas | r (1,0,0) | anillas laterales, anilla de la trenza | #D4A537 |

La imagen no trae variantes de color.

## 6. Seguir al cuerpo y presupuesto

- Pesos: 100 % `Head` en todos los vértices (el núcleo crea las cadenas de huesos y la física de lo que cuelga:
  mechones laterales, trenza y coleta).
- Formas: afines por los ejes de la caja de la cabeza, como `claude_sombrero/` (la cabeza crece o se estrecha y el
  pelo la sigue). Las partes que cuelgan se mueven solo con la afín de su raíz (no se estiran con la cabeza).

| Parte | Triángulos | Vértices |
| --- | --- | --- |
| casquete | 1 900 | 1 000 |
| capa barrida (16 + 3) | 5 300 | 2 900 |
| flequillo y lateral (11) | 2 600 | 1 450 |
| mechones laterales (2) | 1 400 | 750 |
| anillas (3) | 450 | 300 |
| trenza (3 cabos) | 5 800 | 3 000 |
| coleta (12) | 6 000 | 3 200 |
| **Total** | **23 450** | **12 600** |

Mechones: 6 vértices por sección, una sección cada 1,5 cm (cada 1 cm en las ondas y las puntas). Se quitan las caras
de abajo de la capa barrida y del flequillo donde tocan el casquete.

## 7. Fases de trabajo

1. Medir la cabeza: C, remolino, línea del pelo, orejas, nuca, R y la tabla de radios (función de radio de la piel por
   dirección, como `head_radius` de las orejas); espalda y glúteos para la trenza y la coleta.
2. Casquete con su borde en puntas.
3. Función común de mechón (curva guía sobre la superficie, sección, punta, giro).
4. Flequillo y flequillo lateral.
5. Capa barrida hasta R y los tres mechones sueltos de la sien derecha.
6. Mechones laterales con ondas.
7. Trenza de 3 cabos con surcos.
8. Coleta en abanico.
9. Anillas laterales y anilla de la trenza.
10. Zonas en `COLOR_0`, quitar caras ocultas.
11. Pesos 100 % `Head` y formas afines de la caja de la cabeza.
12. Escribir `cabello_trenza.glb` y `pack.json` en `godot/packs/claude_pelo/`.

## 8. Notas para resolver dudas

- La imagen manda en forma y estilo; este plano manda en nombres, medidas, zonas y presupuesto.
- No se modelan: brillos y reflejos del pelo, hebras finas del primer plano (solo surcos), fondos, marcos, la malla
  roja y blanca de los esquemas.
- Escala: la hoja no trae medidas; se tomó la coronilla y las cejas del cuerpo de referencia para escalar
  (≈ 1 mm por píxel en la fila de arriba). Así salen los largos: mechones laterales hasta y = 1,28, atadura de la
  trenza en y = 1,20, puntas de la coleta en y = 0,95.
- Recorrido de la trenza: en la vista de frente se ve la trenza a la derecha de la imagen y en la de detrás en el
  centro; sin cuerpo dibujado, se interpretó que cuelga por la **espalda**, recogida 3 cm a la izquierda (+X) de la
  nuca, y no por delante del hombro.
- Orejas: la hoja no las enseña; se decidió que la capa barrida tape la mitad de arriba y deje ver el lóbulo.
- Panel central 7 (casquete por detrás con mechones en punta): se interpretó como el borde en puntas del casquete,
  tapado casi todo por la capa barrida.
- Número de mechones de la capa barrida (16) y de la coleta (12): contados de forma aproximada en las vistas; el
  flequillo (9 + 2) se contó en el panel central 1.
- Las anillas de los mechones laterales están a la misma altura en los dos lados (en la vista de frente una parece más
  baja por la perspectiva).
- No hay logotipos ni marcas en la hoja.
- Ante cualquier decisión visual no cubierta (colores, formas, partes nuevas), Claude Code pregunta al usuario antes de
  decidir. Las decisiones técnicas puede tomarlas libremente.
