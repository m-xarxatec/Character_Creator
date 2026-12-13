# PO.4 — Piercings (D2)

> Ficha del 2026-12-13 (nivel: fuerte, Opus 5.5 high). Fila D2 del listado; fase PO (`po_piel_y_ojos.md` §A.5, D62).
> Escrita tras leer `rigid_piece.gd`, `ring_generator.gd`, `tattoo_library.gd`, `tattoo_paint.gd`, `preset.gd`
> (`OPTIONAL_FIELDS`), `species_data.gd`, `materiales.json`, `glb_exporter.gd` (`start`, `rigid`), `project_io.gd` y la
> ficha PO3. **Aprobada el 2026-12-13 (D78):** A, A y A (§8). PO.4a hecho el 2026-12-13. PO.4b hecho el 2026-12-13.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** ponerse piercings en los puntos de serie (D62 P3: lóbulo, hélix, ceja, aleta de la nariz, septum, labio y
ombligo, cada uno con su lado) y que sigan a la piel: poses, formas del cuerpo y expresiones.
**Hecho cuando:**
1. Hay 4 tipos hechos por código, sin assets: aro, bolita, barra y aro con bolita, con tamaño y grosor.
2. Un piercing se pone en un punto, con su lado, tipo, tamaño, grosor, color de metal, giro y espejo (copia en el otro
   lado). Hasta `MAX_PIERCINGS` = 12 a la vez (PROVISIONAL). Se pueden repetir tipo y punto.
3. Sigue a la piel: con una pose, con las formas extremas (cabeza ×2,5, nariz al máximo…) y con las expresiones
   (`happy`, `aa`…), su punto de anclaje sigue pegado al de la piel y no se hunde.
4. Se ve en el editor y sale en el `.glb` como una pieza normal (con pesos, máx. 4 por vértice, y las expresiones VRM).
5. Se guarda y se abre con el preset y el `.gmolde`; sin piercings, todo sale **idéntico** a antes.
6. Otra especie: sin su archivo de puntos no tiene piercings (no se supone que la humana es la única).

## 2. Qué ya está y qué no entra

- **Ya está:** `RingGenerator` (toro por parámetros), material «metal» (`materiales.json`, MZ), el campo opcional del
  preset (`OPTIONAL_FIELDS`, D77), Deshacer con `editor.watch` (M16), la sección «Tatuajes» de Acabado (PO.3b).
- **No entra:** clic sobre el cuerpo para colocar; puntos propios del usuario; cadenas que cuelgan con física (D6);
  quitar peso a colas y cascos con este anclaje (fase MP, idea ya apuntada); piercings en piezas (orejas de elfo…).

## 3. Pasos

| Subpaso | Qué deja hecho | Nivel |
| --- | --- | --- |
| **PO.4a** | Núcleo (puntos, anclaje, generador, pieza), datos de la humana y su script, editor, `.glb`, guardado, prueba | Fuerte |
| **PO.4b** | Interfaz (sección «Piercings» en Acabado, tras «Tatuajes»), Deshacer | Medio |

## 4. Archivos (PO.4a)

- Nuevos (núcleo): `godot/addons/creador/piercing_points.gd` (lee los puntos, calcula el anclaje y sus pesos),
  `piercing_generator.gd` (las 4 mallas por parámetros; el aro reutiliza `RingGenerator`), `piercing_piece.gd` (de un
  piercing de la lista y el cuerpo, la `MeshInstance3D` con piel; `clean(list)`).
- Nuevo (datos de la especie, viaja por `datos/*`): `godot/datos/humana/piercings.json`.
- Nuevo (script que lo regenera): `scripts/elegir_puntos_piercing.gd` (Godot sin ventana; lee la malla base de la
  especie y escribe el json con reglas geométricas; imprime los índices).
- Tocados: `species_data.gd` (archivo opcional `piercings.json`, como `ojos.json`), `preset.gd` (`OPTIONAL_FIELDS`
  gana `"piercings": []`), `glb_exporter.gd` (las mallas de piercing van como piezas con piel); en la app,
  `body_view.gd` (los pone y los recoloca al cambiar las formas) y `preset_file.gd` (aplicar al abrir).
- Prueba nueva: `pruebas/godot/probar_piercings.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: presets de serie, `manifiesto.json` (su `version`), malla base, huesos, shaders, renderizador.

## 5. Diseño

1. **Puntos** (`datos/humana/piercings.json`): `{"puntos": [{"id": "lobulo_l", "nombre": "Lóbulo izquierdo",
   "vertices": [a, b, c], "baricentricas": [u, v, w], "giro": [x, y, z], "espejo": "lobulo_r"}, …]}`. 11 puntos:
   lóbulo, hélix, ceja y aleta de la nariz con sus dos lados, más septum, labio (inferior, centro) y ombligo. Los
   vértices son de la malla base en reposo; el script los elige con una regla por punto (p. ej. el lóbulo: el vértice
   más bajo de la oreja) y los imprime para comprobarlos. `giro` es la orientación de partida de la pieza en el marco
   del punto (el aro del lóbulo cuelga hacia abajo y lo atraviesa).
2. **Marco del anclaje:** el punto `p = u·A + v·B + w·C` sobre la malla **con las formas del cuerpo aplicadas** (en
   reposo); normal = la del triángulo; tangente = el lado A→B proyectado. Se recalcula al cambiar las formas (no en
   cada fotograma).
3. **Pesos (D78 P1-A):** la mezcla baricéntrica de los pesos de A, B y C, quedándose con los 4 mayores y normalizando
   a 1. Todos los vértices de la pieza llevan esos pesos: es rígida y se mueve como la piel en ese punto.
4. **Expresiones:** la pieza lleva las formas VRM que mueven su punto (`happy`, `aa`…): en cada una, todos sus vértices
   se desplazan lo mismo que `p` (traslación pura, como M47). Las que no lo mueven (< 0,1 mm, PROVISIONAL) no se
   añaden. El editor las mueve con los mismos pesos que el cuerpo.
5. **Un piercing** (lo que se guarda, D78 P3-A): `{"tipo": "aro", "punto": "lobulo_l", "tamano": 0.012,
   "grosor": 0.0012, "color": [r, g, b], "giro": 0, "espejo": false}`. `tamano` = diámetro del aro o de la bolita,
   o largo de la barra (0,003–0,03 m, PROVISIONAL); `grosor` (0,0005–0,004 m); `giro` en grados alrededor de la normal.
   «Espejo»: otra copia en el punto de `espejo`, con el giro invertido. `PiercingPiece.clean` recorta rangos, quita
   tipos o puntos desconocidos al pintar (se conservan al guardar, con aviso) y lo que pase de 12.
6. **Piezas (D78 P2-A):** `PiercingGenerator.build(tipo, tamano, grosor)`: aro (toro), bolita (esfera), barra (cilindro
   con una bolita en cada punta), aro con bolita (toro abierto con una esfera). Pocos triángulos (≤ 600 cada uno,
   PROVISIONAL). Material «metal» de `materiales.json` con el color elegido.
7. **Editor:** `body_view` crea las `MeshInstance3D` con piel en el esqueleto del cuerpo; al cambiar las formas, las
   recoloca (paso 2). Sin piercings, el árbol de nodos es el de antes.
8. **`.glb`:** como piezas normales (A.6): con sus pesos, sus expresiones a 0 y su material; nombres
   `piercing_<n>_<tipo>`. Cumple las reglas del personaje exportado (máx. 4 influencias que suman 1).
9. **Guardado:** campo opcional `"piercings"` del preset, sin subir VERSION (como D77): si falta, `[]`; solo se
   escribe si hay alguno. Va dentro del `.gmolde` con el preset.
10. **Interfaz (PO.4b):** sección «Piercings» en Acabado, tras «Tatuajes» (sencilla: se rediseñará): lista
    «Piercing 1…12» con «Añadir» y «Quitar»; Tipo y Punto (desplegables); barras Tamaño, Grosor y Giro (aplican al
    soltar); Color; casilla «Espejo». Deshacer: `editor.watch("piercings", …)`; un arrastre = un paso.

## 5b. PO.4a — lo que cambió

- `glb_exporter.gd` no se tocó: el piercing va en `pieces` como una pieza más; sale metálico porque su material tiene
  zonas (`has_zones`, zona 0 = «metal») y su color por vértice es negro (zona 0), y `ZoneExport` ya lo traduce.
- Ids de los puntos: `lobulo_l/r`, `helix_l/r`, `ceja_l/r`, `nariz_l/r` (aleta), `septum`, `labio`, `ombligo`. La copia
  del espejo sale como `piercing_<n>_<tipo>_espejo`.
- «Aro con bolita»: toro cerrado con la esfera encima (se ve igual que uno abierto). La bolita se apoya en la piel por
  la normal y no usa el `giro` del punto.
- Septum: atraviesa de lado (X), no por la normal; el giro elegido gira alrededor de ese eje.
- Expresiones de la pieza: las 11 VRM base (sin las correcciones `expr_X*…`).

## 6. Prueba (`probar_piercings.gd`, sin ventana)

- Puntos: carga los 11 de la humana, cada uno con 3 vértices válidos y baricéntricas que suman 1; los espejos se
  corresponden (mismo punto reflejado en X a < 2 mm, PROVISIONAL).
- Sigue a la piel: en 5 cuerpos extremos (cabeza ×2,5, nariz al máximo, Altura ×0,65, máximos de cara y vientre), con
  una pose y con `happy` y `aa` a 1, el punto de la pieza deformada está a < 0,5 mm (PROVISIONAL) del punto de la piel
  deformada. La bolita no se hunde: distancia firmada de sus vértices al plano de la piel ≥ −0,5 mm (PROVISIONAL).
- Pesos: 4 como máximo y suman 1 en todas las piezas.
- Guardar y abrir (`Preset.to_dict`/`from_dict` y `.gmolde`): la lista vuelve igual; sin piercings, el texto del
  preset es idéntico. Exportar: el `.glb` lleva las mallas `piercing_*` con piel y expresiones; sin piercings, el
  `.glb` sale igual que antes.
- Otra especie sin `piercings.json`: lista vacía de puntos, sin errores.
- Control negativo: pesos del vértice A solo (sin baricéntricas), sin las formas de expresión, o sin recolocar al
  cambiar las formas → FALLO.
- Se relanzan: tatuajes, presets, exportar, `probar_glb` y la autoprueba.

## 7. Trampas

- La oreja y el septum son zonas pequeñas: un vértice mal elegido deja el aro en el aire. El script imprime los índices
  y la prueba mide la distancia; el aspecto lo juzga el responsable.
- `Jaw` mueve el labio inferior: el piercing del labio lo sigue por los pesos, no por la forma (D69).
- Los nombres de los archivos, en minúsculas; los puntos con `_l`/`_r` como las zonas de los tatuajes.
- GPU en float y CPU en double: comparar con tolerancia.

## 8. Decisiones tomadas (D78, 2026-12-13, usuario)

- **P1 — Cómo sigue a la piel:** A) copia los pesos de los 3 vértices de su punto (sigue a poses, formas y
  expresiones; sale en el `.glb` como pieza normal). B) colgado del hueso más cercano: descartada.
- **P2 — Cómo se hacen:** A) por código, como el halo (aro, bolita, barra, aro con bolita). B) `.glb` desde
  `assets_3d_codex/`: descartada.
- **P3 — Dónde se guardan:** A) lista propia de hasta 12, campo opcional `"piercings"` del preset sin subir VERSION.
  B) piezas normales de la pestaña Piezas: descartada (cada pieza solo se puede poner una vez).
