# MZ — Material por zona y editor de materiales

> Ficha del 2026-11-30 (nivel: fuerte). Escrita tras leer `main` (`fff2da1`) y `assets_extra` (`faaa6d6`): los 35 packs
> `claude_*`, los generadores de `assets_3d_codex/` y el material de las piezas (`body_view.gd`, `BodyMaterial`,
> `toon.gdshader`, `glb_exporter.gd`). **D61 decidida el 2026-11-30 (§8).** Límites marcados
> PROVISIONAL hasta medirlos. **Rama: `main`** en toda la fase (los assets nuevos siguen naciendo en `assets_extra`;
> nada de repartir una fase entre ramas, lección de la fase MP).

## 0. Por qué y de dónde partimos

- **Las zonas ya están pintadas.** Cada generador marca sus partes en `COLOR_0` con `r`, `g` y `b` a 0 o a 1 (hasta
  8 códigos; alfa = 1), con bordes nítidos (`claude_armadura_modular/zonas.py`). Ejemplo, el casco felino:
  `(0,0,0)` carcasa, `r` visor, `g` neón, `b` galones, `r+g` oscuro, `r+b` franjas y `g+b` metal.
- **Pero el programa no sabe qué significan.** En `pack.json` cada pieza solo trae `"colores": ["principal"]` y un
  `"color"`. Los nombres viven en los generadores (`ZONES = {...}`) y en `plan_assets.md`.
- **Hoy las piezas usan el material del cuerpo** (`BodyMaterial.apply`; el mismo color en `skin_color` y en
  `garment_color`: `body_view.gd:666-670` y `set_piece_color`). Al exportar: `StandardMaterial3D`, metálico 0 y
  rugosidad 1 (`glb_exporter.gd:242`).
- **Algunos assets están en varias piezas de un color** (casco de astronauta, sombrero, orejas, conejo y gorra). Para
  ellos, cada pieza es una sola zona.

**La idea:**
- Un solo shader de pieza.
- Una biblioteca de materiales, que son **datos** (valores de unos mismos parámetros), no shaders.
- Cada pack declara sus zonas.
- Un **editor de materiales** dentro del programa. Con él el responsable fija los materiales de serie, y los usuarios
  crean los suyos.
- Al exportar, cada zona es una superficie con su material glTF estándar.

Un asset nuevo solo pinta sus zonas y las lista. No se hace un material por asset.

## 1. Materiales de serie (borrador desde los assets de hoy)

**La asignación final la valida el responsable en MZ.1.**

| Material | Cómo se ve (estilo anime) | Zonas de los assets de hoy (ejemplos) |
| --- | --- | --- |
| **tela** | Mate, sombra en bandas (lo de hoy). También la licra mate | tela, maillot, lona, kigurumi, mono, falda, mangas, medias, puños, forro, franjas, cintas, cordones, ribetes, costuras, corpiño, volantes, logos, kanji, pompones, zonas con nombre de color |
| **satinado** | Brillo suave y ancho: seda, raso, licra brillante | qipao y sus adornos, traje futurista (clara), cuernos, hueso de las alas, garras |
| **cuero** | Mate con un reflejo corto y algo de borde | cuero (coraza, hombros, guanteletes, botas, chaqueta de la armadura), correas, cinturón |
| **metal** | Poco color propio; reflejo en franjas que se mueve al girar | acero, metal, hebillas, remaches, herrajes, tornillos, anillas, ojales, alamares, rejilla, adornos, galones, dorado, bronce |
| **plástico** | Reflejo nítido pequeño | carcasa del casco felino, goma (máscara, suelas), clips, filtro, panel del EVA |
| **látex** | Látex, vinilo o charol: reflejo grande y nítido, borde fuerte | vinilo (falda neos); posibles: leotardo negro, bikini, bodysuits (lo decide el responsable) |
| **gasa** | Tela semitransparente: se ve la piel, más opaca en los bordes | gasa (leotardo de mangas, vestido menta), membrana de las alas, mallas del body de la armadura |
| **cristal** | Casi invisible: reflejo y borde | visor (casco felino y pieza visor del astronauta), cristales de la máscara |
| **neón** | Brilla sin luz (emisión), sin sombra | neón (casco felino), luz (traje futurista) |
| **peluche** | Pelo corto y suave: sin corte duro entre luz y sombra, borde esponjoso y un ruido fino de pelo | pompones (kigurumi), borde de pelo del qipao, colas, interior de orejas de animal |

## 2. Formato (pensado para crecer)

**Parámetros (v1)**, los mismos para todos los materiales:
- `color`
- `brillo_tamano` y `brillo_fuerza`
- `metal` (reflejo en franjas)
- `borde` (borde de luz)
- `transparencia`
- `emision`
- `suavidad` (de la sombra)

Cada parámetro tiene rango y valor por defecto en el propio archivo.

**Materiales de serie:** `godot/addons/creador/materiales.json`.

```json
{"formato": "gamemolde-materiales", "version": 1,
 "parametros": {"brillo_fuerza": {"min": 0, "max": 1, "defecto": 0}, "...": {}},
 "materiales": [{"id": "metal", "nombre": "Metal", "valores": {"metal": 0.9, "brillo_fuerza": 0.7, "...": 0}}]}
```

- **Materiales propios:** `user://materiales/<id>.json`, en el mismo formato, con `"de": "metal"` (de qué material
  salen). Los de serie no se editan. Si alguien edita uno, se guarda como copia («Metal (mío)»).
- **Zonas de una pieza** (`pack.json`, opcional):
  `"zonas": [{"codigo": [0,0,0], "nombre": "Carcasa", "material": "plastico", "color": [r,g,b]}, ...]`.
  Sin `zonas`, la pieza es una sola zona `(0,0,0)` con su `color` y material `tela`.
- **`.gmolde`:** por pieza y zona, el material, el color y los parámetros cambiados. Además, **los valores completos
  de cada material propio usado**, para que el proyecto se vea igual en otro ordenador.

Reglas de crecimiento:

1. **Un parámetro nuevo siempre trae su valor por defecto:** los archivos viejos siguen valiendo sin tocarlos.
2. **La exportación traduce parámetros, no ids de material:** cualquier material, de serie o propio, se exporta solo.
3. **Los campos que no se conocen se ignoran con aviso.** Así un material de una versión futura no rompe una
   versión vieja.

## 3. Plan corto de implementación

| Subpaso | Entrega | Nivel | Modelo |
| --- | --- | --- | --- |
| **MZ.0** | Medir, sin cambiar nada: zonas reales de cada pieza, cómo se ven hoy y qué admite el renderizador | Medio | Sonnet 5.5 |
| **MZ.1** | Shader de pieza con zonas, `materiales.json` y el **editor de materiales** (versión sencilla). El responsable fija los 10 de serie | Fuerte | Opus 5.5 high |
| **MZ.2** | Núcleo: campo `zonas` en `pack.json`; la pieza puesta con sus zonas (y las transparentes bien ordenadas) | Fuerte | Opus 5.5 high |
| **MZ.3** | `zonas` en todos los packs, escritas por sus generadores | Simple | El barato |
| **MZ.4** | Panel de zonas en la pestaña de piezas; materiales propios (duplicar, renombrar, borrar); todo en el `.gmolde` | Medio | Sonnet 5.5 |
| **MZ.5** | Exportación: una superficie y un material glTF por zona; traducción a MToon en el VRM | Medio-fuerte | Opus 5.5 |
| **MZ.6** | La guía de assets explica las zonas y los materiales | Simple | El barato |
| **MZ.7** | **Pelaje con volumen** (capas o «shells») para el material peluche: colas, pompones, orejas | Fuerte | Opus 5.5 high |

### MZ.0 — Medir

1. `pruebas/godot/medir_zonas.gd`: por cada pieza, los códigos `COLOR_0` que hay, cuántos vértices tiene cada uno y si
   todos los valores son exactamente 0 o 1.
2. **Trampa ya vista:** el shader del cuerpo da significado a `COLOR` (`r` y `a`, prenda pintada; `g`, boca:
   `toon.gdshader:30-32`). Capturas de cómo se ven hoy el casco felino, la máscara y el bomber, en estilo anime y
   clásico. Confirma que las piezas necesitan su propio shader.
3. Qué renderizador usa el proyecto y si admite arrays de `uniform`, mezcla transparente sobre la piel opaca y emisión.
4. **Hecho cuando:** hay una tabla real de zonas por pieza que sustituye al borrador del §1, con las capturas y las
   respuestas.

### MZ.1 — Shader y editor de materiales

- **`godot/addons/creador/pieza.gdshader`:**
  - Código de zona = `round(r) + 2·round(g) + 4·round(b)`. Parámetros en arrays de 8 entradas, una por zona.
  - Sigue los estilos anime y clásico y el acabado (`set_finish`), igual que el cuerpo.
- **`godot/addons/creador/material_library.gd`:**
  - Lee `materiales.json` y `user://materiales/`, valida rangos y rellena los parámetros que falten con su valor por
    defecto.
  - Da los valores de un material por su id.
- **Editor de materiales:** una ventana del programa.
  - Vista previa: una esfera, y el maniquí con una pieza elegida (por defecto, el casco felino).
  - La lista de materiales y los deslizadores de cada parámetro.
  - Botones «duplicar», «guardar» y «volver al de serie».
  - En esta versión solo guarda materiales; asignarlos a zonas llega en MZ.4.
  - **El aspecto de la ventana lo decide el responsable:** antes, una maqueta en `diseno/`.
- **Modo responsable** (sin interfaz extra; por ejemplo `--editar-serie`): guarda en `materiales.json` en vez de en
  `user://`. Con él se fijan los 10 materiales de serie.
- **Riesgo a medir: la transparencia.** Gasa sobre piel y visor sobre la cara, vistos de frente, de lado y en
  movimiento. Si hace falta, las zonas transparentes van en una segunda superficie con material transparente, y las
  opacas siguen opacas.
- **Juicio visual del responsable:** los valores de los 10 materiales y si las zonas transparentes llevan contorno.

### MZ.2 — Núcleo

- **`PackLibrary`:** valida `zonas` (códigos 0/1 sin repetir; materiales que existan, si no, `tela` con aviso).
- **Al ponerse una pieza:** `pieza.gdshader` con sus zonas, y separación de las transparentes si MZ.1 lo decidió.
- **API en `body_view`:** `zone_color` / `set_zone_color` y `zone_material` / `set_zone_material`.
  `set_piece_color` cambia la zona `(0,0,0)`, para no romper nada.
- **Pruebas:**
  - `probar_packs`: zonas válidas e inválidas.
  - `probar_piezas`: con zonas, colores por zona; sin zonas, igual que hoy.
  - Que detecta el fallo: con todos los códigos a 0, falla.

### MZ.3 — Las zonas de los packs

- Cada generador escribe `zonas` desde su `ZONES` (nombre visible, material del §1 ya corregido y color de partida).
  Solo cambian los `pack.json`; el sha256 de cada `.glb` no cambia.
- Packs de varias piezas de un color: una zona por pieza, con su material (por ejemplo, el visor en cristal).
- Un pack por familia, como en MP.3. Hay que respetar los finales de línea CRLF de algunos generadores.

### MZ.4 — Panel de zonas y materiales propios

- En la pestaña de piezas, por cada pieza puesta:
  - la lista de sus zonas, con color y material (de serie o propio);
  - «editar material», que abre el editor de MZ.1 con ese material.
- **Materiales propios:** crear, duplicar, renombrar y borrar, en `user://materiales/`. Si se borra uno que está en
  uso, las zonas que lo usaban pasan al material de serie del que salió.
- **`.gmolde`:** zonas, más los valores completos de los materiales propios usados. Los proyectos viejos se abren igual.
- **El aspecto del panel lo decide el responsable** (maqueta antes).

### MZ.7 — Pelaje con volumen

- El material «peluche» (MZ.1) da el **aspecto** de pelo corto. MZ.7 le añade **volumen**: la zona se dibuja varias
  veces, cada capa un poco más fuera por la normal, con un ruido de pelos que se va recortando hacia fuera (técnica de
  capas o «shells»). Es lo pendiente «S» de `plan_assets.md`.
- Parámetros nuevos del material: `pelo_largo`, `pelo_densidad` y `capas` (por defecto 0: sin volumen). Siguen la regla
  de crecimiento del §2.
- **Coste:** cada capa es otra pasada sobre esa zona. Se mide (FPS con las colas puestas; `CAPAS_MAX` = 12,
  PROVISIONAL). En Mobile y Android, menos capas o ninguna.
- **Exportación:** el `.glb` lleva solo la capa base con el color (las capas son del editor). El `.tscn` de Godot puede
  llevar el material con capas.
- Juicio visual del responsable: largo, densidad y número de capas de partida, con las colas y los pompones.

### MZ.5 — Exportación

Al hornear, la pieza se parte en una superficie por zona, con su `StandardMaterial3D` traducido desde los parámetros:

| Parámetro | En glTF |
| --- | --- |
| `metal` | metálico |
| `brillo_tamano` y `brillo_fuerza` | rugosidad (más brillo, menos rugosidad) |
| `transparencia` | modo alfa y alfa |
| `emision` | emisión = color × emisión |

- **VRM:** MToon equivalente (color, sombra, borde, transparencia y emisión). Lo que el formato no admita se aproxima
  y se anota.
- **Pruebas:** `probar_glb` (una superficie por zona, materiales bien traducidos). El juicio en Blender es del
  responsable.

## 4. Hecho cuando (toda la fase)

1. Las piezas de los packs salen con sus zonas y materiales de partida, sin cambios en sus `.glb`.
2. El usuario cambia color y material de cada zona, crea materiales propios y todo se guarda y se abre en el `.gmolde`,
   también en otro ordenador.
3. El `.glb` exportado lleva un material glTF por zona, coherente en Blender y en Godot.
4. Gasa y cristal se ven bien con la cámara girando y con animación.
5. Las piezas sin `zonas`, los proyectos viejos y los archivos de materiales viejos funcionan igual.
6. Las zonas no añaden más de 0,05 s al ponerse una pieza (PROVISIONAL).

## 5. Trampas conocidas

- **`COLOR` ya tiene significado en el shader del cuerpo** (prenda pintada y boca). Las piezas no deben usar ese shader.
- **Códigos de zona:** se leen redondeados. Un generador que suavice el color en los bordes rompería las zonas.
- **Transparencia:** los problemas de orden aparecen solo entre dos transparentes (gasa sobre gasa). Lo opaco, siempre
  opaco.
- **Contorno (`outline.gdshader`) sobre lo transparente:** que lo tenga o no lo decide el responsable.
- **`StudioView` y `HairChains`** copian o rehacen materiales y mallas. Tienen que conservar zonas y materiales.
- **Límite de 8 zonas por pieza** (3 bits). Si algún asset necesita más, se parte en dos piezas, o se usa más adelante
  un canal extra (§7).
- **Los packs nuevos de `assets_extra`** (neos, leotardo de mangas, vestidos, cargo, monos…) también tienen zonas. Si
  están en la rama de trabajo, entran en MZ.3.

## 6. Juicio visual del responsable

- **MZ.1:** maqueta de la ventana; valores de los 10 materiales; contorno en lo transparente.
- **MZ.3:** repaso de los packs con sus materiales (por ejemplo, ¿el bikini es tela o látex?).
- **MZ.4:** maqueta del panel.
- **MZ.5:** el `.glb` en Blender.

El agente da los comandos para abrir cada cosa y no describe cómo se ve.

## 7. Expansión (no se hace en esta fase; va a `GameMolde listado de tareas.md`)

Todo esto cabe sin romper el formato v1:

- **Texturas por material:** trama de tela, metal rayado, escamas. Un parámetro `textura` opcional.
- **Compartir materiales:** un `.json` de material se importa como una pieza propia (misma validación). Más adelante,
  packs de materiales de la comunidad.
- **Más de 8 zonas:** un canal extra (`COLOR_0.a` o un segundo juego de UV) con más bits.
- **Zonas pintadas por el usuario** en el editor.
- **Materiales del cuerpo:** usar el mismo editor para la piel (brillo de sudor, maquillaje metálico…) y para los ojos.
- **Android:** el estudio de poses usa los mismos materiales, con menos efectos si el móvil no da para más.
- **Física de la ropa** (ficha aparte): falda plisada y faldones con cadenas, como el pelo.

## 8. Decisiones tomadas (D61, 2026-11-30)

- **P1 — Materiales de serie:** los 9 del borrador **más «peluche»** (10). Oro y plata salen del metal cambiando el
  color. El pelaje con volumen va en MZ.7.
- **P2 — Parámetros a la vista:** los principales (color, brillo, transparencia); el resto, en «más».
- **P3 — Rama:** `main`.
