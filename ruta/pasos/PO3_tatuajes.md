# PO.3 — Tatuajes (D1)

> Ficha del 2026-12-09 (nivel: fuerte, Opus 5.5 high). Fila D1 del listado; fase PO (`po_piel_y_ojos.md` §A.4, D62).
> Escrita tras leer `preset.gd` (FIELDS estrictos, VERSION 4), `project_file.gd`, `skin_paint.gd`, `face_paint.gd`,
> `body_material.gd` (`_used_skin_maps`, `EXPORT_ZONES_SIZE`), `glb_exporter.gd` (`start`, `compute`),
> `finish_panel.gd` (SECTIONS), `body_editor.gd` (`watch`, M16), `export_presets.cfg` y las fichas M4 y M24a.
> **Aprobada el 2026-12-09 (D77):** A, proyección 3D escrita en UV, solo anime, sección en Acabado, `.tres` a 512².
> PO.3a hecho el 2026-12-09.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** ponerse tatuajes de una biblioteca, colocarlos en una zona del cuerpo y que sigan a la piel. El mismo
sistema sirve después para M23 (cicatrices, lunares y marcas) y D19 (manchas, rayas, escamas) con **otra biblioteca**.
**Hecho cuando:**
1. Hay una biblioteca de serie con 8 diseños propios generados por código (script que los regenera).
2. Un tatuaje se pone en una zona de una lista y se mueve, gira, escala, cambia de color y opacidad, y se copia en
   espejo al otro lado. Hasta `MAX_TATTOOS` = 12 a la vez (PROVISIONAL, el de `po_piel_y_ojos.md`).
3. Sigue a la piel: con otra pose o con las formas del cuerpo cambiadas está en el mismo sitio de la piel.
4. Se ve en el editor, sale pintado en el `.glb` (D66) y viaja en el `.tres`.
5. Se guarda y se abre con el preset y el `.gmolde`; sin tatuajes, todo sale **idéntico** a antes.
6. Añadir una biblioteca (M23) es añadir una carpeta y una línea de datos, sin tocar código.

## 2. Qué ya está y qué no entra

- **Ya está:** la piel horneada en CPU (`SkinPaint.skin_image`, M4), la capa de pintura facial (M24a), la máscara que
  oculta la piel bajo la ropa (12.1b), Deshacer con estado vivo (`BodyEditor.watch`, M16).
- **No entra:** clic sobre el cuerpo para colocar (idea al listado, PO.3c); piercings (PO.4); cicatrices (M23);
  deformar el diseño a mano; tatuajes en piezas (solo la piel del cuerpo).

## 3. Pasos

| Subpaso | Qué deja hecho | Nivel |
| --- | --- | --- |
| **PO.3a** | Núcleo (bibliotecas, zonas, proyección, capa), biblioteca de serie y su script, shader, `.glb`, `.tres`, guardado | Fuerte |
| **PO.3b** | Interfaz (sección «Tatuajes» en Acabado), Deshacer, bibliotecas del usuario (`user://tatuajes/`) | Medio |

## 4. Archivos (PO.3a)

- Nuevos (núcleo): `godot/addons/creador/tattoo_library.gd` (lee bibliotecas y zonas), `tattoo_paint.gd` (proyección
  y capa, en cualquier hilo).
- Nuevos (datos, viajan por `datos/*` del `include_filter`): `godot/datos/tatuajes/bibliotecas.json`,
  `godot/datos/tatuajes/zonas.json`, `godot/datos/tatuajes/serie/biblioteca.json` y sus 8 PNG.
- Nuevo (script): `scripts/generar_tatuajes.py` (python3 + numpy, sin PIL ni Blender: PNG escrito con `zlib`).
- Tocados: `toon_soft.gdshader`, `body_material.gd`, `skin_paint.gd`, `glb_exporter.gd`, `preset.gd` (núcleo);
  `godot/app/preset_file.gd` (aplicar al abrir).
- Prueba nueva: `pruebas/godot/probar_tatuajes.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`,
  `godot/datos/LICENCIA.txt` (una línea: diseños propios generados por script, CC0 como el resto de `datos/`).
- No se tocan: presets de serie, `manifiesto.json`, `datos/humana/`, malla base, huesos, renderizador, `toon.gdshader`
  (ver §8, P3).

## 5. Diseño

1. **Bibliotecas.** `datos/tatuajes/bibliotecas.json`: `[{"id": "serie", "nombre": "Tatuajes", "carpeta": "serie"}]`.
   Cada carpeta tiene `biblioteca.json`: `{"disenos": [{"id": "rosa", "nombre": "Rosa", "archivo": "rosa.png"}, …]}`.
   M23 añade `{"id": "marcas", …}` y su carpeta. Cada diseño es un PNG RGBA de 512² (ancho = el tamaño del tatuaje).
   PO.3b: cada carpeta de `user://tatuajes/` es una biblioteca más, sin json (nombre = carpeta, diseños = sus PNG,
   ≤ 1024² y ≤ 2 MB; los demás se saltan con aviso).
2. **Zonas** (`datos/tatuajes/zonas.json`), por hueso humanoide (vale para cualquier especie con el esqueleto de
   `SkeletonProfileHumanoid`; 30 con los dos lados): `{"id": "antebrazo_l", "nombre": "Antebrazo izquierdo", "hueso": "LeftLowerArm",
   "t": 0.5, "hacia": "fuera"}` (`delante` +Z, `detras` −Z, `fuera`/`dentro` ±X según el lado). Unas 20: cuello,
   nuca, pecho, vientre, espalda alta y baja, hombro, brazo, antebrazo, muñeca, dorso de la mano, cadera, muslo,
   pantorrilla, tobillo y empeine, con su lado. El ancla es el vértice de la malla base, en pose T, más lejano en esa
   dirección cerca del punto del hueso; «arriba» del diseño = el hueso proyectado en el plano de la piel (+Y en el
   tronco).
3. **Un tatuaje** (lo que se guarda): `{"biblioteca": "serie", "diseno": "rosa", "zona": "antebrazo_l", "x": 0, "y": 0,
   "giro": 0, "tamano": 0.1, "color": [r, g, b], "a_color": false, "opacidad": 1, "espejo": false}`. `x`, `y` en
   metros sobre la piel (±0,2), `giro` en grados, `tamano` el ancho en metros (0,02–0,4). «Tinta»: alfa × color;
   «a color»: el RGB del PNG. «Espejo»: otra copia en la zona del otro lado, con x y giro invertidos y la imagen
   volteada. `TattooLibrary.clean(list)` recorta rangos y quita lo que sobra de 12.
4. **Proyección** (`TattooPaint.footprint`), sobre la **malla base en reposo** (sin formas): triángulos con los 3
   vértices cerca del centro (sin corte por `regiones.png`: medido, ningún vértice del cuerpo cae fuera de la piel; la
   boca la tapa luego su color oscuro); cada uno se rasteriza en UV (2048²) y cada texel saca su punto 3D (baricéntricas), lo pasa al
   plano del ancla y lee el diseño (bilineal). Se apaga entre 60° y 75° de normal respecto al ancla (no se estira ni
   salta al otro lado del brazo). Como es por triángulo, cruza las costuras de UV sin romperse (trampa de A.4).
   **Sigue a la piel por construcción:** se pinta en UV de la malla base, así que la pose y las formas lo mueven y lo
   estiran con la piel sin recalcular nada.
5. **Capa** (`TattooPaint.layer(mesh, tattoos) -> Image`): RGBA8 2048² (16 MB, PROVISIONAL), los
   tatuajes en orden (el último encima). Cachea la huella de cada tatuaje: color y opacidad solo recomponen.
   Objetivo: mover uno ≤ 0,1 s (PROVISIONAL, el de `po_piel_y_ojos.md` §2.5; se mide en PO.3a).
6. **Editor:** `BodyMaterial.set_tattoos(mesh, list)` guarda la lista en meta del material y pone
   `tattoo_layer` (sampler, `hint_default_transparent`) en toon_soft. El shader mezcla en lineal
   `mix(albedo, layer.rgb, layer.a)` después de la pintura facial y antes de la boca; la ropa lo tapa con la máscara
   de 12.1b, como al resto de la piel.
7. **`.glb`:** `GlbExporter.start` pasa la capa a `job["paint"]`; `SkinPaint.skin_image` la mezcla al final (mismas
   fórmulas que el shader). **`.tres`:** `_used_skin_maps` copia `tattoo_layer` solo si hay tatuajes, reducida a 512²
   (medido: +1,78 MB en el `.tres`; 1024² serían ≈ 14 MB, ver `EXPORT_ZONES_SIZE`).
8. **Guardado:** campo nuevo `"tatuajes"` en el preset (§8, P1). Como el preset va dentro del `.gmolde`, el proyecto
   no cambia. Un tatuaje de una biblioteca o diseño que no existe se conserva al guardar, no se pinta y avisa.
9. **Interfaz (PO.3b):** sección «Tatuajes» dentro de Acabado, tras «Pintura facial»: lista «Tatuaje 1…12» con
   «Añadir» y «Quitar»; Biblioteca, Diseño y Zona (desplegables); barras Horizontal, Vertical, Giro, Tamaño y
   Opacidad; Color; casillas «A color» y «Espejo». Deshacer: `editor.watch("tatuajes", …)`; un arrastre = un paso.

## 5b. PO.3b — archivos y diseño (hecho el 2026-12-09)

- Nuevo `godot/app/tattoo_panel.gd` (la sección; pinta al soltar la barra y el color al cerrar el selector; con
  teclado, a cada paso; `editor.watch("tatuajes", …)`: cada cambio = un paso). Tocados: `finish_panel.gd` (la pone tras
  «Pintura facial»; `setup(view, editor)`), `main.gd` (le pasa el editor), `tattoo_library.gd` (`add_folders`: las
  bibliotecas de `user://tatuajes/`). Prueba nueva `pruebas/godot/probar_tatuajes_panel.gd` (sin ventana).
- Medido al soltar (CPU, sin ventana): 0,046 s uno de 10 cm, 0,72 s uno de 40 cm; solo se recalcula la huella del que
  cambia (las demás, en caché). Sin vista previa durante el arrastre.

## 6. Prueba (`probar_tatuajes.gd`; CPU sin ventana, shader con ventana)

- Biblioteca: carga la de serie (8 diseños, todos 512² RGBA); una biblioteca de prueba en una carpeta temporal se
  añade solo con datos; un diseño roto se salta con aviso.
- Dos zonas (antebrazo izquierdo y espalda alta): pinta píxeles solo en la región de su zona (`regiones.png`), nada
  fuera de la caja de la huella; espejo pinta también la del otro lado.
- Sigue a la piel: la capa es idéntica con formas cambiadas; con una pose, el centroide 3D (piel deformada) de los
  texels pintados sigue a menos de 1 cm del ancla deformada (PROVISIONAL).
- Guardar y abrir (`Preset.to_dict`/`from_dict` y `.gmolde`): la lista vuelve igual; sin tatuajes, el texto del preset
  es idéntico al de antes. Exportar: el `.glb` lleva el tatuaje; el `.tres`, `tattoo_layer`. Shader: con un tatuaje
  cambia la zona; sin él, la imagen de antes.
- Control negativo: quitar el corte por región o el giro → FALLO.
- Se relanzan: pintura facial, piel mojada, material de piel, hornear piel, acabado, presets y la autoprueba.

## 7. Trampas

- `probar_acabado` exige una barra por clave de `SKIN`: los tatuajes **no** son claves de `SKIN`.
- GPU en float y CPU en double: comparar con tolerancia.
- Bibliotecas del usuario: nombres en minúsculas y rutas con `/`.
- Un PNG en `res://` lleva `.import`; leerlo como `species_data.gd` lee `piel.png`.

## 8. Decisiones para el responsable (antes de PO.3a)

- **P1 — Dónde se guarda.** El preset rechaza campos desconocidos (FIELDS estrictos). Propuesta **A)**: campo
  opcional `"tatuajes"` (lista) en el preset, **sin subir VERSION**: si falta, `[]`; solo se escribe si hay alguno.
  Presets de serie y `.gmolde` sin tocar; una versión vieja del programa no abriría un preset con tatuajes.
  **B)** VERSION 5 con migración 4→5 (`"tatuajes": []`): lo mismo, más formal, y todos los presets guardados
  cambian de texto. **C)** solo en el `.gmolde` (`CHARACTER_FIELDS`): no viajan en los presets. Recomendado: A.
- **P2 — Proyección en 3D vs. UV plano.** La ficha PO (A.4) proyecta en 3D para no romperse en las costuras; el
  encargo habla de «imagen colocada en UV». Propuesta: la de §5.4 (proyección 3D sobre la malla base, escrita en UV),
  que cumple las dos.
- **P3 — Estilo clásico.** Como el resto de la piel decorada (M24a), solo en anime (toon_soft) y en su `.glb`; o
  también en el clásico (tocar `toon.gdshader` y pintar el `.glb` clásico). Recomendado: solo anime ahora.
