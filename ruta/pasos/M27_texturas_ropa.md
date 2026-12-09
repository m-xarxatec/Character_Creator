# M27 — Texturas en la ropa: trama de tela, metal rayado y escamas

> Ficha del 2026-12-09 (nivel: medio). Fila M27 del listado; idea de `mz_material_por_zona.md` §7 («un parámetro
> `textura` opcional»). Escrita tras leer `materiales.json`, `material_library.gd`, `piece_shader.gd`, `zone_export.gd`,
> `material_editor.gd`, D66 y las pruebas `probar_materiales.gd` y `probar_textura_pieza.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** cada material puede llevar una textura hecha con cuentas en el shader (sin imágenes): trama de tela,
metal rayado o escamas, con fuerza y tamaño. Se elige en el editor de materiales («Más»).
**Hecho cuando:**
1. `materiales.json` tiene tres parámetros nuevos, opcionales: `textura` (0 ninguna, 1 trama, 2 rayado, 3 escamas),
   `textura_fuerza` y `textura_tamano`. Ningún material de serie cambia de aspecto (todos con `textura` = 0).
2. Con ventana, una pieza con cada textura muestra un dibujo (varía), distinto entre las tres; sin textura o con
   fuerza 0, el color es liso.
3. El editor de materiales tiene «Textura» (lista), «Fuerza de la textura» y «Tamaño de la textura».
4. El `.glb` sale igual que sin textura (ver §4, exportación).

## 2. Qué no entra (PARADA)

- **La piel** (M75): no se toca `toon_soft.gdshader` ni `body_material.gd`. El código de la textura queda en un archivo
  propio (`material_pattern.gd`) para pegarlo luego en la piel, que con sus UV puede llamar a `mt_value(tipo, UV × n)`.
- **Hornear la textura en el `.glb`:** la mayoría de piezas no tiene UV (9 de ~55 generadores las escriben), así que
  no hay dónde pintarla. Se apunta como idea nueva en el listado.
- Presets, `manifiesto.json`, formato del proyecto, malla y huesos: no se tocan.

## 3. Archivos

- Nuevo: `godot/addons/creador/material_pattern.gd` (código del shader de las texturas, reutilizable).
- Tocados: `materiales.json` (3 parámetros), `material_library.gd` (`to_shader`: 3 valores de zona),
  `piece_shader.gd` (3 arrays de zona, la normal de la malla y el tono en `PICK`), `godot/app/material_editor.gd`
  (3 controles en «Más»; la esfera de la vista previa a tamaño real).
- Pruebas: nueva `pruebas/godot/probar_texturas_ropa.gd`; se ponen al día `probar_materiales.gd` (14 parámetros) y
  `probar_textura_pieza.gd` (los 3 arrays nuevos, a 0).
- Documentos: listado (M27 y la idea nueva), `PLAN.md`, `revision-visual.md`.

## 4. Diseño

- **Dónde se dibuja:** en el objeto, no en la UV: `mt_triplanar` proyecta el dibujo en los tres planos (x, y, z) según
  la normal. Usa la posición de la malla, como el pelaje de MZ.7: al animar puede deslizarse un poco.
- **Tres dibujos** (`mt_value(tipo, p)`, de 0 surco a 1 relieve, p en celdas):
  trama = hilos que pasan por encima y por debajo en damero; rayado = rayas finas a lo largo con fuerza al azar y alguna
  más honda; escamas = filas desplazadas media escama, con el borde redondo abajo y oscuro.
- **Cómo se aplica:** `color *= mt_tone(...)`: 1 en el relieve y `1 − MT_DEPTH × fuerza` en el surco. Toca el color, así
  vale para todos los estilos, el metal y la transparencia sin más reemplazos.
- **Valores** (`to_shader`): `zone_tex` = tipo redondeado; `zone_tex_strength` = fuerza (0 si no hay textura);
  `zone_tex_cell` = metros por celda, de `TEX_CELL_MIN` a `TEX_CELL_MAX` según el tamaño (PROVISIONAL).
- **Exportación:** `ZoneExport.read` no lee los valores nuevos: el `.glb` sale como sin textura (mismo color y
  rugosidad, sin imágenes nuevas), igual que el borde de luz y la suavidad. No es pintura de piel, así que D66 no aplica.
- **Archivos guardados:** un parámetro que falta toma su valor por defecto; un material propio guardado antes de M27 se
  lee igual. Un programa anterior avisa del parámetro desconocido y lo ignora.
- **Deshacer:** el editor de materiales no usa `editor.watch` (guarda materiales en disco, no el proyecto): no cambia.

## 5. Prueba (`probar_texturas_ropa.gd`)

- Sin ventana: los 3 parámetros con su rango; todos los de serie sin textura; `to_shader` (tipo, fuerza 0 sin textura,
  celda); los 6 shaders de pieza (2 estilos × opaco/transparente, y la capa de pelo) llevan el código; `ZoneExport`
  da el mismo material con y sin textura.
- Con ventana (`--ventana`): cuadrado mirando a la cámara, `unlit`; desviación del color con cada textura, sin ella y
  con fuerza 0; diferencia entre las tres. Editor de materiales: los 3 controles cambian lo que se edita.
- Control negativo: en `mt_tone`, devolver siempre 1.0 → fallan las de «varía» (hecho y deshecho).

## 6. Juicio visual

Lo juzga el responsable (`revision-visual.md`, sección M27).
