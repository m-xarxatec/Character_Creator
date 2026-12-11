# M70 — Color del contorno por zona en Acabado (estudio)

> Ficha del 2026-12-11 (nivel: medio). SOLO ESTUDIO: no se ha cambiado código. Falta que el usuario elija el formato (§4).
> Leído: `style_library.gd` (M8/M9), `body_material.gd` (`line_zones`, `set_line_zone`, `_outline_color`, copia al .tres),
> `outline.gdshader`, `preset.gd` (VERSION 4, `OPTIONAL_FIELDS`, D77), `project_io.gd`, `finish_panel.gd`, `glb_exporter.gd`.

## 1. Qué existe hoy

- El estilo (`estilos/*.json`, M8) trae `"contorno": {"grosor_px", "color", "zonas": {zona: {grosor, max_mm, color?}}}`.
  Las zonas son `cuerpo`, `cara`, `manos`, `pelo`, `piezas` (M9). El `color` de una zona es opcional; sin él, el del contorno.
- Se convierte a `style["zonas_contorno"]` y queda en el meta `zonas_contorno` del material; `set_line_zone` lo pasa al
  shader (`outline_color`, `face_color`, `hand_color`). El estilo se queda en el programa (no se guarda en el personaje).
- El preset (`"preset"` dentro del `.gmolde`) guarda solo el NOMBRE del estilo, y `acabado` (grosor, borde, rim) y `piel`.
  Hoy no guarda ningún color de contorno: cambiar el color = editar el JSON del estilo (o crear otro estilo).
- Acabado ya cambia el grosor global (`width_px`) y `outline_tint` (tinte de la línea con el color de la piel), pero no el color.
- `.glb`: no lleva contorno (ya era así). `.tres`: lleva los parámetros del shader del contorno, así que el color elegido
  llegaría solo si queda puesto en el material (no hace falta tocar `glb_exporter.gd`).

## 2. Qué cambiaría al guardarlo

Un color nuevo por zona que el estilo no trae. Sin guardarlo, al volver a abrir el proyecto se pierde.

## 3. Opciones de formato

**A (recomendada). Campo opcional nuevo `"contorno"` en el preset, sin subir VERSION** (el mismo camino que `"tatuajes"`,
D77: `OPTIONAL_FIELDS`, se escribe solo si no es el del estilo, se lee si está). Forma: `"contorno": {"cara": [r,g,b],
"manos": [r,g,b], "cuerpo": …, "pelo": …, "piezas": …}`, solo las zonas cambiadas (puede ser `{}`).
- Proyectos y presets antiguos: no tienen el campo, abren igual con los colores del estilo. Los de serie no se tocan.
- El código GM2 y el `.gmolde` lo llevan solos (guardan el preset entero). Un programa viejo que lea un archivo nuevo lo
  rechazaría por campo desconocido: es lo mismo que ya pasa con `tatuajes` (D18: se rechaza lo de una versión más nueva).
- Sirve para el rumbo de gama alta: es un ajuste por personaje (como los editores de Illusion, colores de línea por parte)
  y queda abierto a añadir más zonas (cejas, ropa) sin otro formato.
- Cambios de código previstos (para cuando se apruebe): `preset.gd` (campo opcional y su lectura estricta), `preset_file.gd`
  (guardar/aplicar), `body_material.gd` (`set_line_color(mesh, zona, color)` que actualiza el meta `zonas_contorno` y
  llama a `set_line_zone`; también el cuerpo y las piezas), `finish_panel.gd` (selectores de color, con Deshacer en
  `_finish_state`), `ayuda_interfaz.csv`, prueba nueva. Los selectores van dentro de la sección que ya existe, sin quitar sitio al visor.

**B. Dejarlo solo en el archivo del estilo.** No cambia lo guardado ni los proyectos, pero el usuario no puede elegirlo en
Acabado y cada color nuevo exige un JSON nuevo. No cumple M70.

**C. Meterlo en `"acabado"` (números).** Mala idea: `acabado` es estricto (rechaza claves desconocidas), se escribe siempre
y tiene solo números con rango; obligaría a subir VERSION y a migrar los presets.

**D. Guardar el estilo entero dentro del proyecto.** Es lo más completo (cualquier cambio de estilo viaja con el personaje)
pero es un formato grande, con riesgo de duplicar y desfasar el estilo del programa. Mejor como tarea futura aparte.

## 4. Decisión (2026-12-11)

El usuario APRUEBA la opción A (campo opcional `"contorno"` en el preset, sin subir versión). Hecho: ver PLAN.md. Los colores elegidos viven en `BodyMaterial.line_colors` (estático, como `soft_enabled`).

## 5. Pruebas previstas (cuando se apruebe)

- Guardar/abrir: ida y vuelta con y sin colores; un preset sin el campo abre igual (los de serie, intactos).
- El color elegido llega al shader del cuerpo, las piezas y el `.tres` (comparar el parámetro tras exportar).
- Control negativo: no aplicar el campo al abrir y ver que salta.
- `revisar_interfaz.gd` solo en Acabado (ningún problema nuevo).
