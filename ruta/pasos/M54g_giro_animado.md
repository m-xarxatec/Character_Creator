# M54g — Giro animado (secuencia PNG y APNG)

> Ficha del 2026-12-10 (nivel: medio). Fila M54g del listado. Necesita M13 (hoja de giro), M54c (formatos) y F90 (tope).

## 1. Objetivo y «Hecho cuando»

Botón «Guardar giro animado» en el Estudio: el personaje da una vuelta en `GIRO_FRAMES` vistas, guardadas como secuencia
(`giro_<fecha>/000.png`, `001.png`…) y como un APNG (`giro_<fecha>.png`, bucle infinito, `GIRO_DELAY_MS` por fotograma).
Hecho cuando la prueba comprueba: N archivos del mismo tamaño y con la proporción del formato; el APNG con la firma PNG,
`acTL` con `num_frames` = N y `num_plays` = 0, `fcTL`/`fdAT` con números de secuencia consecutivos desde 0, CRC32
correctos en todos los fragmentos, y que `Image.load_png_from_buffer` lo abre igual que `000.png`. Que gire en
Firefox/Chrome/Krita lo comprueba el usuario.

## 2. Diseño

Decisión clave (una frase): **el APNG se arma reempaquetando los PNG que ya hace Godot (sus IDAT pasan a ser los fdAT),
sin codificar nada nuestro salvo el CRC32 con tabla propia** (Godot no tiene CRC32 en `PackedByteArray`; `HashingContext`
solo hace MD5/SHA).

- **Núcleo** `godot/addons/creador/apng_writer.gd` (nuevo, MIT): `encode(frames: Array[Image], delay_ms) -> PackedByteArray`
  (vacío si no hay fotogramas o no miden igual) y `crc32(bytes)`. Cada fotograma en RGBA8 → `save_png_to_buffer()`; se leen
  sus fragmentos. Salida: firma + IHDR del primero + `acTL` + auxiliares del primero antes de IDAT (sRGB…) + por fotograma
  `fcTL` (todo el lienzo, `dispose_op` 0, `blend_op` 0 = SOURCE) y sus datos (IDAT en el primero; en los demás, un `fdAT`
  por IDAT con su número de secuencia) + IEND.
- **Núcleo** `studio_photo.gd`: `GIRO_FRAMES` y `GIRO_DELAY_MS` (# PROVISIONAL).
- **Estudio** `godot/app/studio_view.gd`: `save_turn(folder, scale) -> Error`: la cámara de la hoja (`_sheet_camera`),
  tamaño `photo_size(vista de la proporción del formato, escala)`, gira el personaje `360/N` grados por vista (como
  `save_sheet`), recorta al formato (`crop_to_ratio`) y aplica el tope (`fit_side`, F90). Guarda la secuencia en `folder/`
  y el APNG en `folder + ".png"`. Referencia y rejilla, solo si «Sale en la foto» (ya lo hace `_render`).
- **Panel** `godot/app/studio_panel.gd`: botón «Guardar giro animado» junto a la hoja de giro; `save_turn()`.

## 3. Archivos

`godot/addons/creador/apng_writer.gd` (nuevo), `godot/addons/creador/studio_photo.gd`, `godot/app/studio_view.gd`,
`godot/app/studio_panel.gd`, `pruebas/godot/probar_giro_animado.gd` (nueva), `GameMolde listado de tareas.md`, `PLAN.md`,
`revision-visual.md`. No se tocan: `.gmolde`, `.glb`, presets, manifiesto, malla base, huesos.

## 4. Pruebas

`DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_giro_animado.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')`
Con imágenes sintéticas (sin ventana) para el escritor; con ventana, `save_turn` real. Además, `probar_foto_estudio` y
`probar_formatos_vineta`. Validación extra con un script de Python (biblioteca estándar) en el scratchpad.
Que detecta el fallo: escribir mal un CRC o saltarse un número de secuencia -> fallan «CRC» o «secuencia».
