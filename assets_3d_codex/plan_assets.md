# Plan de assets (extra, fuera del proyecto principal)

Assets 3D propios para ir llenando el programa. Cada generador vive en `assets_3d_codex/claude_<asset>/` y escribe
su pack en `godot/packs/<id_pack>/` (de serie en el programa desde el paso MP.3, 2026-11-29). Las piezas que siguen al
cuerpo llevan mapa del cuerpo: **sigue [la guía](guia_assets_con_mapa.md)**.

## Receta para cada asset

1. **Plano**: hoja de referencia en `planos/` (medidas, vistas, partes, colores).
2. **Generador** `generar_<asset>.py` (Python + numpy, sin Blender): construye la malla con código a partir
   del cuerpo real (`godot/datos/humana/cuerpo.glb`) y usa el esqueleto de `godot/packs/base/tights.glb`.
   El lector de `.glb` es `claude_gorra/glb.py`.
3. **Encaje**: medir el cuerpo (y los peinados o prendas con los que convive) y dejar la holgura justa.
4. **Seguir al cuerpo**: pesos al hueso que toque (rígido) o copiados de la piel (flexible), y las formas
   del cuerpo con el mapa del cuerpo (receta y comprobación en [la guía](guia_assets_con_mapa.md)).
5. **Siempre una sola pieza, con zonas de color** (decidido por el responsable): todo el asset va en un solo `.glb`,
   y cada parte que deba poder tener otro color (visor, logos, hebillas, ribetes…) se marca como zona en `COLOR_0`
   (r, g, b, o sus mezclas), como el casco felino y el qipao. Hoy el shader lo pinta todo de un color; al integrarlo
   (G), cada zona se podrá cambiar de color sin rehacer el asset. Nada de piezas aparte para los detalles.
   Excepción (decidida por el responsable el 2026-11-28): un plano **modular** (prendas que se ponen por separado,
   como la armadura modular) va en un pack con una pieza por prenda, cada una con sus zonas.
   **Bordes de color nítidos**: el color por vértice sobre la piel sale en escalera; cortar la malla por la línea de
   la zona (`claude_armadura_modular/zonas.py`) o hacer el ribete como pieza de verdad (cordón), no como color.
6. **Ranura**: `accesorio` si debe convivir con todo; la de ropa o pelo si debe sustituir a otra; los cascos y
   todo lo que tape la cabeza, `cabeza` con `cubre: ["pelo"]` (en `pelo` les saldría la física del pelo).
7. **Licencia**: `CC0-1.0` (autor «GameMolde», decidido por el responsable el 2026-11-29); nada de marcas registradas (por eso GM y no NY).
8. **Prueba**: `comparar_mapa` en `TODO BIEN` (si lleva mapa), `probar_packs` y `probar_piezas`; abrir el programa
   y juzgarlo a mano (el responsable). Capturas solo si se piden (`claude_gorra/capturar_gorra.gd`).

### Calzado: el método aprobado (obligatorio para zapatos, zapatillas y botas)

Decidido por el responsable el 2026-11-27, tras aprobar las zapatillas futuristas, las altas y las botas medievales:
**la forma sale del plano, nunca de la piel del pie ni del molde de otro asset**. Copiar e hinchar la piel deja ver los
dedos y la curva del pie; eso ya no se acepta.
1. **Horma**: `claude_zapatillas_futuristas/horma.py`, clase `Horma`. El generador crea la suya con sus medidas:
   - pie: perfiles a lo largo de z (`pz`, `pw` media anchura, `pc` centro x, `pt` alto), `toe_r` y `heel_r` (punta y talón);
   - caña: tablas por altura del eje de la pierna (`axis_x`, `axis_z`) y de sus medios ejes (`shaft_ax`, `shaft_az`),
     con la boca (`collar`) y arrugas opcionales (`fold`);
   - rejilla: `na`, `n_shaft`, `n_arc`, `n_foot`, `n_toe`, y el codo del eje (`y_b`, `r_arc`): el centro del codo debe
     quedar **por encima** de la puntera (si no, `cast` falla porque un rayo no sale).
   Se hace el pie izquierdo; el derecho se refleja (`horma.mirror_both`, o reflejar las piezas como en las futuristas).
2. **Medir el cuerpo solo para la holgura**: cortar la pierna y el pie por rodajas (centro y medio ancho; ver las tablas de
   `generar_botas.py`) y darle a la horma curvas suaves con la holgura encima. Comprobar con un `check_fit` (piel bajo la
   boca: ninguna fuera y hueco mínimo ≥ 3 mm; medir contra la superficie, no solo contra los vértices).
3. **Piezas sobre la horma, no sobre la rejilla**: paneles y punteras recortados por su borde con `tr.clip` y en relieve con
   canto (`panels` de las futuristas, `relief` de las altas); radios y altos medidos con rayos (`H.cast`, `HormaRadius` y
   `top_y` de las botas). Medir con los vecinos de la rejilla deja dientes.
4. **Suela por contorno** (`Outline` de las futuristas): centro = el de la caja del pie, **no la media** de los puntos.
   El pie del cuerpo es plano y está en el suelo: nada de tacones altos (el asset no puede levantar al personaje).
5. **Pesos y formas**: de la piel más cercana (`sud.nearest_skin`, 8 vecinos, máscara del lado: pierna o pie); las piezas
   rígidas, a su hueso. **Forro** solo en las filas que se ven por la boca (`H.lining`), no una cara de dentro entera.
6. **Peso**: vigilar el `.glb` (las tres aprobadas: 8,8–10,3 MB); bajar `na` y filas antes de perder forma.
7. **Revisión propia** antes de enseñarlo: un visor rápido (render ortográfico con las caras traseras en rojo) para cazar
   caras al revés y huecos; luego, pack a `user://packs` y abrir el editor para el responsable.
Ejemplos: `generar_zapatillas_futuristas.py` (todo desde cero), `generar_zapatillas.py` (zapatilla alta, suela doble),
`generar_botas_futuristas.py` (líneas sobre la superficie exacta con `project`, correa en relieve, puño, plataforma con hendidura),
`generar_botas.py` (caña alta con arrugas, acero y correas).

## Assets

| Asset | Estado | Notas |
| --- | --- | --- |
| Gorra plana (holgada + GM) | Aprobada | Para cualquier peinado; deja 1,8–2,8 cm de hueco |
| Gorra plana ajustada (+ GM) | Pendiente de probar | Sin pelo o rapado; hueco de 4–6 mm |
| Falda corta plisada | Aprobada | `claude_falda/`; talle bajo, 25 cm, 16 pliegues, cintura pegada a la piel; en Accesorios (en `ropa_piernas` quitaría los shorts). Adaptable al cuerpo (76 formas, 4,9 MB); aún 100 % `Hips` (pesos de piernas en C) |
| Sudadera oversize con capucha | Aprobada | `claude_sudadera/`; ranura `ropa_exterior` (no sustituye nada); piel copiada e hinchada (pesos y formas del cuerpo), cae recta desde el pecho, bajo a ~0,95 m, mangas hasta los nudillos, capucha bajada, bolsillo; 268 formas dispersas, 6,8 MB. Conocido: 58 caras plegadas en las axilas |
| Casco de astronauta | Aprobado | `claude_casco/`; 4 piezas: carcasa (ranura `cabeza` con `cubre: ["pelo"]`: quita el peinado), metal (anillo, orejeras, marco, cierre, remaches), acolchado y visor espejo (sin él, casco abierto). Burbuja de 14,3 cm de radio medida sobre la cabeza (5 mm de aire + 10 mm de acolchado); anillo con 6–8 mm de holgura a cuello y hombros. 32 formas afines (se estira con la caja de la cabeza; la base sigue a los hombros), 8,3 MB |
| Orejas de gato (sin diadema) | Aprobadas | `claude_orejas/`; el plano traía diadema, pero el responsable la quitó. 2 piezas: orejas (negro) e interior (rosa). Nacen del cráneo (base hundida 1 cm), 6,2 cm de alto: salen de la piel o entre el pelo; con el afro (3 cm) solo asoman las puntas. Rígidas, cada una sigue a su base (15 formas), 1,1 MB |
| Tentáculos de la espalda | Aprobados | `claude_tentaculos/`; 6 (3 por lado: arriba y en medio grandes, 58–62 cm; abajo pequeño, 36 cm), 1 pieza con las ventosas en relieve. Nacen juntos en el centro de la espalda, bajo los omóplatos (raíces de y=1,10 a 1,25, a distinta altura en cada lado; hundidas 2 cm), salen hacia los lados (8–13° hacia atrás; hasta 22 cm de la espalda). **Sin simetría** (no son alas): cada uno con su dirección, ondas, punta enroscada y vaivén en profundidad (lista `TENTACULOS`). En reposo, a 4,2 cm de los brazos. 100 % `UpperChest`; cada uno rígido con su raíz (42 formas), 10,9 MB. Tamaño fijo: ver H |
| Vestido qipao | Aprobado | `claude_vestido/`; corto y ajustado (bajo en y=0,73, a 4 cm de la entrepierna): cuello mao, sin mangas, rendija en diagonal con 4 alamares y perlas, ribetes, aberturas laterales en V hasta la cadera (y=0,93; ~5 cm abiertas abajo), borde de pelo y borlas. **Una sola pieza con todo** (ranura `ropa_torso`, `cubre: ["ropa_piernas"]`); hoy de un color (rojo), con las zonas marcadas en `COLOR_0` para G. Hecho envolviendo el cuerpo rodaja a rodaja (envolvente convexa sin brazos, +4 mm; falda +6 mm), con caída bajo el pecho y los glúteos; recortes sobre la rejilla. Pesos y formas de la piel cercana (centro de la falda repartido con `Hips`). 15,8 MB |
| Coraza medieval de acero | Aprobada | `claude_coraza/`; peto y espaldar en una, cresta en el peto, cuello en V, bajo en pico (y=0,935 delante, 0,985 en el costado), reborde en los bordes, costuras en los costados, tirantes de cuero con hebilla y 2 correas con hebilla por costado. **Una sola pieza** (ranura `ropa_exterior`: sustituye a la sudadera), zonas en `COLOR_0`. Envolvente del tronco (+1,5 cm, lisa: cubre el pecho por encima); sisas automáticas a ≥ 2,5 cm del brazo en reposo. Formas: la envolvente recalculada con cada forma (las del pecho, sobre el cuerpo femenino), nunca por dentro de la piel; hueco mínimo ≥ 5,5 mm en 5 cuerpos de prueba. Pesos de la piel, solo tronco y hombros. 137 formas, 11,5 MB |
| Orejas de conejo (sin diadema) | Aprobadas | `claude_conejo/`; reutiliza el generador de las de gato (solo cambia la forma). 2 piezas: orejas (blanco) e interior (rosa). 17 cm, estrechas en la base (2,4 cm), 4,8 cm de ancho a media altura, punta redonda y 2,2 cm hacia delante. Nacen del cráneo (base hundida 1,2 cm), casi verticales. Rígidas con `Head` (13 formas), 1,8 MB. En Linux se genera con el Python de Blender (trae numpy) |
| Sombrero de bruja (grande, estilo RPG) | Aprobado | `claude_sombrero/`; 3 piezas: sombrero (copa + ala), cinta y hebilla. Ranura `accesorio`: va encima del peinado (copa medida sobre la cabeza + 2,4 cm de holgura en la banda y 3,5 cm arriba; hueco mínimo medido 2,0 cm). Banda a y=1,583 (2,5 cm sobre la oreja, deja ver los ojos) e inclinado 8° hacia atrás. Copa de 55 cm por su eje que cede por el peso: recta alrededor de la cabeza, luego 4 pliegues que tuercen el eje en zigzag (14–24°, la tela recogida abulta bajo cada uno, en diagonal) y la punta caída 120° hacia atrás; arrugas pequeñas encima. Alto 45,5 cm; ala de 56 cm, ondulada y caída 3 cm. 100 % `Head`; formas afines por ejes de la caja de la cabeza, como el casco (30 formas), 9,5 MB |
| Traje rosa: mono | Aprobado | `claude_traje/`; base: la «Malla de cuerpo completo» (`tights.glb`, CC0), recortada por planos: sin mangas (sisa en \|x\| = 0,168), cuello alto (y=1,45) y bajo en el tobillo (y=0,095); a 3 mm de la piel cerca de los bordes. Cremallera delante (hasta y=1,00), costuras en relieve (dos curvas delante, una detrás) y 3 franjas en el muslo izquierdo y 3 en la pantorrilla derecha. **Una sola pieza** (ranura `ropa_torso`, `cubre: ["ropa_piernas"]`), zonas en `COLOR_0` (r = 1 franjas, g = 1 cremallera). Pesos y formas: los de la malla (interpolados en los cortes); los detalles, del mono. 191 formas, 6,3 MB |
| Traje rosa: chaqueta corta con capucha | Aprobada | `claude_traje/generar_chaqueta.py` (la llama `generar_traje.py`; usa las herramientas de la sudadera). Ranura `ropa_exterior` (sustituye a la sudadera). Piel copiada e hinchada (2 cm; antebrazo abombado hasta 4,2 cm); bajo detrás a y=1,17 y delante en arco hasta y=1,27; mangas que se recogen en un puño de 4 cm hasta la muñeca; capucha bajada que cae 10 cm. Logos en relieve: gato delante, píxeles en el pecho izquierdo, doble flecha detrás y estrella en cada manga. Zonas en `COLOR_0`: r = 1 puños, g = 1 logos. 218 formas, 4,3 MB |
| Kigurumi de conejito | Aprobado | `claude_kigurumi/`; usa las herramientas de la sudadera y la chaqueta. **Una sola prenda** con la capucha puesta: ranura `ropa_exterior` (debajo se ve la ropa ajustada del personaje), `cubre: ["pelo"]` (quita el peinado). Piel copiada e hinchada: tronco +3,5 cm, mangas abullonadas con puño hasta la muñeca, perneras bombachas (+4 cm en el muslo, +6,5 cm en la pantorrilla) recogidas en un puño de 5 cm en el tobillo; las perneras no pasan de x = ±6 mm (no se cruzan). Cremallera abierta en V del cuello a la pelvis (y=0,83, a 5 cm de la entrepierna; ±11 cm arriba), dos cintas y cursor abajo; detrás, cerrado. 2 franjas en cada pierna. Zonas en `COLOR_0`: r = 1 puños (oscuros), g = 1 franjas, r = g = 1 cremallera. Capucha (`generar_capucha.py`): nace del borde del cuello del pijama (esquinas de la V y detrás) y envuelve la cabeza sobre una envolvente redonda del cráneo (+3,5 cm; detrás, más); abierta: no ciñe el cuello; por los lados la abertura sigue a la cremallera y arriba se cierra en arco sobre la frente, a la altura de las cejas (y=1,60). Sin orejas (las quitó el responsable). Cordones desde el borde de la capucha, junto al cuello, hasta un pompón. Zonas en `COLOR_0` también: b = 1 pompones. 273 formas, 10,6 MB. Movimiento: ver J y K |
| Leotardo negro | Aprobado (rehecho pegado a la piel; L hecha) | `claude_leotardo/`; desde el 2026-11-27, con el generador de maillots (`claude_bodysuits/cortes.py`): **la piel recortada y separada 2,5 mm, pegada al cuerpo** (pedido por el responsable tras el bodysuit; antes era la `tights.glb` con «tela tensa», que hacía puente en la ingle). Mismo diseño: cuello redondo alto (plano y = 1,39 − 0,3·z y elipse de ±8,5 × 7,5 cm), sin mangas (sisa en |x| = 0,15), delante tipo bikini que **se para en el pliegue de la ingle** (por el peso de pierna de la piel: L hecha), detrás braguita en curva. Bordes que bajan a la piel, sin ribete. **Una sola pieza** (ranura `ropa_torso`, `cubre: ["ropa_piernas"]`), de un color. Tela a la piel ≥ 2,0 mm (≥ 1,6 mm con cada forma); 242 formas, 7,5 MB (regenerado con `refine_near`: mismo aspecto, antes 12,7) |
| Bikini negro (liso) | Aprobado (falta M, en el núcleo) | `claude_bikini/`; del plano solo la forma (sin flores, borlas, cuentas ni anillas). La tela es **la piel del cuerpo recortada** y separada 2,5 mm: copas triangulares, banda de 1,2 cm bajo el pecho y braguita baja (cintura y=0,905 delante y 0,925 detrás). Delante en **V** (media anchura 1,6 cm en la entrepierna) y sin pasar al muslo (corta también donde la piel pesa más de 0,4 de pierna); detrás **tanga**: triángulo de 15 cm bajo la cintura que acaba en hilo de 1,2 cm desde y=0,845. **Tira halter plana**: cinta de 1,2 cm sobre la piel, de dentro de cada copa alrededor del cuello, con lazo en la nuca; tira de 1 cm en cada cadera, también cinta sobre la piel, con su lazo. Sin ribete: en los bordes la tela baja hasta la piel en 6 mm (el contorno no parpadea). Cada vértice sigue a su triángulo de piel (pesos y formas). Hueco mínimo con cada forma 1,5 mm lejos de los bordes. **Una sola pieza** (ranura `ropa_torso`, `cubre: ["ropa_piernas"]`), negra; zonas en `COLOR_0` (r = 1 lazos). 237 formas, 11,3 MB |
| Casco felino neón v2 (desde la ficha) | Aprobado (el responsable: «perfecto, mejor que el v1», que se borró el 2026-11-29; más junto a la cabeza: todo × 0,84 y movido 5 mm atrás y 10 mm arriba) | `claude_casco_felino_v2/`; hecho desde cero con `planos/fichas/casco_felino.md` (la saca el agente `ficha-a-plano-3d`). Medidas de la ficha alrededor del centro de la cabeza; carcasa: el elipsoide de la ficha arriba, abajo más ancha y con la mentonera hacia delante (con el elipsoide solo no cabe el cuello), cortada por el plano inclinado de la ficha. Encima, como parches con grosor sobre la carcasa: tapa con ceja en V y cresta, visor con lengüetas y agujeros, mentonera con pico y rejilla de 4 lamas en V, galones, franjas, barra de luz, aletas, tomas de aire, costuras y labio trasero. Orejas de la ficha (8,8 cm, 18° fuera y 8° atrás) con cuenco, panel y marco de neón; pivotes con aro, gato y tornillo; forro con almohadillas y acolchado (a 4 mm de la cabeza y 12 mm del cuello); correa con hebilla a la izquierda. Escala 0,84 y movido 5 mm atrás y 10 mm arriba (el cráneo sale más por detrás y arriba; forro y correa medidos sobre la cabeza real: forro ≥ 6,4 mm, la piel queda ≥ 12 mm dentro de la carcasa con cada forma; 23,2 cm de ancho). **Fuera de la ficha** (no caben en el formato del proyecto): una sola pieza con zonas en vez de 12 materiales, visor opaco y sin degradado, sin variantes de color ni despiece, sin abertura de la cara (el visor la tapa). Ranura `cabeza` con `cubre: ["pelo"]` (quita el peinado sin física de pelo). Zonas en `COLOR_0`: (0,0,0) carcasa, r = 1 visor, g = 1 neón, b = 1 galones, r = g = 1 oscuro, r = b = 1 franjas, g = b = 1 metal. 100 % `Head`, formas afines (27); la piel no atraviesa la carcasa con ninguna forma. 43 485 triángulos, 9,0 MB (sin las caras de dentro que no se ven) |
| Casco medieval de rejilla | Aprobado (2.ª vuelta: más junto, × 0,84) | `claude_casco_medieval/`; desde `planos/fichas/casco_medieval.md` (agente `ficha-a-plano-3d`). **Ceñido** (pared de 2 cm): cúpula = elipsoide de la ficha desde (0; +0,010; −0,010) y nunca a menos de piel + 2 cm; cerramiento bajo por secciones superelípticas (tabla de la ficha) con el mismo mínimo (cuello + 1,5 cm). Rejilla de 24 agujeros (círculos y estrellas en damero) con nervio, placas laterales, ala en campana con borde enrollado y cara de abajo de forro, cinta, cresta con marco y 6 estrías por cara, medallón de león simplificado, 16 remaches y 2 cierres en T; borde enrollado abajo (con muesca en V delante y ranura en la nuca). Sin la costura delantera (una ranura no se puede hacer con parches). Ranura `cabeza` con `cubre: ["pelo"]`. Zonas en `COLOR_0`: (0,0,0) carcasa, r = 1 ribete, g = 1 rejilla, b = 1 forro, r = g = 1 adornos. 100 % `Head`, formas afines (26); hueco a la cara de dentro 7,6 mm (cabeza) y 14,5 mm (cuello); con cuello corto o barbilla larga el cuello entra en el borde de abajo (como los otros cascos). 53 092 triángulos, 11,0 MB. 2.ª vuelta (pedido del responsable: «está grande»): todo × 0,84 alrededor de C y el mínimo a la piel baja a 1,5 cm, medido sobre la cabeza en reposo **y con cada forma** (la cabeza nunca atraviesa; el cuello engordado al máximo sí, por la nuca); 52 960 triángulos, 11,0 MB |
| Casco cornudo medieval | Aprobado (2.ª vuelta: más junto, × 0,84; **sin gola**, decidido por el responsable) | `claude_casco_cornudo/`; desde `planos/fichas/casco_cornudo.md`. Usa el generador del medieval (cúpula, cara de dentro, parches): debajo, una envolvente que a cada altura toma lo mayor entre la cúpula y la sección de la tabla (con falda de 8 mm en la nuca), nunca a menos de piel + 2 cm. Rejilla en escudo con 102 agujeros en tresbolillo, frontal con punta en V, vuelo de 16 mm y arista, placas laterales festoneadas con filigrana (borde, 4 volutas y tallo), cuernos de 27,6 cm (tubo de 16 lados), ribetes (vuelo, borde del frontal, tira central, cinta trasera, banda de la falda, borde inferior), florón, remate y 16 remaches. **Sin gola** (decidido por el responsable). Ranura `cabeza` con `cubre: ["pelo"]`. Zonas en `COLOR_0`: (0,0,0) carcasa, r = 1 ribete, g = 1 rejilla, b = 1 cuernos, r = g = 1 adornos. 100 % `Head`, formas afines (26); hueco 7,6 mm (cabeza) y 18 mm (cuello); con cuello corto el cuello entra en el borde de abajo. 63 909 triángulos, 13,3 MB. 2.ª vuelta: como el medieval (× 0,84, mínimo 1,5 cm con cada forma); 63 586 triángulos, 13,2 MB |
| Armadura de hombros de acero | Aprobado | `claude_armadura_hombro/`; desde `planos/fichas/armadura_hombro.md`, **ceñida** (decidido por el responsable: ~2 cm de aire, no cabe una manga abullonada debajo). Gola en V con arista, cordón con muescas y 19 remaches, y aletas con borde y forro de cuero: rígidas con `UpperChest`, sobre la piel + 1,2 cm. Por lado: copa (rígida con `Shoulder`, empujada hasta 2,4 cm de la piel junto al cuello) con marco y remaches; 4 filas de 5 placas (fila 1 con `Shoulder`; 2–4 con `UpperArm`) con marco, triángulo y 6 remaches. Copa, fila 1 y fila 2 son esferas en la articulación del brazo (radios 0,110, 0,104 y 0,098): la fila 2 entra bajo la 1 al mover el brazo; filas 3 y 4 de revolución alrededor del brazo. Ranura `accesorio`. Zonas en `COLOR_0`: (0,0,0) acero, r = 1 ribete, g = 1 remaches, b = 1 cuero. Mapa del cuerpo (cada placa en bloque). Acero a ≥ 7,7 mm de la piel; 61 cm de ancho (el brazo en pose A ya llega a 57). 72 400 triángulos, 3,5 MB + mapa 2,3 MB |
| Coraza femenina de acero | Aprobado | `claude_armadura_femenina/`; desde `planos/fichas/armadura_femenina.md`. Decidido por el responsable: ranura `ropa_exterior`, sin hombreras, copas que siguen al pecho (sin abombado fijo), ceñida (1,2 cm). Chapa (peto y espaldar) = piel del tronco + 1,2 cm alisada poco, con sisas a ≥ 3 cm del brazo, arista y costura barridas; gorjal (rígido `UpperChest`, 16 remaches) que nace del borde del cuello; 3 láminas delante (`Spine`, `Spine`, `Hips`) y banda baja detrás (`Hips`), cada una 4 mm bajo la de encima; placas laterales con 2 remaches; tirantes, correas y lengüetas (`Hips`) de cuero con 422 puntadas; bordes enrollados. Zonas: (0,0,0) acero, r ribete, g remaches, b cuero, r+g costura. Mapa del cuerpo. Acero a ≥ 6,1 mm de la piel y 21 mm de los brazos. 55 100 triángulos, 2,7 MB + mapa 1,8 MB |
| Brazos robóticos | Aprobado | `claude_brazos_roboticos/`; desde `planos/fichas/brazos_roboticos.md` (decidido por defecto en la ficha y aprobado: del codo a la punta de los dedos, ceñido, codo abierto por el pliegue, líneas en relieve, dedos en la postura del cuerpo). Caparazón elíptico (piel medida por rodajas + 6–18 mm) con boca del codo en bisel, banda del puño, líneas de panel, rótulas y 4 tornillos, rígido con `LowerArm`; manguito de muñeca (sigue a la piel) con 2 anillos y rótulas (`Hand`); placas de la mano (base, dorso, 4 nudillos, canto: `Hand`; pulgar: `ThumbMetacarpal`) y palma gris; 14 segmentos de dedo cerrados y 14 articulaciones con tapas, rígidos con su falange. Ranura `accesorio` (no combinar con los guanteletes). Zonas: (0,0,0) naranja, r gris, g tornillos, b líneas. Mapa del cuerpo. 71 300 triángulos, 3,5 MB |
| Bolero negro con luna | Aprobado | `claude_bolero_luna/`; desde `planos/fichas/hombreras.md` (la lámina `hombreras.png` es un bolero de tela, no una armadura). Ranura `ropa_exterior`. Cuerpo y mangas de la piel recortada (abertura en V delante, bajo a y = 1,13–1,15), 8 mm de aire, espalda tensa, 2 mm de grosor; mangas abullonadas desde el eje del brazo (fuera 4,6 cm de aire, costado ≥ 2,7 cm del tronco), 7 pliegues en la copa y 14 sobre el puño; el abullonado pesa 100 % `UpperArm`. Puños lisos (`UpperArm`), costura de la espalda, cuello alto (4,4 cm delante, 5,3 detrás; a ≥ 8 mm de la cabeza) con cordón; correa con extremo redondo, hebilla con rodillos, 2 broches, anilla, asa y luna (rígidos, como bloque con el cuello; la luna pasa 1,2 cm sobre la piel para no tocar la tela). Zonas: (0,0,0) tela, r herrajes, g correa, b puños. Mapa del cuerpo. 72 400 triángulos, 3,5 MB + mapa 2,3 MB |
| Chaqueta negra con forro rojo | Aprobado | `claude_chaqueta_negra/`; desde `planos/fichas/chaqueta_negra.md` (decidido por defecto en la ficha y aprobado: sin prenda interior roja, dos cintas solo delante, capucha bajada fija, cremallera de la espalda sin cursor, bolsillos en los dos lados, cursor en el borde de +X). Usa las herramientas del bolero. Ranura `ropa_exterior`. Piel recortada (abertura delante, bajo a y = 1,07–1,085, mangas hasta el puño), 2,2 cm de aire, 3 mm de grosor: fuera negra, dentro roja; reborde rojo que asoma 1,2 cm bajo el bajo. Mangas anchas desde el eje del brazo (globo en el antebrazo; costado ≥ 2,7 cm del tronco) con 11 pliegues en anillo. Puños lisos con rodete rojo; cuello alto abierto (6 cm en el borde, 6,7 detrás; a ≥ 1 cm de la cabeza) con ribete y 2 ojales; capucha bajada (baja a y = 1,245); cremalleras con dientes delante, en la espalda, en los puños y en los bolsillos; cursores con tirador (delante y en los puños, rígidos); dos cintas rígidas que cuelgan 10 cm. Zonas: (0,0,0) negro, r rojo, g metal, b cintas. Mapa del cuerpo. 57 600 triángulos, 2,9 MB + mapa 2,0 MB |
| Vestido negro con mangas campana | Aprobado | `claude_vestido_mangas/`; desde `planos/fichas/vestido_mangas.md` (decidido por defecto en la ficha y aprobado: bajo en y = 0,09 sobre el tobillo, aberturas hasta y = 0,93, paneles de 17 cm, tiras de 6,5 → 5,5 cm, campana hasta 8 cm pasada la muñeca con 6 ondas, 18 frunces, vivo y 5 costuras, 4 zonas del mismo negro, una sola pieza). Usa la envolvente del qipao (extendida hasta el tobillo; bajo y = 0,16 cae recta) y las herramientas del bolero. Ranura `ropa_torso`, cubre `ropa_piernas`. Corpiño palabra de honor (escote corazón a 3 mm de la piel, una cara y vuelta interior, vivo y 5 costuras); falda con 4 aberturas recortadas sobre la rejilla (panel delante, detrás y tira a cada lado con punta en diagonal), dos caras. Mangas sueltas: puño fruncido (tubo por rayos, 1 cm sobre la piel, 18 frunces, borde ondulado) y campana por el eje suave del brazo (radio 0,058 → 0,140, ≥ 2,5 cm de la piel), pesos por t. Zonas: (0,0,0) falda, r mangas, g tiras, b corpiño. Mapa del cuerpo; formas del pecho propias (cuelga, como el qipao). 58 200 triángulos, 4,4 MB + mapa 1,9 MB; fit_primera 0,97 s (justo bajo el límite) |
| Traje futurista azul | Aprobado (el responsable: «perfecto») | `claude_traje_futurista/`; desde `planos/fichas/traje_futurista.md`. Ranura `ropa_torso`, cubre `ropa_piernas`. Generador de maillots, de una cara y a 2,5 mm de la piel, de cuello a muñecas y tobillos; normales lisas de la piel. Paneles oscuros cortados por su línea (`zonas.py`), con la malla afinada solo donde pasa la línea: canesú y costados, espalda alta en punta, triángulos de la ingle y dos bandas en espiral por pierna; las caras grandes se sacan de la piel (`clear_faces`). Cuello alto (4 cm detrás; delante se para en y = 1,420 por la barbilla), puños con pico, escalón y boca acampanada, costuras en relieve (delante, sisas, cuello con muesca, glúteos y sobre el puño), placa del pecho (izquierda), emblema de la espalda y rombo del puño izquierdo. Cambiado de la ficha: la franja clara de la cadera se va hacia fuera al bajar y la placa del pecho sigue a la tela vértice a vértice (en bloque, con un pecho grande, se metería en la tela). Zonas: (0,0,0) clara, r paneles, g costuras, b rosa, r+b luz. Pendiente para el núcleo: brillo de la tela y luz de los emblemas (emisión). Mapa del cuerpo. 43 900 triángulos, 2,4 MB + mapa 1,8 MB; fit_primera 0,96 s |
| Leotardo blanco con mangas sueltas | Aprobado | `claude_leotardo_mangas/`; desde `planos/fichas/leotardo_mangas.md`. Ranura `ropa_torso`, cubre `ropa_piernas`. Cuerpo de la piel recortada a 2,5 mm (2,0 mm con cada forma), cordón en los cantos, pespuntes a trazos, costuras y arrugas en relieve; cuello inclinado con forro; goma fruncida y manga campana de dos paños abierta por dentro entre dos cintas (apartados del brazo con rayos y, después, `clear_arm`: ningún punto de la piel del brazo ni de la mano cruza la gasa, a 5 mm o más por dentro), pesos por t; la manga cuelga de la piel del brazo más cercana con su altura (sigue al brazo si engorda; solo con todos los deslizadores al máximo quedan 3 puntos del hombro, bajo la goma, a 5 mm). Zonas: (0,0,0) tela, r gasa, g cinta, b cuello, r+g forro, r+b costuras. Mapa del cuerpo. 35 700 triángulos, 2,0 MB + mapa 1,5 MB; fit_primera 0,84 s |
| Body corsé negro con lazos | Aprobado | `claude_traje_top/`; desde `planos/fichas/traje_top.md`. Ranura `ropa_torso`, cubre `ropa_piernas`. Una hoja de piel recortada (aro y copas delante, espalda baja, rombo abierto hasta las copas, pierna alta) a 2,5 mm; **entrepierna de hilo** (pedido por el responsable: la tela se iba hacia las piernas): 1,4 cm delante y 1,2 cm detrás, `leg_max` 0,4, y de la cintura abajo la piel separada sin alisar (`hug`: entra en la ingle y en el surco; en el surco queda a 1,2 mm), copas de 4 a 6 mm alisadas, cara de dentro en los cantos; ribetes que abrazan los cantos, aros, costuras, pespuntes continuos, arrugas y tirantes del costado; hebilla rígida con presillas que siguen a la piel, cremallera (cinta y dientes sobre la tela; cursor y tirador rígidos), trabilla y lazo de cordón rígido en cada cadera. Sin los agujeros del tirador ni los frunces de las presillas (menos de 1 mm). Zonas: (0,0,0) tela, r copas, g ribetes, b metal, r+g costuras, r+b cordones. Mapa del cuerpo. 22 400 vértices, 43 500 triángulos, 2,15 MB + mapa 1,61 MB; fit_primera 0,89 s |
| Conjunto neos (top, falda y braguita) | Aprobado | `claude_traje_sexy_neos/`; desde `planos/fichas/traje_sexy_neos.md`. Pack modular de 3 piezas, cada una con mapa del cuerpo. **Top** (`ropa_torso`, sin cubrir nada): piel recortada del cuello a las muñecas a 2,5 mm con abertura en arco; el delantero baja recto desde el pecho (hasta 20 mm de la piel en la esquina del arco) y hace puente entre los pechos; cuello alto con forro (el del leotardo con mangas, colgado con su altura sobre la piel); vivos en U alrededor del hombro, vivo horizontal, triángulo, ribete del bajo, costuras del cuello y de las sisas, cordón en las muñecas; 11 300 vértices. **Falda** (`accesorio`, 3,5 cm más corta que la ficha, pedido por el responsable): cinturilla sobre la piel a 4,5 mm y vuelo de capa de dos caras con 12 ondas y cordón; cada columna sigue a la piel de la cadera de su ángulo y pesa de la cadera a los muslos; 7 800 vértices. **Braguita** (`ropa_piernas`): **tanga** (pedido por el responsable), como el body del jersey rosa: delante V estrecha (1,4 cm), detrás hilo por el surco hasta y = 0,85 que se abre bajo la cintura; la piel separada sin alisar; cordón en los cantos; 2 450 vértices. Zonas: top (0,0,0) tela, r vivos, g adorno; falda (0,0,0) vinilo, r cinturilla, g cordón; braguita (0,0,0). Todo opaco (el látex y el vinilo traslúcido, para más adelante). 1,91 + 1,32 + 0,43 MB |
| Vestido menta y negro con lazo y mangas abullonadas | Aprobado (el responsable: «perfecto») | `claude_vestido_mangas_4/`; desde `planos/fichas/vestido_mangas_4.md`; usa las herramientas de los vestidos blanco y negro y gris y rojo. Ranura `ropa_torso`, cubre `ropa_piernas`. Corpiño de la piel recortada con abertura en almendra (pechera tensa debajo, ribete a cada lado), sisas con ribete redondeado, cuello mao abierto delante con tapeta detrás. Fajín sobre la envolvente; dos paneles en punta (arco de la envolvente por filas, rectos bajo y = 0,80, punta en y = 0,449) con ribete. Lazo: nudo (en bloque), dos aletas en bucle y dos colas, apoyado en lo que tiene debajo. Mangas sueltas: goma, cresta, dos lengüetas, globo, puño ancho, volante y volante de gasa (opaco hoy). Sin los pespuntes de 0,3 mm del cuello. Zonas: (0,0,0) menta, r mangas, g puños, b pechera, r+g ribetes, r+b fajín y lazo, g+b gasa. Mapa; formas del pecho propias. 45 400 triángulos, 4,2 MB + mapa 1,5 MB; fit_primera 0,92 s |
| Conjunto gris y rojo con mangas abullonadas | Aprobado (el responsable: «perfecto») | `claude_vestido_mangas_3/`; desde `planos/fichas/vestido_mangas_3.md`; usa las herramientas del vestido blanco y negro. Ranura `ropa_torso`, cubre `ropa_piernas`. Chaleco de la piel recortada (abierto delante, bajos redondos, sisa en gota, espalda corta) sobre una banda bajo el pecho que cierra los costados; cuello alto abierto con puente. Short de la piel recortada con abertura en cada cadera (contorno por ángulo) y cinturilla sobre la envolvente; **bajo más corto que la lámina, casi en la entrepierna** (pedido por el responsable: de y = 0,752 por dentro a 0,812 en el costado). Ribetes rojos planos que abrazan el canto, apoyados en los triángulos de la tela (`Sheet.on`); el del chaleco sigue por el cuello en una sola tira. Mangas sueltas de sección ovalada: volante en pie, globo, puño liso y dos volantes; cada tramo nace por fuera del anterior (sin huecos). Sin los pespuntes de 0,3 mm de los ribetes ni del cuello. Zonas: (0,0,0) tela, r mangas, g ribetes, b bandas, r+g puños. Mapa; formas del pecho propias. 45 800 triángulos, 5,1 MB + mapa 1,5 MB; fit_primera 0,96 s |
| Vestido blanco y negro con mangas abullonadas | Aprobado (el responsable: «perfecto») | `claude_vestido_mangas_2/`; desde `planos/fichas/vestido_mangas_2.md`. Ranura `ropa_torso`, cubre `ropa_piernas`. Peto y espalda de la piel recortada (ojiva, dos faldones que caen por fuera de la falda, sisas, tira bajo el brazo), cara de dentro solo donde se ve (`edge_sheet`); cuello mao a 9 mm de la cabeza; vivos, pespuntes y volantes de hombro (9 lóbulos y 22 frunces) que siguen a su punto de la sisa. Falda de dos paneles sobre la envolvente del vestido de mangas campana, recta bajo y = 0,80, con cinta, ribetes y 3 cruces de cordón más uno horizontal por lado. Mangas sueltas: puño fruncido, globo hasta la muñeca, volante negro y volante blanco (a ≥ 8 mm de la mano), pesos por t. Zonas: (0,0,0) falda, r mangas, g volantes, b corpiño, r+g ribetes. Mapa; formas del pecho propias. 48 900 triángulos, 5,2 MB + mapa 1,6 MB; fit_primera 0,97 s |
| Máscara de gas | Aprobada (quedan arreglos menores, los dará el responsable) | `claude_mascara/`; **una sola pieza** (ranura `accesorio`: convive con el peinado), zonas en `COLOR_0`: goma (0,0,0), cristales r = 1, filtro y válvulas g = 1, correas, placa y hebillas b = 1. Máscara: la piel de la cara que se ve de frente (sin el interior de boca y ojos), de la frente (y=1,63) a la barbilla, separada 6 mm y alisada (pasa sobre nariz y ojos); el borde baja a la piel (sello). Lentes de 4 cm con aro, filtro de 6,6 cm en la boca (mirando 25° abajo) con radios en la tapa, válvula con rejilla en cada mejilla: rígidas, siguen a su punto de la cara. Correas planas de 2 cm **pegadas al cráneo** (arriba, sobre las orejas y bajo ellas) hasta una placa detrás, con hebillas: hoy el pelo pasa por encima (ver O). Pesos y formas de la piel; cara de fuera ≥ 1,8 mm sobre la piel con cada forma. 82 formas, 10,7 MB |
| Traje espacial EVA (sin casco) | Aprobado | `claude_eva/`; como el kigurumi: **la piel entera** (salvo cabeza y cuello) copiada e hinchada, con pesos y formas por índice (sigue a cualquier edición del cuerpo), guantes (2 mm, siguen a cada dedo) y botas (1 cm, dedos alisados) en la misma pieza. Holgura: tronco 2,4 cm, brazos 2 cm, muslo 2,4 → pantorrilla 2,8 cm. **Una sola pieza** (ranura `ropa_exterior`, `cubre: ["ropa_torso", "ropa_piernas", "ropa_pies"]`), sin mochila. Cuello: anillo medido sobre el del casco de astronauta (lo alto queda dentro del anillo del casco; asoma el reborde). Relieve: anillos de las muñecas, caja de mandos (rígida) con dos tubos, cinturón con hebilla, hombreras, rodilleras, bolsillos con solapa, aros acolchados en brazos y piernas, caña de las botas. Zonas en `COLOR_0`: r = 1 gris (guantes, suelas, almohadillas, cinturón, solapas, caña), g = 1 metal (anillos, hebilla), b = 1 caja y tubos. 272 formas, 14,7 MB. En Linux se genera con `~/.venvs/gamemolde_assets/bin/python` (numpy + scipy) |
| Botas blindadas medievales | Aprobadas (rehechas con horma) | `claude_botas_medievales/`; el par en **una sola pieza**, ranura `ropa_pies` (no quita nada, ver P). Cuero: **horma propia** (`claude_zapatillas_futuristas/horma.py`, ver Q), no la piel: caña hasta 4 cm bajo la rodilla con la sección de la pantorrilla medida + 1 cm y arrugas abajo; pie a 7–9 mm, puntera 1,7 cm más larga; suela que sobresale 4 mm con tacón (igual que antes). Acero rígido con su hueso: espinillera con cresta y punta, con remaches; empeine de 3 láminas (medidos con rayos sobre la horma). Correas con hebilla: dos arriba, media caña, tobillo y bajo el pie. Zonas en `COLOR_0`: r = 1 acero, g = 1 correas, r = g = 1 hebillas y remaches, b = 1 suela. Pesos y formas de la piel cercana; hueco mínimo 3,5 mm; 27 formas, 10,3 MB |
| Guanteletes de garras de dragón | Aprobados | `claude_guanteletes/`; la piel de la mano y del final del antebrazo copiada e hinchada (pesos y formas por índice: crece con las manos), con grosor. **Más grandes que la mano**: dorso y palma 8 mm, dedos 6 mm (nunca más de 0,45 × el hueco con el dedo de al lado), puño acampanado de 2 a 3,2 cm (tapa el anillo de muñeca del EVA); surco en cada nudillo. `SIZE` escala todo lo grande a la vez. Garras rígidas con la última falange (curvadas hacia la palma; la del pulgar, hacia el índice), escudo con cresta y chevrón en el dorso (rígidos con la mano), correas en X y muñequera con bloque. Ranura `accesorio` (va encima de cualquier ropa). Zonas en `COLOR_0`: r = 1 correas y escudo, g = 1 garras. 56 formas, 5,4 MB |
| Zapatillas altas negras | Aprobadas (rehechas con horma) | `claude_zapatillas_altas/`; **horma propia** (`claude_zapatillas_futuristas/horma.py`, ver Q), no la piel: no se notan los dedos ni la curva del pie. Grandes, estilo VTuber: caña hasta 10 cm sobre el tobillo; puntera alta para asomar sobre la suela. **Suela doble** (pared de 6 cm, sube en la punta) con franja; puntera de goma en arco, en relieve con canto; lengüeta bajo los cordones que asoma sobre la boca; 7 pares de ojales de metal sobre la línea central con cordones cruzados; 2 ojales de ventilación por dentro; tira detrás. **Sin el parche de la estrella** (logotipo de una marca). Ranura `ropa_pies`, sin `cubre`. Zonas en `COLOR_0`: r = 1 goma, g = 1 cordones, r = g = 1 ojales, b = 1 franja. Pesos y formas de la piel cercana; hueco mínimo 4,9 mm; 27 formas, 8,8 MB |
| Zapatillas futuristas | Aprobadas (el responsable: «perfectas») | `claude_zapatillas_futuristas/`; **forma sacada del plano, no de la piel del pie**: horma propia (caja del pie de sección supereléptica con punta redonda y talón recto, unida en suave a una caña elíptica que se estrecha arriba), medida sobre el cuerpo solo para la holgura (hueco mínimo 6,4 mm; caña a ~1,6 cm); malla con rayos desde un eje que baja por la pierna y se curva hasta la punta. Paneles negros en relieve (1,6 mm, con canto) recortados de la horma: cuello acolchado, talón, galón lateral, ojales y dos franjas en diagonal; lengüeta con pestaña rosa, 5 pares de cordones cruzados, correa con hebilla en el tobillo. Suela de plataforma: cuña blanca con ranura, base negra con tacos que suben, puntera, franjas y planta rosas. Tirador y pestaña rosas detrás, triángulo (adorno genérico) a cada lado y en la lengüeta. Ranura `ropa_pies`, sin `cubre`. Zonas en `COLOR_0`: (0,0,0) negro, r = 1 blanco, g = 1 rosa, b = 1 metal, r = g = 1 cordones. Pesos y formas de la piel cercana; 27 formas, 10,3 MB |
| Botas futuristas | Aprobadas (el responsable: «perfectas») | `claude_botas_futuristas/`; **horma propia** (ver Q): botín con caña hasta y = 0,205 a ~1,2 cm de la pierna (tablas de las botas medievales), puntera ancha y alta; la planta de la horma sube a y = 0,019 (queda dentro de la suela). **Sin el tacón del plano** (decidido por el responsable): plataforma plana con tacos abajo y una hendidura en el arco que separa el bloque del talón. Puño de tela arrugado que tapa la boca (hueco a la pierna 5,9 mm). En relieve: banda oscura en cada lado y X delante; correa del tobillo (anillo) con hebilla y triángulo rosa; correa del empeine (relieve más alto, de suela a suela) con hebilla fuera; «///» fuera. Neón rosa: barra delante, tres tiras en el talón y cuña en el arco. Las líneas se proyectan sobre la superficie exacta de la horma (gradiente de su campo), no con los vecinos de la rejilla. Ranura `ropa_pies`, sin `cubre`. Zonas en `COLOR_0`: (0,0,0) crema, r = 1 oscuro, g = 1 rosa, b = 1 metal, r = g = 1 puño, r = b = 1 suela. Pesos y formas de la piel cercana; hueco mínimo 8,4 mm; 27 formas, 10,3 MB |
| Chaqueta cyberpunk | Aprobada | `claude_chaqueta_cyber/`; parte de la chaqueta del traje rosa (`generar_chaqueta.py`: piel copiada e hinchada, pesos y formas por índice). Corta (bajo a y = 1,06 detrás, 1,09 delante) y **abierta delante** (sin la piel de \|x\| < 7 cm; cuello, abertura y bajo son un solo borde, alisado sobre su plano). Forro rosa. Mangas globo desde el antebrazo (+6 cm) que se recogen en un puño acanalado de 6 cm con franja rosa. Capucha bajada grande, de pie alrededor del cuello, con forro rosa (sobre el arco del cuello: abierta delante). Cremalleras en los bordes; correas rosas del hombro al bajo que **cuelgan 11 cm** (hasta la cadera, decidido por el responsable) con hebilla de clip y puntera, y dos cintas detrás; cinturón en el pecho que cruza la abertura (a ≥ 8 mm de la piel con el pecho al máximo) con hebilla y dos anillas. Bolsillo cargo rígido con solapa y X en cada antebrazo; **kanji 東京** en relieve en la manga izquierda (único dibujo, decidido por el responsable). Ranura `ropa_exterior`. Zonas en `COLOR_0`: (0,0,0) negro, r = 1 rosa, g = 1 metal, b = 1 kanji, r = g = 1 puños, r = b = 1 plástico. Hueco a la piel ≥ 0,7 mm (en el borde del cuello, bajo la capucha). 257 formas, 8,4 MB |
| Alas demoníacas | Aprobadas (pendiente R: deslizadores de tamaño, ubicación y postura) | `claude_alas/`; **pequeñas** (35 cm de la espalda a la punta) y **abiertas** (decidido por el responsable): a los lados, 30° hacia atrás, plano inclinado 10°; envergadura hasta x = ±0,34. Silueta medida en el plano: base (placa hundida 1,2 cm en la espalda que sale 3 cm: asoma sobre la ropa), hueso del brazo hasta la muñeca con nudillo, borde de ataque hasta la punta y tres dedos (tubos que se estrechan); membrana con grosor y borde de salida en arcos; el ala se curva hacia atrás a la punta. Raíces en x = ±5,5 cm, y = 1,24; a 10,4 cm del brazo y 24 cm de la cabeza. Ranura `accesorio`. 100 % `UpperChest`; cada ala, entera con su raíz (36 formas), 2,0 MB. Zonas en `COLOR_0`: (0,0,0) membrana, r = 1 hueso y base. Tamaño, ubicación y postura con deslizadores: ver R |
| Nueve colas de kitsune | Aprobadas (el responsable: «perfectas»; pendientes S y T) | `claude_colas/`; del tamaño del plano (decidido por el responsable): 52–62 cm, abanico **simétrico** (decidido por el responsable: en remolino parecían girar; la de arriba recta, las de arriba y los lados caen hacia fuera, las de abajo se abren lejos de las piernas) de x = ±0,69 e y = 0,46 a 1,56, hasta 42 cm detrás. Nacen juntas en el coxis (y = 0,95, hundidas 2 cm), salen hacia atrás enseguida (hueco mínimo al cuerpo 1,2 cm) y se abren; las de abajo pasan detrás de las piernas (al andar pueden cruzarlas; ver T). **Muy fur** (decidido): núcleo en lágrima cubierto de mechones aplanados en punta hacia la punta de la cola, solapados como escamas y abiertos en la punta (borde dentado). Punta roja: zona propia, cada mechón cambia a una altura algo distinta (borde en llamas). Ranura `accesorio`. 100 % `Hips`; todas enteras con su raíz, solo las formas que mueven la raíz ≥ 8 mm (19 formas), 10,2 MB. Zonas en `COLOR_0`: (0,0,0) blanco, r = 1 rojo. Pelo suave por capas: ver S; deslizadores y movimiento: ver T |
| Bodysuit de espalda abierta | Aprobado (el responsable: «esto era lo que buscábamos») | `claude_bodysuits/` (familia de maillots: `cortes.py` es el generador, cada `generar_*.py` solo da sus cortes). **La piel recortada y separada 2,5 mm, como el bikini** (con la malla de cuerpo completo la tela hacía puente en la ingle y se iba hacia las piernas; el responsable: «pegados a la piel»): marca el cuerpo y cada vértice sigue a su triángulo de piel; bordes que bajan a la piel, sin ribete. Cuello alto (y = 1,455), manga corta (45 % del brazo), espalda abierta en óvalo (y = 1,00 a 1,36, ±11,8 cm). Abajo, por media anchura a cada altura: delante V que sube casi a la cintura (13,5 cm a y = 1,04) sin pasar al muslo; detrás **tanga** que acaba en hilo de 1,2 cm por el surco (pedido por el responsable). Ranura `ropa_torso`, `cubre: ["ropa_piernas"]`, de un color. Tela a la piel ≥ 1,9 mm (≥ 1,4 mm con cada forma); 247 formas, 8,0 MB (regenerado con `refine_near`: mismo aspecto, antes 14,1) |
| Bodysuit negro y dorado | Aprobado | `claude_bodysuits/generar_bodysuit_dorado.py`; generador de maillots (piel recortada, pegada). Manga larga hasta la muñeca, ventana redondeada en el pecho bajo el cuello (10 × 2,2 cm), delante V alta con la entrepierna estrecha (2 cm) y detrás **hilo hasta arriba** (pedido por el responsable: sube por el surco hasta y ≈ 0,93 y solo ahí se abre en un triángulo pequeño). **Cuello vuelto** holgado: la piel del cuello copiada e hinchada 1,2 cm con pliegues horizontales, borde arriba de y = 1,50 detrás a 1,44 delante (bajo la barbilla; a 9 mm de la cabeza), dos capas. En relieve dorado: franja de 2,2 cm del cuello al puño por el hombro y por fuera del brazo; triángulo y cuatro barritas en X en el pecho, triangulito a cada lado de la ventana; en la entrepierna barra, dos triángulos llenos y uno hueco. Nuevo en `cortes.py`: `refine_near` (divide solo cerca de los cortes, sin grietas: la mitad de peso), `window`, piezas extra en `build`, y el corte de abajo ya no toca los brazos. Ranura `ropa_torso`, `cubre: ["ropa_piernas"]`. Zonas en `COLOR_0`: (0,0,0) negro, r = 1 dorado. Tela a la piel ≥ 2,3 mm (≥ 1,6 mm con cada forma); 262 formas, 9,9 MB |
| Bodysuit arnés negro | Aprobado (el responsable: «perfecto») | `claude_bodysuits/generar_bodysuit_arnes.py`; generador de maillots (piel recortada, pegada). Top corto sin mangas: cuello redondo alto (plano y = 1,405 − 0,3·z, elipse ±6,8 × 7 cm), sisa honda en curva (tirante del hombro de ~4 cm). Abierto delante y detrás desde bajo el pecho (arco de y = 1,22 delante y 1,18 detrás); las aberturas se miden en **grados alrededor del eje del tronco**, así en el costado queda una tira de 3,4–4 cm (y = 1,10–1,14) que se ensancha al unirse con las piezas de abajo. Delante V alta con la entrepierna estrecha (1 cm); detrás **tanga triangular** como el plano (decidido por el responsable; se probará). **Solo las 2 hebillas de clip de los hombros** (decidido por el responsable), sobre una cinta en relieve; hembra con pestañas y macho, perfil achaflanado. Ranura `ropa_torso`, `cubre: ["ropa_piernas"]`. Zonas en `COLOR_0`: (0,0,0) negro, r = 1 hebillas, g = 1 cinta. Tela a la piel ≥ 2,4 mm (≥ 1,6 mm con cada forma); 224 formas, 10,6 MB |
| Traje rojo y azul con plumas | Aprobado (el responsable: «perfecto») | `claude_bodysuits/generar_traje_plumas.py`; generador de maillots. **Sin lo reconocible del plano** (decidido por el responsable: sin murciélagos en los muslos, espalda en U sin las formas de ala) y **sin guantes** (mangas hasta la muñeca). Maillot: cuello abierto y bajo (se ven las clavículas; plano y = 1,375 − 0,3·z, elipse ±12,5 × 10 cm), rombo en el pecho (y = 1,16–1,31, ±3 cm), espalda abierta en U hasta y = 1,02, piernas altas, detrás cubre la mitad de dentro de los glúteos. Mangas pegadas del hombro a la muñeca (la misma tela, otra zona). **Medias** hasta el tobillo: otra capa, la piel sacada 1,2 mm por su normal **sin «tela tensa»** (alisada, la piel asomaba), sube por debajo del maillot. Maillot y medias **de una cara** (sin grosor: los bordes bajan a la piel; de 18 a 9 MB). **Cuello de plumas** «bien fur»: 6 filas por hombro (138 plumas, hojas en punta con borde dentado y giro), las de fuera largas y más caídas (forma de ala), ×0,8 del plano (pedido por el responsable); cada pluma rígida con la piel de su raíz (formas ≥ 6 mm). Sin banda en la nuca (quitada por el responsable: el cuello, libre detrás). Nuevo en `cortes.py`: rango de alturas y separación propios (`sheet`), zona por vértice (`zone_of`), tela de una cara (`thick=False`) y `min_move` (también en `bk.write`). Ranura `ropa_torso`, `cubre: ["ropa_piernas"]`. Zonas en `COLOR_0`: (0,0,0) maillot, r = 1 mangas, g = 1 medias, b = 1 plumas (las medias de otro color, con G). Tela a la piel ≥ 1,8 mm (≥ 1,3 mm con cada forma); medias ≥ 1,1 mm (≥ 1,0 mm); 254 formas, 7,7 MB |
| Top blanco con bodysuit arnés | Aprobado (el responsable: «perfecto») | `claude_bodysuits/generar_top_arnes.py`; generador de maillots, todo en la misma tela (de una cara). Top corto blanco: cuello redondo de canalé negro (2,2 cm), bajo en arco (y = 1,18 delante, 1,165 detrás). **Mangas globo como el plano**: la tela hinchada desde un eje del brazo suave (codo redondeado), hasta 6 cm en el antebrazo, como desplazamiento alisado sobre la malla (sin pliegues en el codo), sin acercarse al costado, recogida en un puño de canalé negro; en los bordes vuelve a la piel. Tiras blancas de 2,4 cm del top a una anilla delante (y = 0,972) y otra detrás (0,985). Abajo, negro: V delante con la entrepierna estrecha y dos tiras de la anilla a sus esquinas; tira por la cadera a cada lado; detrás **hilo delgadito** (9 mm) por el surco hasta la anilla y dos tiras a la cadera (decidido). Todas las tiras **pegadas a la piel** (decidido) y medidas como curvas sobre la piel (rayos desde el eje del tronco). En relieve (apoyado con rayos desde el eje del brazo): dos bandas por manga con anilla en D, dos **cintas que cuelgan** hasta 20 y 13 cm más allá de la muñeca (decidido: se quedan; hoy rígidas, ver U), franja en el antebrazo y dos zarpazos a cada lado del pecho. Nuevo en `cortes.py`: `refine` con campo propio (divide otra vez solo cerca de las tiras estrechas) y `shape` (cambia la tela antes de escribirla). Ranura `ropa_torso`, `cubre: ["ropa_piernas"]`. Zonas en `COLOR_0`: (0,0,0) blanco, r = 1 negro, g = 1 metal. Tela a la piel ≥ 0,8 mm (≥ 0,3 mm con cada forma); 250 formas, 9,1 MB |
| Jersey corto rosa con body crema | Aprobado (el responsable: «magnífico») | `claude_bodysuits/generar_jersey_rosa.py`; generador de maillots, **sin los dibujos del plano** (decidido). Body crema de una cara, pegado a la piel: delante V alta con la entrepierna estrecha (1,4 cm), detrás **tanga delgada** (pedido por el responsable): hilo de 1,2 cm que se abre en triángulo bajo la cintura (y ≈ 0,85–0,89). Ribete rosa en las piernas (zona por vértice), rayas en relieve en los costados y en la entrepierna. **Jersey corto holgado como el plano** (decidido): otra capa de piel con grosor, holgura de 1,1 cm por la normal, delante cae recto desde el pecho, alisado (no se marcan los pezones); bajo recto y suelto en y = 1,115. Mangas globo (más grandes que las del top blanco) con puño de canalé y dos rayas crema en relieve; dos franjas crema en curva por fuera de cada manga; paneles crema en los hombros. Cuello alto de canalé doblado (dos capas; a 7,3 mm de la cabeza). Ranura `ropa_torso`, `cubre: ["ropa_piernas"]`. Zonas en `COLOR_0`: (0,0,0) rosa, r = 1 crema. Tela a la piel ≥ 2,3 mm (≥ 2,0 mm con cada forma); jersey ≥ 1,5 mm en reposo, conocido: hasta 2,2 mm dentro de la piel en el pliegue de la axila con 5 formas extremas (peor `back_width_incr`); 262 formas, 12,7 MB |
| Cola de tiburón | Aprobada (el responsable: «perfecto»; pendiente V) | `claude_cola_tiburon/`; mediana, ~65 cm por su eje (decidido por el responsable): 45 cm de cuerpo y 20 cm de aleta. Nace en el coxis (y = 0,95, hundida 2 cm), sale hacia atrás y algo hacia arriba y cae en **curva en S como el plano** (decidido); la aleta del final, en media luna (34 cm de envergadura), cuelga a la altura de las corvas (y = 0,52), abierta a los lados y de cara atrás, como las vistas de frente y espalda del plano (de perfil se ve de canto). Sección aplastada de lado (13,6 × 11,6 cm en la raíz, 3,6 × 2,8 cm en el pedúnculo). Lomo por fuera de la curva, tripa clara por dentro. Aleta dorsal pequeña (6,5 × 5,8 cm; la mitad de la primera, pedido por el responsable), dos pares de aletas a los lados y **3 branquias en relieve** por lado (decidido). Aletas como láminas con grosor, cerradas en el borde. Ranura `accesorio`. 100 % `Hips`; entera con su raíz (19 formas), hueco mínimo al cuerpo 7,3 cm, 1,8 MB. Zonas en `COLOR_0`: (0,0,0) lomo, r = 1 tripa (y el borde de atrás de la aleta), g = 1 branquias. Vida (deslizadores y vaivén): ver V |
| Guanteletes medievales articulados | Aprobados (el responsable: «perfecto») | `claude_guanteletes_medievales/`; usa el guante de los de dragón (`claude_guanteletes`, sus medidas cambiadas desde fuera). **Más grandes que la mano y que los de dragón** (pedido por el responsable). Guante de cuero oscuro debajo (dorso 10 mm, dedos 6 mm; bajo el puño, pegado): se ve en la palma y entre las placas. Acero: una placa curva por falange (±100° alrededor del dorso, medida sobre el cuero + 1,2 mm, 1,8 mm de grosor), **rígida con su hueso** (articulada; formas de la piel del dedo), la de la punta cerrada en cúpula, 2 remaches por placa salvo en la punta; el dorso del pulgar, girado hacia fuera. Placa del dorso y placa de los nudillos (encima), rígidas con `Hand`. Puño de **4 láminas** que se solapan (la del codo, encima) de la muñeca (t = 0,99) a media antebrazo (t = 0,42), en elipse que envuelve el antebrazo con el guante (+5 mm en la muñeca, campana hasta +18 mm), 2 remaches por lámina. Ranura `accesorio`. Zonas en `COLOR_0`: (0,0,0) acero, r = 1 cuero. Hueco mínimo entre placas de dedos vecinos 0,6 mm; 58 formas, 10,7 MB |
| Armadura modular | Aprobada (el responsable: «perfecto») | `claude_armadura_modular/`; **3 piezas en un pack** (decidido: excepción a la regla 5), cada una con su generador; `pack_modular.py` junta las fichas en el `pack.json`. **Asimétrica como el plano** (decidido): hombrera y pierna blindada en el lado izquierdo del personaje. (1) **Body azul con mallas** (`generar_body.py`, ropa_torso, cubre ropa_piernas): generador de maillots, de una cara; paneles marrones en los costados, mangas marrones hasta la muñeca, ribete; bordes de color **cortados por su línea** (`zonas.py`, nítidos); dos aberturas bajo el pecho, las mismas que las del peto (`pack_modular.HOLE`: se ve la piel, decidido); cinturón sobre la tela (detrás hace puente) con hebilla; mallas con pie (otra capa, 1,2 mm). 256 formas, 8,9 MB. (2) **Chaqueta corta de cuero** (`generar_chaqueta.py`, ropa_exterior): bolero abierto delante, manga corta, la piel + 6 mm alisada con 2 mm de grosor; collarín y 4 correas con hebilla (sacadas por encima de la tela: alisar una línea sobre una curva la mete dentro). 96 formas, 4,7 MB. (3) **Acero** (`generar_acero.py`, accesorio): peto (piel + 8,5 mm, bajo la chaqueta, copas abiertas, cordón de cuero en el borde y reborde en las aberturas), hombrera en cúpula medida desde el hombro sobre la chaqueta (cúpula + 3 láminas abiertas hacia el cuello, cresta), brazales (las láminas de los guanteletes medievales), escarcela, quijote con arista, rodillera con hexágono de cuero, greba entera y escarpe de 4 láminas; cada placa, una rejilla alrededor del eje de su miembro con el radio medido sobre la piel. Acero a la piel ≥ 3,2 mm; 179 formas, 12,8 MB. Zonas en `COLOR_0` de cada pieza en su cabecera. Falta del plano: ligueros del cinturón a las mallas; las correas de delante de la chaqueta no llegan al peto (~3 cm). Pack de ~26 MB: el editor necesita `ulimit -v 8000000` |
| Bomber verde con top y shorts | Aprobado (el responsable: «perfecto») | `claude_bomber/`; **3 piezas en un pack** (prendas modulares, como la armadura); `pack_bomber.py` junta las fichas. (1) **Bomber verde** (`generar_bomber.py`, ropa_exterior): como el jersey rosa (`jr.drape`, ejes de los brazos), corta a la cintura (y = 1,00), **abierta delante como el plano** (bordes y bajo sueltos, cuello pegado); **ancha** (pedido por el responsable): tronco +3,4 cm, abombada 1,2 cm sobre la cinturilla, **mangas anchas** de 5 a 7 cm alrededor del brazo con el puño de canalé pegado; cinturilla de canalé; grosor 2,5 mm con **forro negro** dentro (se ve por la abertura); cuello de canalé alto abierto delante (rayos al cuello, como el cuello alto del jersey); cremallera en cada borde; franjas verde oscuro en el pecho derecho, bolsillo con cremallera en el izquierdo, bolsillo con cremallera, tapeta y lengüeta naranja en la manga izquierda. Sin el acolchado en rombos del forro. 205 formas, 9,1 MB. (2) **Top negro** (`generar_top.py`, ropa_torso, no quita los shorts): generador de maillots, cuello redondo alto, sisas de nadadora, bajo el pecho, alisado; 224 formas, 3,1 MB. (3) **Shorts de ciclista negros** (`generar_shorts.py`, ropa_piernas): la piel + 1,8 mm de la cintura (talle alto) a medio muslo, cinturilla y bajos en relieve; 83 formas, 1,1 MB. Zonas en `COLOR_0` de cada pieza en su cabecera |
| Shorts negros deportivos | Aprobados (el responsable: «perfecto») | `claude_shorts/`; **una sola pieza** (ranura `ropa_piernas`), pack `claude_shorts`. Cortos como el plano y con el lazo colgando (decidido por el responsable): la piel recortada de la cintura (y ≈ 0,97) al bajo (y = 0,75, la entrepierna está en ~0,78), ceñidos hasta y = 0,90 y holgados hacia el bajo (4 mm por dentro, 11 mm por fuera del muslo), alisados y con grosor de 1,5 mm. Abertura redonda en cada costado (8,5 cm de alto) (sin forro: quitado por el responsable). Cinturilla fruncida de 3,5 cm con el borde enrollado; ribete de cordón en el bajo y lazo delante con cabos de 7,5 cm y puntas (zona r; puntas, b). 1,15 + 0,84 MB (mapa del cuerpo, `comparar_mapa` en TODO BIEN) |
| Pantalón cargo futurista | Aprobado (el responsable: «bien») | `claude_cargo/`; **una sola pieza** (ranura `ropa_piernas`), pack `claude_cargo`. Muy holgado como el plano, con rodilleras y correas fijas colgando (decidido por el responsable; físicas: ver W). La piel de la cintura (y = 1,005) al tobillo, subdividida e hinchada desde el eje de cada pierna (globo de 6,5 cm en el muslo y 8 cm abajo; por dentro, el 45 %; perneras a ≥ 6 mm de x = 0), recogida en la rodilla, pliegues en diagonal y recogido sobre el puño. Cinturilla ancha con ribetes dorados, trabillas, pestaña y bragueta con botones; bolsillos cargo con solapa ribeteada; bolsillos de ribete detrás; líneas doradas; rodilleras rígidas (siguen a la piel de la rodilla) con su correa; puño con cremallera. Zonas: tela; r dorado; g rodilleras y botones; b correas y trabillas. 3,66 + 2,75 MB (mapa, `comparar_mapa` en TODO BIEN) |
| Pantalón cargo táctico | Aprobado (el responsable: «perfecto») | `claude_cargo/generar_cargo_tactico.py` (usa `generar_cargo.py`); **una sola pieza** (ranura `ropa_piernas`), pack `claude_cargo_tactico`. **Sin figuras, flores ni dibujos** y bordes lisos (pedido por el responsable): cortes por geometría, dobladillo de cordón en las aberturas, cremalleras como cintas rectas. Decidido: chaqueta atada fija, sin paño, aberturas con tela oscura lisa. Pantalón holgado (hasta 6 cm), paneles en diagonal (escalón de 1,5 cm), 2 aberturas en lente por pierna con tela oscura debajo (al 88 % de la altura de la tela), bolsillo con cremallera en diagonal, cremalleras en muslo y pantorrilla, puño con correa y hebilla. Pantalón de una cara (sus bordes quedan tapados) salvo junto a las aberturas. Chaqueta: envuelve la cadera (lisa, radio del cuerpo alisado), forro oscuro, cae más detrás; mangas colgando; cinturón con hebilla y cinta en bucle. 45,8 mil vértices: `fit_primera_s` 0,965 (máx. 1 s). |
| Mono corto utilitario | Aprobado (el responsable: «aprobado») | `claude_mono/generar_mono_corto.py` (pack `claude_mono`, `build()` reutilizable para el mono largo); **una sola pieza** (ranura `ropa_torso`, cubre `ropa_piernas`). Generador de maillots (ceñido, de una cara): manga corta (t = 0,45) y pernera corta (t = 0,36, perpendicular al muslo) con puño gris vuelto; paneles verdes delante y detrás cortados por su línea (`zonas.py`); cuello alto liso con el interior verde (el del jersey rosa); cremallera recta por el centro hasta lo alto del cuello; correas sobre los hombros con parches rojos; bolsas en las caderas, sólidas (contorno curvo extruido en un solo marco, cantos redondeados) con solapa, botón y parche rojo; pestaña roja en cada pernera. Zonas: tela negra; r rojo; g verde; b gris; (1,0,1) correas, bolsas y cremallera. 1,66 + 1,25 MB (`comparar_mapa` en TODO BIEN, `fit_primera_s` 0,81) |
| Mono largo utilitario | Aprobado (el responsable: «perfecto»; mangas rehechas según el plano) | `claude_mono/generar_mono_largo.py` (usa el del mono corto), en el pack `claude_mono`; **una sola pieza** (ranura `ropa_torso`, cubre `ropa_piernas`). Mono verde ceñido hasta el tobillo (generador de maillots) con paneles de otro verde cortados por su línea; torera blanca corta (se separa del mono, no solo de la piel) con cuello alto liso y pestaña. **Mangas como el plano** (pedido por el responsable: «fíjate en el plano»): la manga es la misma tela que la torera desde el hombro (sin costura en el brazo), ancha (radio 7 cm, impuesto tras alisar: alisar el vector la encogía), con bolsillo bajo el hombro; bajo el codo, banda naranja que tapa la unión y puño ancho (8–9 cm) que **pasa 4,5 cm de la punta de los dedos**, con el borde de dentro naranja y parche ovalado; sin meterse en el tronco. Piezas en L en las caderas. Fijas: físicas pendientes (X). Bajo la torera y las mangas el mono se recorta (no se ve) para que el ajuste quepa en 1 s (`fit_primera_s` 0,956). En reposo asoman 22 puntos de cada mano (el pulgar). Zonas: tela verde oscuro; g verde claro; b blanco; r naranja. |
| (siguiente) | — | — |

## Pendiente: se hace en el propio asset (sin tocar el núcleo)

### C. Falda: pesos de piernas para que sea funcional

Hoy va rígida con la cadera (ya se adapta al cuerpo: hecho el 2026-11-23).
- **Pesos**: arriba 100 % `Hips`; hacia el bajo, mezcla gradual con `LeftUpperLeg` / `RightUpperLeg` según el
  lado, y los pliegues del centro (delante y detrás) repartidos entre los dos muslos, para que se mueva al
  andar sin partirse entre las piernas. Máximo 4 influencias y suma 1.
- Riesgo que queda: con la pierna muy levantada («Atacar», sentarse) el muslo atravesará la tela; sin
  físicas no se evita del todo.
- Si se pasa a la ranura `ropa_piernas`, decidir antes qué hacer con los shorts (lo decide el responsable).

### J. Kigurumi: pesos para que se mueva sin rasgarse (pedido por el responsable; no hecho)

Hoy cada vértice lleva los pesos y las formas del vértice de piel del que sale. Con 3,5–6,5 cm de holgura eso falla
al animar: la tela lejos de la piel gira como si estuviera pegada al hueso. Riesgos y arreglo, todo en
`generar_kigurumi.py`:
1. **Entrepierna (se rasga al abrir las piernas)**: como en el qipao y la falda (C), el centro (|x| < 5 cm,
   y = 0,75–0,92) se reparte entre `Hips` y los dos `UpperLeg` (más `Hips` cuanto más al centro). Así, al abrir las
   piernas, la tela se estira en vez de partirse.
2. **Axilas e ingles (picos y pliegues)**: difuminar los pesos sobre la malla (media con los vecinos, 10–20 pasadas,
   y después volver a 4 influencias que sumen 1) solo en las zonas de la articulación: axila (`UpperChest`,
   `Shoulder`, `UpperArm`) e ingle (`Hips`, `UpperLeg`). Lo demás no se toca, para que la manga y la pernera no pierdan
   su forma.
3. **Codo y rodilla (la parte de dentro se mete en el brazo o la pierna al doblar)**: en el antebrazo y la
   pantorrilla, que pesen más `LowerArm` y `LowerLeg` (el abombado sigue al hueso de abajo) y la transición sea corta
   en el codo y la rodilla. Sin físicas no se evita del todo con el codo o la rodilla muy doblados: se acepta.
4. **Prueba**: una captura en las poses del programa (andar, «Atacar», sentado si la hay) y la medida por pose de
   cuántos vértices del kigurumi quedan dentro de la piel (como `check_shapes` del traje). Antes y después del
   cambio, para ver que mejora.

### L. Leotardo: delante más «bikini» (pedido por el responsable; hecho el 2026-11-27: la tela es la piel y se corta por el peso de pierna)

Delante la tela todavía se va hacia el muslo: el corte se hace en la vista de frente, (|x|, y), y la cara delantera
del muslo junto a la ingle (|x| = 0,04–0,10, y = 0,80–0,90) queda por encima de la línea, así que la tela pasa al muslo.
Arreglo en el asset: cortar por el **pliegue de la ingle del cuerpo**, no por una línea en la vista de frente. Por
ejemplo, quitar delante donde la piel más cercana pesa más de `UpperLeg` que de `Hips` (el pliegue sale solo y sigue
al cuerpo), o medir el pliegue en la piel y usarlo como línea. Detrás se queda como está (aprobado). Comprobar con
capturas de frente y de tres cuartos que delante solo cubre la ingle hasta la entrepierna.

### N. Pasar a una sola pieza con zonas de color (pedido por el responsable; no hecho)

Según la receta (paso 5), cada asset va en un solo `.glb` con sus partes como zonas en `COLOR_0`. Estos se hicieron con
piezas aparte y hay que fundirlas (en su generador; mismas formas y pesos, que ya son comunes):
- **Casco de astronauta**: carcasa (0,0,0), metal r = 1, acolchado g = 1, visor b = 1. Una sola pieza en la ranura
  `pelo`. Ya no harán falta los «conjuntos» de G: «sin visor» sería una segunda pieza sin la zona del visor.
- **Orejas de gato** y **orejas de conejo**: orejas (0,0,0), interior r = 1.
- **Sombrero de bruja**: sombrero (0,0,0), cinta r = 1, hebilla g = 1.
- **Gorra plana** (holgada y ajustada): gorra (0,0,0), GM r = 1.
Comprobar después que el pack carga y se ve igual (capturas solo para comprobar) y actualizar su línea en la tabla.

### Q. Rehacer todo el calzado con la horma de las zapatillas futuristas (pedido por el responsable; hecho y aprobado)

Las botas medievales y las zapatillas altas negras copian la piel del pie y la hinchan: se notan los dedos y la curva del pie. Rehacerlas con el método de `claude_zapatillas_futuristas/generar_zapatillas_futuristas.py`: horma propia sacada del plano (`field`: caja del pie supereléptica + caña elíptica, unión suave), malla con rayos (`rays`, `cast`), medida sobre el cuerpo solo para la holgura (`check_fit`), paneles recortados de la horma (`panels`) y suela por contorno (`Outline`). Cada una con sus perfiles (`PZ`, `PW`, `PC`, `PT`, caña y boca) según su plano; las botas, con la caña hasta bajo la rodilla. Lo mismo para todo calzado nuevo. Pesos y formas, de la piel cercana, como ahora.

Hecho el 2026-11-27: la horma está en `claude_zapatillas_futuristas/horma.py` (clase `Horma`: perfiles del pie, caña por tablas de altura, arrugas opcionales); las futuristas la usan sin cambiar su forma. Botas y zapatillas altas rehechas (las piezas, apoyadas en la horma); a las zapatillas altas, la suela doble (pedido por el responsable), a las botas no.

### Y. Mono largo: mangas unidas a la torera (visto por el responsable; hecho el 2026-11-29)

Las mangas eran dos mallas (manga corta de la torera y tubo ancho pegado a media altura del brazo). Rehecho según el
plano: la manga es la torera hasta pasado el codo y la banda naranja tapa la unión con el puño ancho.

## Pendiente: requiere tocar el núcleo (proponer a quien lleva el proyecto)

### A. Cambiar sola de holgada a ajustada según el pelo

Hoy las piezas solo se excluyen por ranura o con `cubre`; no hay variantes condicionales.
Propuesta: un campo en `pack.json`, por ejemplo `"variante_sin_pelo": "gorra_plana_ajustada"`, y que
`body_view.gd` (`set_piece`) cambie a esa variante cuando no hay pieza en la ranura `pelo`, y vuelva a la
holgada al poner pelo. Pequeño, pero es código del programa.

### B. Esconder el pelo bajo la gorra (la solución buena)

Al ponerse la gorra, el pelo que queda por encima de la banda se aplasta hacia dentro, justo bajo la tela
(lo de abajo —melena, coleta, flequillo— no se toca), como hace una gorra de verdad.
- Ventajas: el pelo deja de atravesar la copa y la gorra puede ir siempre ajustada (sin flotar ni variantes;
  haría innecesario A).
- Debe hacerse en CPU (en la malla del pelo, en el espacio del hueso `Head`), no en el shader: el `.glb`
  exportado también tiene que salir con el pelo aplastado.
- Datos: la gorra declara su volumen interior (banda y copa) en `pack.json`; el pelo se ajusta al ponerla o
  quitarla y al cambiar formas.
- Peinados extremos (afro, moños altos): aun aplastados quedarían raros; para esos, ocultarlos
  (`cubre: ["pelo"]` solo en ese caso, o una lista de excepciones).

### D. `cubre` en piezas de la ranura `accesorio` (casco) — resuelto de otra forma (2026-11-29)

Hecho con una ranura nueva, `cabeza` (en `PackLibrary.SLOTS` y `BodyView.LAYERS`): los cascos van ahí con
`cubre: ["pelo"]`, quitan el peinado y no reciben la física ni el brillo del pelo (solo son para la ranura `pelo`; en
`pelo`, el casco felino v2 colgaba más de 7 cm y le salían cadenas). Lo de abajo queda como historia.

`body_view.gd` (`set_piece`) solo busca conflictos si la ranura **no** es `accesorio`, así que un accesorio con
`cubre: ["pelo"]` no quita el peinado (y ponerse un peinado después sí quita el accesorio). Por eso la carcasa del casco
va hoy en la ranura `pelo`. Arreglo: comprobar `cubre` también en los accesorios (lo de «varios a la vez» solo vale
entre accesorios). Después, la carcasa vuelve a `accesorio` con `cubre: ["pelo"]` (también serviría para B).

### E. Visor transparente (casco)

El shader de piezas es opaco y de un color. Para un cristal haría falta transparencia por pieza (p. ej.
`"opacidad": 0.35` en `pack.json`, con `ALPHA`, sin contorno y sin escribir profundidad) y que el `.glb` exportado la
lleve (`alphaMode: BLEND`). Entonces se añade una tercera variante del visor: cristal.

### F. Ajuste afín de piezas rígidas (peso del casco)

Las 32 formas del casco solo son una escala y un desplazamiento por ejes de la caja de la cabeza (cómo se calculan:
`shape_fields` y `deltas` en `generar_casco.py`). Si el núcleo hiciera ese cálculo al cambiar las formas (p. ej.
`"ajuste": "caja_cabeza"` en `pack.json`), el casco no necesitaría formas: de 8,3 MB a ~0,6 MB. Valdría para gafas, cascos
y otros accesorios rígidos.

### G. El casco como una sola pieza con varios colores (decidido por el responsable)

Forma final: **dos opciones, «con visor» y «sin visor»**, y las dos llevan siempre el metal y el acolchado. Hoy no se
puede: cada pieza pinta un solo color (`set_piece` pone el mismo en `skin_color` y `garment_color`), así que van como
4 piezas que se ponen una a una. Dos caminos en el núcleo:
- **Varios colores por pieza**: zonas por color de vértice (el shader ya mezcla dos con `COLOR`; harían falta tres o
  cuatro: carcasa, metal, acolchado, visor) y `"colores": ["carcasa", "metal", …]` en `pack.json`. El generador
  fundiría las piezas en una y pintaría cada zona.
- **Conjunto**: un campo de grupo en `pack.json` (p. ej. `"conjunto": ["casco_astronauta_metal", …]`) para poner y
  quitar las piezas a la vez; «con visor» y «sin visor» serían dos conjuntos.

### H. Tamaño ajustable de los tentáculos (pedido por el responsable; no hecho)

Un deslizador «Tamaño» propio de la pieza (p. ej. de ×0,5 a ×1,5). Cómo:
1. **Asset**: `generar_tentaculos.py` añade dos formas propias, `tentaculos_mas` y `tentaculos_menos`: cada vértice se
   aleja o se acerca a la raíz de su tentáculo (delta = (p − raíz) × 0,5). Las raíces ya las calcula (`root_point`).
   Así crecen desde la espalda, sin despegarse de ella.
2. **Núcleo**: hoy `ShapeWeights.apply` pone a 0 toda forma de la pieza que el cuerpo no tiene, así que una forma propia
   no se puede mover. Hace falta: (a) un campo en `pack.json`, p. ej. `"deslizadores": [{"id": "tamano", "nombre":
   "Tamaño", "decr": "tentaculos_menos", "incr": "tentaculos_mas", "neutro": 0.5}]`; (b) que `apply` respete esas
   formas y la interfaz muestre el deslizador cuando la pieza está puesta; (c) guardarlo en el proyecto (`project_file`)
   y que el `.glb` exportado salga con ese tamaño.
3. Otra vía sin formas: escalar cada tentáculo en CPU alrededor de su raíz (raíces en `pack.json`). Pesa menos, pero
   es más código en el núcleo.
- Las formas del cuerpo (que mueven la raíz) y el tamaño se suman: con tamaños extremos y cuerpos extremos, la raíz
  puede asomar unos milímetros (está hundida 2 cm).
- Peso: hoy 10,9 MB por las 42 formas densas; F (ajuste sin formas) también le valdría (cada tentáculo es rígido).

### I. Movimiento propio de los tentáculos (pedido por el responsable; no hecho)

Un ondular suave **siempre puesto y sin controles** (no se puede cambiar ni quitar desde la interfaz). La vía simple, sin
huesos nuevos, es mover los vértices en el shader:
1. **Asset**: `generar_tentaculos.py` guarda por vértice, en `TEXCOORD_1` (UV2), `s` (0 en la raíz, 1 en la punta;
   las ventosas, la `s` de su anillo) y la fase de su tentáculo (una distinta para cada uno, para que no se muevan a la
   vez). Lo demás no cambia.
2. **`pack.json`**: `"movimiento": "ondular"`, sin parámetros: amplitud y velocidad fijas en el núcleo, para que no se
   puedan tocar. Sugerencia de partida: desplazamiento = 0,03 m × s² × sin(1,2 · TIEMPO + fase + 4 · s), hacia arriba y un
   poco hacia atrás en el espacio del hueso; la raíz (s = 0) no se mueve, así que no se despega de la espalda.
3. **Núcleo**: si la pieza trae `movimiento`, `BodyMaterial` usa una variante del shader con ese desplazamiento en
   `vertex()`, y `outline.gdshader` hace lo mismo (si no, el contorno se queda quieto). Hay que comprobar en Godot 4.7
   en qué espacio llega `VERTEX` en una malla con piel, para que el desplazamiento siga al hueso al animar.
4. **Exportar**: un shader no viaja en el `.glb`; el exportado sale quieto (en la pose de reposo). Que se mueva también
   en el juego exige la otra vía: 4–6 huesos por tentáculo, colgados de `UpperChest`, y una animación en bucle dentro del
   `.glb`. Eso rompe la regla de los 53 huesos del `CLAUDE.md`, así que la decide el responsable.
- Pausa: si se quiere quieto en las capturas y miniaturas, que el núcleo lo pare ahí (no el usuario).

### K. Kigurumi: movimiento y peso de los pompones (pedido por el responsable; no hecho)

Las orejas se quitaron; quedan los cordones con pompones, hoy rígidos con el pecho. Para que cuelguen y se balanceen:
1. **Asset**: cada cordón con su cadena de huesos propios (3; el pompón, en el último), colgada de `Neck` o
   `UpperChest`. Nombres con `x_` (por ejemplo, `x_cordon_l_01`…`x_cordon_l_03`). Pesos rígidos por tramo y suaves
   entre tramos.
2. **`pack.json`**: el campo `fisica`, que ya existe en el formato (`ruta/ARQUITECTURA.md` §6), una cadena por cordón:
   `{"raiz", "fin", "rigidez", "arrastre", "gravedad", "radio"}`. De partida: rigidez baja y gravedad alta (péndulo).
3. **Núcleo**: hoy solo comprueba que `fisica` sea una lista. Falta crear, para cada cadena, un
   `SpringBoneSimulator3D` (apuntado en `IDEAS.md` para las coletas), con el pecho como colisionador (`radio`), para
   que los pompones no atraviesen el cuerpo. Primero hay que comprobar su API en Godot 4.7.
4. **Riesgos**: (a) huesos extra frente a la regla de los 53 huesos del `.glb` exportado (`CLAUDE.md`): lo decide el
   responsable (exportarlos aparte o fijar la pose); (b) sin colisionador, el pompón entra en el pecho: el `radio` es
   obligatorio; (c) en Android, coste de la simulación: limitarla a estas cadenas.
- Vía corta sin núcleo nuevo: un vaivén en el shader, como en I (no tiene peso real ni choca, pero no añade huesos).

### M. Contorno en los bordes de la ropa pegada a la piel (visto con el bikini; no hecho)

En los bordes de la tela pegada a la piel, el contorno negro (`outline.gdshader`, malla invertida empujada en pantalla)
se mezcla con la piel y, según el ángulo, el borde sale dentado o se cuela el color de la piel. En el asset ya se hizo
lo posible: la tela baja hasta la piel en los bordes, sin ribete. El arreglo es del shader del contorno (por ejemplo,
empujar también en profundidad o no dibujarlo donde la pieza toca la piel). De momento no molesta (el responsable).

### O. Máscara de gas: correas sobre el pelo (decidido por el responsable; no hecho)

Hoy las correas van pegadas al cráneo y el peinado las tapa (se aceptó así para que la máscara quede bonita y en una sola
pieza). La forma correcta: que las correas vayan **por encima del pelo**, aplastándolo bajo ellas, como la gorra con B
(el pelo bajo la correa se hunde hasta justo debajo de ella, en CPU y en el espacio de `Head`). Cuando B exista, las
correas pasan a ir a 2–3 mm del pelo aplastado. Necesita el núcleo.

### P. Botas con pantalón holgado: la pernera dentro de la bota (decidido por el responsable; no hecho)

Hoy las botas (`ropa_pies`) no quitan nada y un pantalón holgado (`ropa_piernas`) asoma a través de la caña. La forma correcta:
cuando se llevan los dos, la pernera se estrecha por debajo de la boca de la caña hasta quedar dentro de la bota (en CPU, como
la gorra con B: los vértices de la pernera bajo la boca se acercan a la piel hasta 2–3 mm menos que el cuero). Necesita el núcleo.

### R. Alas demoníacas: tamaño y ubicación con deslizadores (pedido por el responsable; no hecho)

Hoy salen pequeñas (~35 cm cada una) y fijas. Se quieren deslizadores propios de la pieza, visibles cuando está puesta:
- **Tamaño**: un deslizador que las agranda y las encoge (p. ej. de ×0,5 a ×2), creciendo desde su raíz.
- **Ubicación**: sus propios deslizadores para moverlas por la espalda (p. ej. altura, separación entre las dos y
  cuánto se hunden o salen), sin despegarse del cuerpo.
- **Postura**: hoy van abiertas (decidido por el responsable). Un deslizador para abrirlas y plegarlas, o huesos propios
  (base, muñeca y dedos de cada ala) para posarlas y animarlas; con huesos, el `.glb` exportado los llevaría colgando de
  `UpperChest`.
Cómo: lo mismo que H (deslizadores de la pieza en `pack.json`, que el núcleo respete, la interfaz muestre y el proyecto
guarde). Para el tamaño, formas propias `alas_mas` / `alas_menos` (cada vértice se aleja o acerca a la raíz de su ala) o
escala en CPU. La ubicación cabe mejor en CPU: mover cada ala rígida (son 100 % `UpperChest`) y volver a apoyar la raíz
en la piel de su nuevo sitio. Necesita el núcleo.

### S. Pelo suave por capas («shell fur») para las colas y lo peludo (idea propuesta; no hecho)

Hoy el «fur» de las colas es pelo esculpido (mechones de geometría): da la silueta, pero no el pelo suave ni el
degradado blanco → rojo del plano (las zonas son de un color). La mejora, en el núcleo: un shader de pelo por capas
(la pieza se dibuja N veces, cada capa algo hinchada por su normal, y en cada una solo se ven los «pelos» de una textura
de ruido, más finos hacia fuera), con el color de la raíz a la punta por la coordenada a lo largo de la cola (o un
`COLOR_1`). Va encima del pelo esculpido. Coste: N pasadas de dibujo; en PC bien, en Android con pocas capas o sin
ellas. Necesita el núcleo (shader, material por pieza y una textura de ruido con licencia limpia o generada).

### T. Nueve colas: deslizadores y movimiento predefinido (pedido por el responsable; no hecho)

- **Deslizadores**, como las alas (R): tamaño (crecen desde la raíz) y ubicación en el cuerpo.
- **Movimiento predefinido** (no lo controla el usuario): un vaivén propio en bucle, cada cola con su fase, que se ve
  en el editor y sale con el personaje (huesos propios de cada cola colgando de `Hips` con su animación, o un
  movimiento en el shader de vértices). Como I con los tentáculos. Las de abajo pasan por detrás de las piernas: con
  el movimiento, que se aparten de ellas al andar. Necesita el núcleo.

### U. Top blanco con arnés: físicas o huesos en las cintas de las mangas (pedido por el responsable; no hecho)

Hoy las dos cintas de cada manga (de la anilla en D a 20 y 13 cm más allá de la muñeca) van rígidas: lo de la manga con la
piel del antebrazo y lo que cuelga, en vertical en la pose de reposo; al mover el brazo no caen. Como K (pompones):
1. **Asset**: cada cinta, desde la muñeca, con su cadena de huesos propios (3–4, `x_cinta_l_01`…), colgada de `LeftLowerArm` /
   `RightLowerArm`; pesos rígidos por tramo y suaves entre tramos.
2. **`pack.json`**: `fisica`, una cadena por cinta (rigidez baja, gravedad alta, `radio` del antebrazo y la mano para que
   no los atraviesen).
3. **Núcleo**: `SpringBoneSimulator3D` por cadena (ver K, 3). Mismo riesgo de los 53 huesos (K, 4a): lo decide el responsable.
- Vía corta sin núcleo nuevo: vaivén en el shader (como I), sin peso real.

### V. Cola de tiburón: darle vida (pedido por el responsable; no hecho)

Como las alas (R) y las nueve colas (T): hoy va rígida con `Hips`, en curva en S fija.
- **Deslizadores**: tamaño (crece desde la raíz) y ubicación en el cuerpo.
- **Movimiento predefinido** en bucle: vaivén de lado a lado de la aleta del final, como nada un tiburón (cadena de huesos
  propios de la raíz a la aleta, o shader de vértices como I). Necesita el núcleo.

### W. Pantalón cargo: físicas en las correas que cuelgan (pedido por el responsable; no hecho)

Hoy las dos correas que cuelgan de la cintura están fijas (modeladas en su sitio, siguen a la tela). Pedido: que se
muevan con física (cadena de huesos o tela simulada) al andar. Requiere el núcleo (como T, U y V).

### X. Mono largo: físicas en las mangas anchas (pedido por el responsable; no hecho)

Las mangas pasan de los dedos y hoy están fijas (siguen al brazo y a la mano). Pedido: que se muevan con física (cadena
de huesos a lo largo de cada manga o tela simulada), sobre todo el tramo que pasa de la mano. Requiere el núcleo
(como T, U, V y W).

## Ficha de integración (para cuando se metan en el proyecto)

**Hecha en el paso MP.3 (2026-11-29)** para los 35 packs `claude_*`: viven en `godot/packs/`, con su `.import`, sus
créditos y su límite en `probar_packs`. Lo que sigue queda como historia y para las decisiones pendientes.

Antes vivían fuera del repo. Meterlos es un **paso del PLAN con su ficha en `ruta/pasos/`** (reglas 1, 9 y 10 del
`CLAUDE.md`); esta sección es el material para escribirla.

### Qué hay de cada asset

| Asset | Generador | Pack (id) | Piezas | Tipo / ranura | Peso | Hueso / pesos | Formas |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Gorra plana | `claude_gorra/generar_gorra.py` (`ajustada` para la variante) | `claude_gorras` | `gorra_plana`, `gorra_plana_gm`, `gorra_plana_ajustada`, `gorra_plana_ajustada_gm` | accesorio / accesorio | 4,0 + 0,35 MB cada variante | 100 % `Head` | 19 (cráneo) |
| Falda corta plisada | `claude_falda/generar_falda.py` | `claude_faldas` | `falda_plisada` | accesorio / accesorio | 4,9 MB | 100 % `Hips` | 76 (cintura, cadera, muslos) |
| Sudadera con capucha | `claude_sudadera/generar_sudadera.py` | `claude_sudaderas` | `sudadera_capucha` | ropa / ropa_exterior | 6,8 MB | copiados de la piel (4 influencias, suman 1) | 268, dispersas |
| Vestido qipao | `claude_vestido/generar_vestido.py` (capturas: `capturar_vestido.gd`) | `claude_vestidos` | `vestido_qipao` | ropa / ropa_torso (cubre ropa_piernas) | 15,8 MB | de la piel (4 influencias, suman 1) | 204, dispersas |
| Coraza de acero | `claude_coraza/generar_coraza.py` (capturas: `capturar_coraza.gd`) | `claude_corazas` | `coraza_acero` | ropa / ropa_exterior | 11,5 MB | de la piel, solo `Hips`, `Spine`, `Chest`, `UpperChest` y hombros (4 influencias, suman 1) | 137 (envolvente por forma; densas las macro) |
| Tentáculos de la espalda | `claude_tentaculos/generar_tentaculos.py` (capturas: `capturar_tentaculos.gd`) | `claude_tentaculos` | `tentaculos_espalda` | accesorio / accesorio | 10,9 MB | 100 % `UpperChest` | 42 (cada tentáculo, rígido con su raíz) |
| Orejas de gato | `claude_orejas/generar_orejas.py` (capturas: `capturar_orejas.gd`) | `claude_orejas` | `orejas_gato`, `orejas_gato_interior` | accesorio / accesorio | 0,64 + 0,48 MB | 100 % `Head` | 15 (cada oreja, rígida con su base) |
| Casco de astronauta | `claude_casco/generar_casco.py` (capturas: `capturar_casco.gd`) | `claude_cascos` | `casco_astronauta` (pelo), `_metal`, `_acolchado`, `_visor` (accesorio) | accesorio | 3,8 + 2,0 + 1,6 + 0,9 MB | 100 % `Head` | 32, afines (densas) |

Todos: licencia `CC0-1.0` (antes `propia`), autor «GameMolde», color plano (un color por pieza), mismo esqueleto que
`godot/packs/base/tights.glb`, generados con Python + numpy (+ scipy la sudadera), sin Blender. Se regeneran
con `python generar_<asset>.py` desde su carpeta.

### Pasos para integrarlos

1. **Copiar** cada `packs/<id>/` a `godot/packs/<id>/` (nombres en minúsculas). Renombrar los ids
   `claude_*` si se quiere (p. ej. `gorras`, `faldas`, `sudaderas`) y regenerar `pack.json` (el `sha256` cambia
   si cambia el `.glb`).
2. **`.import`**: cada `.glb` con su `<archivo>.glb.import` con `[remap]` / `importer="keep"` (como los demás
   packs), para que viaje tal cual en el `.pck`.
3. **Créditos**: fila propia de cada carpeta de `godot/packs/` en `CREDITOS.md` y su copia
   `godot/CREDITOS.txt` (lo exige `probar_licencias`). Licencia `CC0-1.0` ya la admite `PackLibrary.LICENSES`.
4. **Pruebas** a pasar (sin tocar límites sin aprobación, regla 9): `probar_packs` (añadir el límite de
   tamaño de cada pack nuevo, `# PROVISIONAL`, con la medida real), `probar_piezas`, `probar_licencias`,
   `probar_piezas_limpias`, autoprueba (`--autoprueba`) y `probar_glb --piezas=N` (piel, mismo esqueleto,
   bind poses y pesos que suman 1).
5. **Peso del programa**: suman unos 20 MB (con las dos variantes de gorra). Valorar quitar la variante
   ajustada si se hace B, y reducir resolución o formas si el build pesa demasiado.
6. **Decisiones del responsable** antes de integrar:
   - Gorra: ¿solo holgada, las dos variantes, o la ajustada + B (pelo aplastado)?
   - Falda: ¿sigue en `accesorio` o pasa a `ropa_piernas` (quitaría los shorts)? Tipo `ropa` para que salga en
     la pestaña Ropa.
   - Monograma GM: ¿pieza aparte o el núcleo admite un segundo color por pieza (p. ej. por color de vértice)?

### Mejoras pendientes por asset

- **Gorra**: A (cambio automático según el pelo) o B (aplastar el pelo), ambos en el núcleo.
- **Falda**: C (pesos de piernas) en el propio asset.
- **Sudadera**:
  - 58 caras plegadas en las axilas (la manga y el costado hinchados se cruzan); arreglo en el asset:
    hinchar menos en la cara interna del brazo y en el costado bajo la axila, o fundir esa zona.
  - El bajo va con los pesos de la piel de la cadera: con la pierna muy levantada puede cruzarse (como C).
  - Capucha subida: pieza aparte, con el mismo problema que la gorra con el pelo (A/B).
  - Los pesos y formas de pretina, puños, capucha y bolsillo salen de los 8 vértices de piel más cercanos;
    revisar con animaciones al integrarla.
- **Vestido qipao**:
  - **Decidido por el responsable: una sola pieza con todo**, y los colores (vestido, adornos, alamares) editables.
    Ya va en una pieza; falta el color por zonas (G). Zonas en `COLOR_0` por vértice: `r = 0` vestido, `r = 1` adornos
    (ribetes, pelo, perlas), y además `g = 1` alamares. El shader ya pinta `skin_color` donde `r = 0` y `garment_color`
    donde `r = 1`: basta con que el núcleo deje dar a la pieza un segundo color (`"colores": ["principal", "adornos"]`)
    en vez de poner el mismo en los dos. El tercero (alamares, `g`) necesita un uniform más en el shader.
  - **Interfaz (pedido por el responsable)**: al seleccionar el vestido, una ventana (o panel) adicional con un selector
    de color por zona: «Vestido», «Adornos» (ribetes, pelo y perlas) y «Alamares». Los nombres de las zonas salen de
    `"colores"` en `pack.json`; cada color se guarda en el proyecto (`project_file`) y viaja al `.glb` exportado (color
    por vértice o un material por zona). Servirá igual para las orejas de gato (fuera / interior) y el casco.
  - **Pesos de las piernas (pendiente, pedido por el responsable)**: con las animaciones las piernas atraviesan la
    falda. Hoy cada panel sigue a la piel más cercana y el centro se reparte con `Hips`. Al integrarlo: panel delantero
    y trasero repartidos entre `Hips` y los dos `UpperLeg` según la altura (arriba, `Hips`; hacia el bajo, cada mitad
    con su muslo y el centro a medias), probado con las animaciones del programa (andar, correr, sentarse). Sin físicas,
    con la pierna muy levantada seguirá cruzándose algo.
  - Bajo un pecho muy grande se ve una línea (el contorno marca la curva del pecho). Las formas del pecho llevan una
    mezcla para que la tela no se meta debajo (`weights_and_shapes`, `hang`); si molesta, bajar `CAIDA` o subir
    `GAP_TORSO`.
  - Las borlas van con la piel cercana, no cuelgan. Las sisas se calculan solas (zona a menos de 2,5 cm del brazo en
    reposo); con brazos muy musculosos, revisar.
  - Pesa 15,8 MB por las formas densas del tronco (las macro mueven todo el vestido).
- **Coraza de acero**:
  - Hoy de un color (gris acero). Zonas en `COLOR_0`: `r = 0` metal, `r = 1` cuero (tirantes y correas), y además
    `g = 1` hebillas y remaches. Con G: «Metal», «Cuero» y «Hebillas» (tres colores, como el vestido).
  - Formas: la envolvente no es lineal (la suma de dos formas no es la suma de sus efectos). Cada forma se mide desde
    su cuerpo de partida (`start_of`: las del pecho, desde el femenino; el resto, desde el base) y nunca sale menos que
    la piel de debajo. Comprobado (sin pose) en base, femenino con pecho grande, fuerte, femenino gordo con pecho y
    delgado. Con combinaciones muy distintas (pecho grande y músculo al máximo, edades extremas) revisar.
  - Rígida a medias: sigue la columna y los hombros como la piel; al doblarse mucho el tronco (animaciones) la chapa se
    dobla con él. Las sisas se calculan en pose T; en la pose A del programa no se cruza, pero con los brazos muy
    pegados al costado (animaciones) puede rozar.
  - El bajo (y=0,935 delante) pisa la cintura de la falda plisada (accesorio) si se ponen juntas; revisar al integrar.
  - La cresta del peto (1 cm) apenas se ve con el sombreado de 3 tonos; si se quiere más marcada, subir `RIDGE_H` o
    partir las normales en la columna del centro.
  - Pesa 11,5 MB por las formas densas (las macro mueven toda la coraza); F (ajuste en el núcleo) no le vale (no es
    rígida); bajar `NH`/`NR` si hace falta.
- **Tentáculos**: H (tamaño ajustable), I (ondular fijo) y F (peso). Van rígidos con `UpperChest`: con los brazos muy
  hacia atrás (animaciones) pueden cruzarse con ellos.
- **Orejas de gato**: ya hay unas «Orejas de gato» (conos generados) en `godot/packs/base`; al integrar, decidir si
  estas las sustituyen. **Decidido por el responsable: al integrarlas serán una sola pieza, con sus dos colores
  (fuera e interior) editables por separado**; hoy van en dos piezas porque cada pieza pinta un solo color (lo resuelve
  «Varios colores por pieza» de G: dos zonas, que el shader ya mezcla con `COLOR`). Peinados muy altos (afro) las
  tapan casi enteras; arreglo en el asset si molesta: base algo más alta o una variante para pelo voluminoso.
- **Casco**: D (vuelve a `accesorio` con `cubre`), E (cristal), F (sin formas) y G (una pieza con y sin visor), en el núcleo.
  - Todo va con `Head`: al inclinar mucho la cabeza (animaciones), el anillo entra en hombros y pecho. Arreglo en el
    asset, si molesta: anillo y base con pesos de `Neck`/`UpperChest`, y la burbuja con más hueco para que la cabeza
    gire dentro.
  - Pesa el doble que la gorra por las formas densas (todas mueven todos los vértices); F lo resuelve.
  - Al integrarlo, la decisión del responsable: ¿visor espejo y abierto como ahora, o esperar a E?
- **Leotardo negro** (aprobado provisionalmente): **antes de integrarlo, L** (delante más bikini, sin pasar al muslo).
  Hoy de un color, sin zonas.
- **Kigurumi de conejito** (aprobado):
  - **Al integrarlo, obligatorio (pedido por el responsable): huesos o movimiento en los pompones (borlas) y en la
    capucha.** Hoy van rígidos: los cordones y los pompones siguen al pecho y la capucha sigue a la piel más cercana
    (cabeza y cuello). Pompones: K (una cadena `x_` por cordón con `fisica`, o el vaivén en el shader). Capucha: que
    se mueva con la cabeza sin despegarse del cuello del pijama: pesos repartidos de `Neck` (abajo) a `Head` (arriba)
    y, si se quiere caída propia al girar la cabeza, una cadena `x_capucha` con `fisica`, como K. Mismo riesgo de los
    53 huesos (K, 4a): lo decide el responsable.
  - Pesos del cuerpo holgado (entrepierna, axilas, codo y rodilla): J.
  - Hoy de un color; zonas en `COLOR_0`: `r = 1` puños (oscuros), `g = 1` franjas, `r = g = 1` cremallera, `b = 1`
    pompones. Con G: «Pijama», «Puños», «Franjas», «Cremallera» y «Pompones».
  - Lleva `cubre: ["pelo"]` (la capucha va puesta): quita el peinado mientras se lleva.
