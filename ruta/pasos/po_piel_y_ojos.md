# PO — Piel decorada (tatuajes, piercings, pecas, maquillaje) y ojos con vida

> Ficha del 2026-11-30 (nivel: fuerte). Escrita tras leer `main` (`fff2da1`): `toon_soft.gdshader` (SH.8),
> `body_material.gd`, `finish_panel.gd`, `eye_mesh.gd`, `eye_layers.gdshader` y el bloque AC del `PLAN.md`.
> **D62 decidida el 2026-11-30 (§7).** Límites PROVISIONAL hasta medirlos. Rama: `main` en toda la fase. **Va después de MZ** (los piercings usan el material «metal»).

## 0. De dónde partimos

**Piel (SH.8):**
- `skin_zones` (`datos/humana/piel.png`): R rubor, G cercanía a la cara (pecas), B labios, A cara.
- El rubor y los labios **sacan su color de la piel** (`tint_of`): no se pueden elegir.
- Las pecas son un nivel de 0 a 10 que crece desde la cara hacia el cuerpo. Sin color, tamaño ni zonas propias.
- Los deslizadores están en el panel «Acabado» (`finish_panel.gd`; valores de partida en `SKIN_START`).

**Ojos (bloque AC, D46):**
- Capas sobre la cuenca casi plana (la forma c2 elegida en AC.0, con una bolsa de 3 mm).
- El iris y la pupila los dibuja el shader (`iris_color`, `iris_size`, `iris_center`). Los brillos van en su capa (AC.5).
- Líneas del párpado y pliegue (AC.6a) y cejas (AC.6c). En el `.glb` va todo horneado en texturas (AC.6b).
- Los huesos `LeftEye` y `RightEye` existen (9.3), pero **sin pesos**: hoy el ojo no mira a ningún sitio.
- Expresiones VRM (9.7) y visemas (9.8) como formas.
- Los ojos pintados sobre la cara se quitaron en 9.4 («se ven horribles»).

**Lo que pide el responsable:**
- Elegir colores (labios, rubor, pecas, maquillaje).
- Pecas por zona y cantidad.
- Tatuajes y piercings.
- Unos ojos con vida (mirada, expresión, color y tamaño) que no parezcan una calcomanía pegada, pero sin buscar el
  realismo.

## Parte A — Piel decorada

### A.1 Colores propios (labios, rubor, pecas)

- Cada uno con un modo «natural» (como hoy, sacado de la piel) o «elegido» (`lips_color`, `blush_color`,
  `freckle_color`).
- **Labios:** además, `lips_gloss`, un brillo de labial con el mismo brillo de piel (SH.3d) en la zona B.
- **Pecas:** `freckle_size` y `freckle_density`, además del nivel.

### A.2 Pecas por zonas

- Mapa nuevo de regiones del cuerpo, `datos/humana/regiones.png`. Lo genera `blender/generar_zonas_piel.py` (que
  también corre con `python3` y numpy) a partir de los pesos de hueso: cara, nariz y mejillas, cuello, hombros, pecho,
  espalda, brazos, manos y piernas.
- Un deslizador de cantidad por región. El nivel de 0 a 10 de hoy queda como atajo que reparte cantidades.

### A.3 Maquillaje de ojos

- Máscaras nuevas desde el marco del ojo (`ojos.json`): párpado móvil, bajo el ojo y rabillo. Van en otra textura,
  `datos/humana/maquillaje.png`.
- Sombra de ojos: color, cantidad y difuminado.
- Delineado: color y grosor de la línea del párpado (las tiras de AC.6a; hoy, negras).
- El rubor de las mejillas ya existe; solo gana color propio (A.1).

### A.4 Tatuajes

- **Biblioteca:** diseños propios o CC0, sin marcas ni diseños reconocibles. El usuario puede importar un PNG con
  transparencia, con la misma validación que las piezas propias.
- **Colocación:**
  - Se pulsa sobre el cuerpo para fijar el centro.
  - Después, giro, escala, espejo (lado contrario) y opacidad.
  - Modo «tinta» (un color) o «a color».
- **Cómo se pinta:** el diseño se proyecta **en 3D** sobre los triángulos cercanos y se escribe en una capa de textura
  del cuerpo (en UV), en la CPU, al soltar. Así no se rompe en las costuras de UV.
  - El shader mezcla esa capa sobre la piel. Bajo la ropa lo tapa la máscara de ocultar piel (12.1b), sin hacer nada.
  - Capa de 2048² en RGBA (unos 16 MB de RAM, PROVISIONAL) y hasta `MAX_TATUAJES` = 12 (PROVISIONAL).
- Se guarda en el `.gmolde` cada tatuaje (diseño, punto, giro, escala, color), no la imagen pintada: se repinta al
  abrir el proyecto.

### A.5 Piercings: «pieza rígida que sigue a un punto»

- **Mecanismo nuevo del núcleo** (estaba en `GameMolde listado de tareas.md`). Una pieza rígida se ancla a 3 vértices de la piel, que le dan
  posición y orientación. Así sigue a las formas de la cara y a los huesos sin pesos propios.
- Sirve también, más adelante, para quitar peso a colas, tentáculos, orejas y cascos (unos 60 MB, fase MP).
- **Pack `piercings`** (propio, CC0): aro, bolita, barra y aro con bolita, en tamaños y en material metal (MZ).
- **Puntos de anclaje de serie:** lóbulo, hélix, ceja, aleta de la nariz, septum (tabique de la nariz), labio y ombligo. Cada uno con su
  lado.

### A.6 Guardar y exportar

- `.gmolde` y preajustes: todos los valores nuevos, cada uno con su valor por defecto. Los proyectos viejos se abren
  igual.
- **Al exportar:**
  - El `.tres` y el `.tscn` de Godot llevan el shader con sus texturas.
  - El `.glb` y el VRM llevan **la piel horneada** en una textura de color (pecas, maquillaje, labios, rubor y
    tatuajes), igual que se hornean los ojos en AC.6b.
  - Los piercings son piezas normales del personaje.

## Parte B — Ojos con vida

### B.0 Hoja A/B (antes de construir nada, como AC.0)

En una copia, sin tocar el programa, dos maneras sobre la misma cuenca c2:

1. **Capas actuales con profundidad:**
   - El iris se dibuja como si estuviera 1–2 mm por detrás de una córnea transparente: se desplaza según el ángulo de
     la cámara (paralaje).
   - Los brillos, fijos a la luz y no al ojo.
   - Una sombra suave del párpado sobre el blanco y el iris.
2. **Globo anime:**
   - Una malla en forma de lente dentro de la cuenca, con un 100 % del peso en `LeftEye`/`RightEye`, que gira de
     verdad.
   - El iris va en su superficie, y por encima una córnea con el material «cristal» (MZ).

**El responsable elige mirando** (capturas de frente, de 3/4 y de perfil, con mirada a los lados, parpadeo y las 5
expresiones). No se rehace la forma de la cuenca aprobada en AC.3.

### B.1 Mirada

- La mirada sale de los huesos `LeftEye`/`RightEye`: si se elige 1, el iris se desplaza según el giro; si se elige 2,
  gira el globo.
- En el editor y en el estudio, «mirar a la cámara» (con un límite de giro, `MIRADA_MAX` = 25°, PROVISIONAL) y mirada
  libre con el ratón.
- En el VRM: `lookAt` de tipo hueso, que funciona en cualquier programa VRM.

### B.2 Expresión del ojo

- **Pupila:** tamaño (dilatada o contraída) y forma: redonda, rasgada de gato, estrella o corazón (estilizadas, propias).
- **Brillos:** estilo (puntos, ventana, estrella), cantidad y tamaño.
- **Iris:** color, segundo color (anillo exterior o degradado), dibujo radial (cantidad) y tamaño (ya existe).
- **Cada ojo por separado** (heterocromía), con un candado «iguales» encendido por defecto.
- **Humedad o lágrima:** un brillo extra sobre el párpado de abajo, de 0 a 1.
- Las expresiones VRM pueden mover estos valores (por ejemplo, `surprised` contrae la pupila). Se activa con un
  interruptor, apagado por defecto.

### B.3 Exportar

- El `.glb` lleva los ojos horneados (AC.6b) más la mirada por huesos (con la opción 2, el globo con sus pesos).
- El VRM, además, el `lookAt`.

## 1. Pasos

| Subpaso | Qué deja hecho | Nivel | Modelo |
| --- | --- | --- | --- |
| **PO.0** | Medir: texturas de zonas, cuánto ocupan, cómo se hornean hoy los ojos y el coste de una capa de 2048² | Medio | Sonnet 5.5 |
| **PO.1** | A.1: colores propios de labios, rubor y pecas; tamaño y densidad de las pecas; brillo de labios | Medio | Sonnet 5.5 |
| **PO.2** | A.2 y A.3: mapas de regiones y de maquillaje, pecas por zona y maquillaje de ojos | Medio-fuerte | Opus 5.5 |
| **PO.3** | A.4: tatuajes (biblioteca, colocación, proyección y capa) | Fuerte | Opus 5.5 high |
| **PO.4** | A.5: pieza rígida que sigue a un punto, y pack de piercings | Fuerte | Opus 5.5 high |
| **PO.5** | A.6: horneado de la piel en el `.glb` y el VRM, `.gmolde` y preajustes | Medio-fuerte | Opus 5.5 |
| **OV.0** | B.0: hoja A/B de los ojos, en una copia | Fuerte | Opus 5.5 high |
| **OV.1** | B.1: mirada con los huesos de los ojos | Fuerte | Opus 5.5 high |
| **OV.2** | B.2: pupila, brillos, iris y cada ojo por separado | Medio | Sonnet 5.5 |
| **OV.3** | B.3: ojos en el `.glb` y el VRM con mirada | Medio | Sonnet 5.5 |

Orden recomendado: PO.0 → PO.1 (rápido y visible) → OV.0 (decidir los ojos pronto) → OV.1–OV.3 → PO.2 → PO.3 → PO.4 → PO.5.

## 2. Hecho cuando (toda la fase)

1. Con todos los valores nuevos a 0 o en «natural», las capturas de referencia salen **idénticas** a las de hoy
   (`comparar_capturas`).
2. Labios, rubor, pecas y maquillaje con color elegido; pecas por zona; hasta 12 tatuajes y piercings en los puntos de
   serie.
3. Los ojos miran (a la cámara y con el ratón), con pupila, brillos e iris editables y cada ojo por separado.
4. El `.glb` y el VRM llevan la piel decorada y los ojos con mirada. El `.gmolde` lo guarda y lo abre todo.
5. Ponerse un tatuaje o moverlo no congela la ventana más de 0,1 s (PROVISIONAL).

## 3. Trampas conocidas

- **Bloque «Común»:** `toon_soft.gdshader` y `eye_layers.gdshader` comparten constantes y `light()` (SH.2b, D50). Si
  se toca uno, se toca igual el otro; lo vigila `probar_base_ojo`.
- **Sin Blender en el equipo** (pasó en AC.6c.0): los scripts de datos deben correr también con `python3` y numpy.
- **Proyección de tatuajes:** en zonas muy curvas (codo, hombro) se estira. Se limita el ángulo y se avisa, sin
  deformar a escondidas.
- **Piercings y formas extremas:** con la cabeza ×2,5 o la nariz al máximo, el anclaje de 3 vértices sigue a la piel.
  La prueba es que no se hundan (distancia a la piel ≥ 0, en 5 cuerpos extremos).
- **Mirada y párpados:** con la opción 2, el globo no debe asomar por los párpados al mirar arriba o abajo. Hay que
  probarlo con `blink` y las 5 expresiones.
- **Pieles oscuras:** todo color «natural» debe verse bien en piel clara y oscura (D47; `SHADE_MIN_DROP`). Las capturas
  se hacen siempre en 3 tonos de piel.

## 4. Juicio visual del responsable

- **OV.0:** qué ojo se queda.
- **PO.1, PO.2 y OV.2:** los valores de partida.
- **PO.3:** los diseños de la biblioteca.
- **PO.4:** el aspecto de los piercings.
- Los paneles nuevos: maqueta antes.

El agente da comandos y capturas y no describe.

## 7. Decisiones tomadas (D62, 2026-11-30)

- **P1 — Orden:** el del §1.
- **P2 — Biblioteca de tatuajes:** a) unos pocos diseños propios sencillos (estrellas, líneas, flores, tribal simple)
  más importar PNG.
- **P3 — Puntos de piercing de serie:** lóbulo, hélix, ceja, aleta de la nariz, septum, labio y ombligo.

## 8. Lo que abre (a `GameMolde listado de tareas.md`)

- Cicatrices, lunares y marcas de nacimiento: el mismo sistema de tatuajes, con otra biblioteca.
- Maquillaje de cara completa (contorno, iluminador) y pintura facial.
- Que la «pieza que sigue a un punto» quite peso a colas, tentáculos, orejas y cascos.
- Ojos con estilos completos («ojos de serie»: anime brillante, mate, chibi), guardados como preajuste.
