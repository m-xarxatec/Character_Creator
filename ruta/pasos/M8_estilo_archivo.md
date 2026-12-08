# M8 — Estilo como archivo

> Ficha del 2026-12-08 (nivel: medio). Fila M8 del listado. Escrita tras leer `body_material.gd` (`set_style`,
> `default_finish`, `standalone`), `preset.gd`, `material_library.gd` (cómo se guardan ya los datos del núcleo),
> `app/body_view.gd` (`set_anime_style`, `_set_shadow`), `app/finish_panel.gd`, `app/preset_file.gd`,
> `export_presets.cfg`, `probar_acabado.gd` y `probar_presets.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** sombras, contorno y luz de cada estilo en un archivo; un estilo nuevo es un archivo nuevo, sin tocar código.
**Hecho cuando:** `anime` y `clasico` salen de sus archivos con **exactamente** los valores de hoy; un archivo nuevo
aparece solo en Acabado y se aplica; un archivo roto da un error claro y no se lista; las pruebas de material,
acabado, presets, línea y toon siguen igual.

## 2. Diseño

1. **Dónde:** `godot/addons/creador/estilos/<nombre>.json`, junto al núcleo (como `materiales.json`): el núcleo
   no depende de `datos/` ni de la interfaz y el addon lleva sus estilos. El nombre del archivo es el del estilo
   (el que guarda el preset en `"estilo"`). `export_presets.cfg`: `addons/creador/estilos/*` en `include_filter`.
2. **Formato** (`"formato": "gamemolde-estilo"`, `"version": 1`; todos los campos obligatorios):
   `nombre` (en Acabado), `orden` (número; menor, antes), `sombreado` (`"toon"` = clásico o `"toon_soft"` = anime:
   el shader del núcleo), `material` (sombras y luz del shader: claves de `DEFAULTS`/`SOFT_DEFAULTS` que no son
   colores del usuario, piel, `unlit` ni de la boca; la que falta, la del shader), `contorno` (`grosor_px`, `color`),
   `luz` (`sombra_proyectada`: la luz del editor proyecta sombra, D53). Colores `[r, g, b]` en [0, 1]. Clave o
   campo desconocido, tipo o rango mal (los de `FINISH`): error con el nombre del archivo.
3. **Núcleo:** `style_library.gd` (`StyleLibrary`, sin interfaz): `names()` (los que se leen bien, por `orden`),
   `read(nombre)` (diccionario listo o `{"error": …}`), `use(malla, nombre, pieza)`, `default_finish(nombre)`.
   `BodyMaterial.set_style(malla, soft, pieza, estilo := {})`: con estilo, sus valores, acabado y color de línea;
   sin él, como hoy. Guarda el nombre en el material (`style_id`); `standalone` copia el color de línea de la malla.
4. **Preset:** el campo `"estilo"` no cambia (mismo nombre y valores): ahora vale cualquier estilo que se lea bien.
   **No cambia el formato** ni la versión (4). Su acabado de partida es el del archivo del estilo.
5. **Interfaz:** en Acabado, el interruptor «Estilo anime» pasa a una lista «Estilo» (`OptionButton`) con los nombres
   de `names()`. La sección Piel se ve con el sombreado anime. `BodyView.set_style_name(nombre)`; `set_anime_style`
   e `is_anime_style` siguen (las usan muchas pruebas). Los parámetros de la sombra (6 m, bias…) siguen en `SHADOW`.
6. La piel de partida (`SKIN_START`) no entra en el archivo (no es sombra, contorno ni luz; sale en los presets).

## 3. Archivos

- Nuevos: `godot/addons/creador/style_library.gd`, `godot/addons/creador/estilos/anime.json` y `clasico.json`,
  `pruebas/godot/probar_estilos.gd`.
- Cambian: `body_material.gd`, `preset.gd`, `app/body_view.gd`, `app/finish_panel.gd`, `app/preset_file.gd`,
  `export_presets.cfg` (una línea), `probar_acabado.gd` (elige el estilo en la lista en vez del interruptor; comprueba
  lo mismo).
- No se tocan: shaders, `SKIN_START`, formato del preset y del `.gmolde`, presets de serie, `.glb`.

## 4. Prueba (`probar_estilos.gd`, sin ventana)

- `names()` da `anime`, `clasico`; cada archivo lista todas sus claves y vale lo de hoy (`DEFAULTS`/`SOFT_DEFAULTS`,
  `default_finish`, `OUTLINE_DEFAULTS`, sombra solo en anime).
- Mismo material: `apply` + `set_style(bool)` de antes y `StyleLibrary.use` dan los mismos parámetros (cuerpo y contorno).
- Un archivo nuevo en una carpeta de prueba aparece en `names()` y se aplica (y volver a anime deja lo de anime).
- Roto (JSON mal, clave desconocida, sombreado inventado, grosor fuera de rango, color mal): error claro, no se lista.
- Control negativo: cambiar un valor de `anime.json` y no pasar `estilo` en `use`.
- Además: `probar_material`, `probar_acabado`, `probar_presets`, `probar_linea`, `probar_toon_soft`, `probar_proyecto`,
  `probar_ventana`, autoprueba.

## 5. Juicio visual

Ninguno de aspecto (mismos valores). Interfaz: la lista «Estilo» en Acabado en lugar del interruptor.
