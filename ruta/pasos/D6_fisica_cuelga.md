# D6 — Física en lo que cuelga

> Ficha del 2026-12-13 (nivel: fuerte). Fila D6 del listado. Escrita tras leer `hair_chains.gd` (PE.3),
> `hair_physics.gd` (PE.4, PE.4c, F12, PE.5, F52), `body_view.gd` (`set_piece`: cadenas solo si la ranura es pelo),
> `pack_library.gd` (`"fisica"`: lista, hoy vacía en `claude_colas`, `claude_cola_tiburon`, `claude_tentaculos`,
> `claude_faldas`, `claude_vestidos`, `claude_orejas`, `claude_conejo`) y `ruta/ARQUITECTURA.md` §5 y §6.
> **Aprobada el 2026-12-13 (D81):** A, A y A (§8). D6a hecho el 2026-12-13. D6b hecho el 2026-12-13. D6c hecho el 2026-12-13.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que lo que cuelga se mueva solo al animar el personaje, como ya hace el pelo: colas, tentáculos,
faldas, y después cintas, correas, pompones, mangas anchas, capas y orejas largas.
**Hecho cuando:**
1. Una pieza con entradas en `"fisica"` lleva cadenas de huesos y se mueve con un simulador de muelles al posar y animar
   (editor y Estudio), con sus valores (rigidez, arrastre, gravedad), como el pelo (F12).
2. Choca con el cuerpo (tronco, piernas…) y no lo atraviesa quieta ni en las animaciones de serie más que el pelo hoy
   (medido, PROVISIONAL).
3. Quieta, en reposo, la pieza queda **idéntica** a sin física (las cadenas no la mueven).
4. Sale en el `.glb` con sus huesos `x_*` y pesos (≤ 4 que suman 1) y en el `.tscn` con su simulador (como PE.5).
5. Las piezas sin `"fisica"` y el pelo salen **idénticos** a antes.

## 2. Qué ya está y qué no entra

- **Ya está:** cadenas automáticas del pelo (`HairChains`: huesos `x_pelo_*` hijos de la cabeza, pesos rehechos),
  simulador con choques en cabeza, cuello, hombros y tronco (`HairPhysics`), valores por peinado (F12), salida en
  `.glb` + `.tscn` (PE.5) y en pose A (F52); el campo `"fisica"` (lista) en `pack.json`.
- **No entra:** tela simulada de verdad (paños, pliegues): son cadenas de huesos con muelles, como VRoid; física en el
  `.glb` para otros motores (VRM spring bones: L1); piezas que se cruzan entre sí (D7); piezas nuevas (capas, cintas…:
  se les pone física cuando existan).

## 3. Pasos

| Subpaso | Qué deja hecho | Nivel |
| --- | --- | --- |
| **D6a** | Núcleo general (cadenas declaradas en `"fisica"` para cualquier pieza), colas y tentáculos, salida `.glb` + `.tscn` | Fuerte |
| **D6b** | Faldas y la falda de los vestidos: un anillo de cadenas alrededor de las piernas, con choques en los muslos | Fuerte |
| **D6c** | Lo pequeño: orejas largas (conejo), cintas, correas, pompones, mangas anchas y capas que ya existan | Medio |

## 4. Archivos (D6a)

- Nuevo (núcleo): `godot/addons/creador/piece_chains.gd`: cadenas de una pieza a partir de sus entradas de `"fisica"`
  (§5.1), con la misma forma de trabajar que `HairChains` (huesos `x_<pieza>_<k>` al final del esqueleto, pesos
  rehechos, binds en su Skin).
- Tocados: `hair_physics.gd` (aceptar cadenas de cualquier pieza y sus choques; el pelo, igual), `pack_library.gd`
  (validar las entradas), `godot/app/body_view.gd` (`set_piece`: cadenas también fuera del pelo), la salida
  `.glb` + `.tscn` (donde PE.5 añade el simulador del pelo: `hair_scene.gd`/`glb_exporter.gd`, lo mínimo).
- Datos (excepción de assets, regla 1): las entradas `"fisica"` de `claude_colas`, `claude_cola_tiburon` y
  `claude_tentaculos`, escritas por sus generadores en `assets_3d_codex/` (no a mano en el `pack.json`).
- Prueba nueva: `pruebas/godot/probar_fisica_piezas.gd`. Se relanzan las del pelo (`probar_fisica_pelo*`,
  `probar_cadenas_pelo*`, `probar_fisica_por_peinado`), `probar_exportar`, `probar_glb` y la autoprueba.

## 5. Diseño

1. **Entrada de `"fisica"`** (§8, P1-A): `{"raiz": "Hips", "desde": [x, y, z], "hasta": [x, y, z], "segmentos": 6,
   "radio": 0.03, "rigidez": 0.6, "arrastre": 0.3, "gravedad": 0.5}`. `desde`/`hasta` en metros sobre la pieza en
   reposo (pose T, cuerpo neutro): el eje de la cola o del tentáculo. Cada entrada = una cadena. El generador del asset
   las escribe (sabe dónde está el eje). Una entrada sin `desde` sigue siendo la de F12 (valores para todo el pelo).
2. **Cadenas:** `segmentos` huesos a lo largo del eje, hijos de `raiz`. Cada vértice de la pieza toma peso de los dos
   huesos más cercanos a lo largo del eje (≤ 4, suman 1); la parte cerca de la raíz conserva su peso del cuerpo y pasa
   poco a poco a la cadena (sin escalón). Como `HairChains`: en reposo la malla no se mueve.
3. **Simulador:** el de `HairPhysics` con los choques del cuerpo que ya mide (tronco, cuello, hombros) más las
   piernas (cápsulas en `UpperLeg` y `LowerLeg`, para colas y faldas). Valores por cadena.
4. **Al cambiar el cuerpo:** como el pelo (`refit`): las cadenas siguen a su raíz y se miden otra vez los choques.
5. **Salida:** huesos `x_*` en el `.glb` con sus pesos; el simulador en el `.tscn` junto al del pelo.
6. **Faldas (D6b):** un anillo de N cadenas (8 a 12, PROVISIONAL) alrededor de la cadera, bajando hasta el bajo; la
   entrada dice `"anillo": {"centro", "radio", "alto", "cadenas"}` en vez de `desde`/`hasta`. Los pesos de las piernas
   en la falda pasan a la cadena más cercana. Choques en los muslos para que no se metan dentro.

## 5b. D6a — lo que cambió

- **Eje curvo:** la entrada admite `"por": [[x, y, z], …]` (puntos entre `desde` y `hasta`): con una recta, la punta
  enroscada de los tentáculos y la curva en S del tiburón no seguían el eje. `desde` queda 4 cm por el eje desde la raíz
  hundida (`herramientas/fisica_pack.py`): lo hundido conserva el peso del cuerpo y la raíz de la cadena no queda dentro
  de los choques. Cada isla de la malla va a la cadena más cercana a su centro (las 9 colas son una sola pieza).
- **`radio`** es el radio más grande de los choques de sus articulaciones (`tope`); menos si el cuerpo está más cerca
  quieto (como el pelo). Gravedad 0 de serie (como el pelo: quieta no se mueve).
- **Ajustar (M17):** al cambiar Tamaño, Alto o Adelante de una pieza con cadenas, se quitan y se hacen otra vez sobre la
  malla ajustada (`body_view._hang_chains`).
- **Quitar cadenas** cambia el índice de los huesos que quedan: `PieceChains.remove` vuelve a apuntar los binds y las
  cadenas de los simuladores puestos (con pelo y cola, quitar el pelo rompía la cola).
- **Archivos de más (lo mínimo):** `hair_chains.gd` (`remove` con prefijo), `body_piece.gd` y `character_checks.gd`
  (los `x_*` de cualquier pieza), `export_scene.gd` (`save` con varios simuladores), `herramientas/fisica_pack.py`.
- **Estudio:** sin física, como el pelo hoy (`probar_estudio`: «sin física de pelo»).

## 5c. D6b — lo que cambió

- **Anillo:** `"anillo": {"centro", "radio", "alto", "cadenas"}`; eje vertical por «centro», a la altura donde la tela deja
  de apoyarse en la cadera; «alto» hasta el bajo; son de la falda los vértices de debajo a menos de «radio» del eje que
  no van con los brazos (en pose A las mangas bajan hasta ahí). Lo escribe el generador con `fisica_pack.anillo`.
- **Cadenas donde hay tela:** repartidas por igual entre los sectores de 5° con tela (las aberturas y los costados
  abiertos no llevan); cada articulación, en la cara de dentro de la tela a su altura.
- **Pesos:** cada vértice, entre las dos cadenas de su lado (por ángulo) y los dos huesos de su altura; el peso del
  cuerpo (también el de las piernas) pasa a las cadenas en `FADE` bajo «centro», donde está su raíz: sin escalón.
- **24 cadenas y `radio` 0,05** (la ficha decía 8–12): con 12, al andar, la tela entre dos cadenas se metía en el muslo.
- **Choques en los muslos:** dos cápsulas por muslo y por pierna (mitad de arriba y de abajo, `hair_physics.gd`): con una
  sola, recta, sobresalía en la rodilla y la falda quieta la encogía (vestido largo: de 7,8 a 3,9 cm de radio).
- **Largo (M15, M71b):** con física, acortar o alargar vuelve a colgar las cadenas sobre la malla nueva (`body_view.gd`);
  la parte alargada va también con ellas (la de más abajo de «alto», con el último hueso).
- **Memoria:** `PieceChains` lee las formas sin la caché del fotograma (con un vestido, `probar_largo_prendas` se
  quedaba sin memoria con 4 GB).
- **Lo que queda:** al correr, atacar y sentarse, del 1 al 6 % de la tela entra más de 2 cm en las piernas (entre dos
  articulaciones la tela corta el muslo) y las articulaciones quedan pilladas entre los muslos (hasta 50 mm).
- **Sin física:** el qipao (ajustado: la falda va pegada, con los pesos de la piel), `claude_vestido_mangas_3` y los
  bodysuits (sin falda). Prueba nueva: `probar_fisica_faldas.gd`.

## 5d. D6c — lo que cambió

- **Solo las orejas de conejo:** una cadena por oreja (`Head`, 4 huesos, `radio` 0,02) por el centro de sus secciones;
  la misma en las dos piezas (orejas e interior), así se mueven juntas. Las de gato (6 cm) no cuelgan; no hay capas.
- **Las partes que cuelgan dentro de una prenda no entran** (D6d): con «desde», cada isla va a una cadena y cada vértice
  toma peso por su altura en el eje, así que el cuerpo de la prenda a esa altura (el tronco junto a una manga) se iría con
  la cadena. Hace falta que una entrada limite sus vértices (cambio del núcleo): mangas del leotardo y de los vestidos,
  kigurumi (orejas, cordones y pompones) y cintas de la chaqueta negra. Las mangas amarillas se cierran en el puño.

## 6. Prueba (`probar_fisica_piezas.gd`, D6a)

- Una cola con su entrada: crea `segmentos` huesos `x_*`; en reposo la malla es la misma (< 0,1 mm, PROVISIONAL);
  pesos ≤ 4 que suman 1.
- Con una animación de serie (andar), la punta de la cola se mueve respecto a la cadera (más de 2 cm, PROVISIONAL) y
  no entra en el tronco ni en las piernas más que el pelo hoy (medido).
- Cambiar el cuerpo (Altura ×0,65 y caderas al máximo): las cadenas siguen a la raíz.
- `.glb` + `.tscn`: el `.glb` trae los `x_*` de la cola; el `.tscn` abre con el simulador y sus cadenas.
- Una pieza sin `"fisica"` y un peinado: salida idéntica a antes.
- Control negativo: sin el reparto de pesos (todo a la raíz) o sin el simulador → FALLO.

## 7. Trampas

- `BodyPiece.attach` rechaza una malla con huesos que el esqueleto no tiene: las cadenas se crean **después** de
  colgarla (como el pelo), no vienen en el `.glb` del pack.
- Las colas y tentáculos son «traslación pura» (M47): rehacer sus pesos no debe romper sus formas del cuerpo.
- Los huesos nuevos van al final del esqueleto: los del cuerpo no cambian de índice (como `HairChains`).
- Godot prueba el choque en la punta del hueso sin la escala de Proporción (`_tail` de `HairPhysics`).
- Varias piezas con cadenas a la vez: nombres `x_<pieza>_<k>` distintos por pieza.

## 8. Decisiones tomadas (D81, 2026-12-13, usuario: A, A y A)

- **P1 — Cómo se sabe dónde van las cadenas.** **A)** El generador de cada asset escribe en `"fisica"` el eje de cada
  cadena (de dónde a dónde cuelga); el programa crea los huesos al ponerla. **B)** El programa las adivina por la forma,
  como el pelo. **C)** Cada asset trae sus huesos ya hechos en su `.glb`. Recomendado: A (B falla con colas que suben
  o tentáculos curvos; C obliga a rehacer los assets y a cambiar cómo se cuelgan las piezas).
- **P2 — Orden.** **A)** Colas y tentáculos primero (D6a), faldas después (D6b), lo pequeño al final (D6c). **B)**
  Faldas primero. Recomendado: A (lo más sencillo primero deja el núcleo probado para la falda, que es lo difícil).
- **P3 — En el editor.** **A)** Igual que el pelo: se mueve al posar y animar, y quieto no hace nada. **B)** Con una
  casilla para apagar la física de las piezas. Recomendado: A.
