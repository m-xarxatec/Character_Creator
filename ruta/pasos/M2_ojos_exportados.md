# M2 — Ojos en el `.glb` (OV.3)

> Ficha del 2026-12-07 (nivel: medio-fuerte). Tarea M2 del listado. Escrita tras leer `eye_texture.gd`, `eye_layers.gdshader`,
> `eye_mesh.gd`, `eye_gaze.gd`, `eye_style.gd`, `glb_exporter.gd` (`_bake_eye`) y `probar_glb.gd` (`--ojos`).
> **D65** (decidida por el coordinador por delegación del usuario): opción C ahora, diseño B para el VRM.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que el ojo del `.glb` se vea como el del editor (el estilo de OV.2), en cualquier programa y sin nuestro shader.
**Hecho cuando:** la textura horneada lleva el estilo completo de cada ojo, con prueba nueva que exporta, relee y muestrea, y
controles negativos.

## 2. Archivos

- Tocado: `godot/addons/creador/eye_texture.gd` (valores de serie y cuentas de OV.2).
- Nuevo: `pruebas/godot/probar_ojo_exportado.gd`.
- Documentos: esta ficha, `ruta/DECISIONES.md` (D65), listado (M2 y fila M2b), `PLAN.md`, `revision-visual.md`.
- No se tocan: `eye_layers.gdshader`, `eye_mesh.gd`, `eye_gaze.gd`, `glb_exporter.gd`, `blender/`, `godot/datos/`, presets,
  huesos y pesos, `CLAUDE.md` (la fila «Esqueleto» no cambia: `LeftEye`/`RightEye` siguen sin pesos).

## 3. Medido antes (2026-12-07)

- `ojo_l`/`ojo_r` en el `.glb`: 412 vértices cada uno, `StandardMaterial3D` con textura 256×256 (horneado en CPU de AC.6b),
  pesos 100 % a `Head`, sin formas. `LeftEye`/`RightEye`: sin pesos. Cuerpo: 14 517 vértices.
- La textura lleva el color y el tamaño del iris (iris azul → 14 748 píxeles azules, 0 rojos), pero **no** el estilo de OV.2:
  segundo color, rayas, tamaño y forma de la pupila, estilo, número y tamaño de los brillos, humedad ni sombra del párpado
  (`EyeTexture.eye_values` solo lee las claves de `EYE_DEFAULTS`, que no las tenían).
- `.glb` de 1 815 864 bytes (personaje de serie con iris azul y pupila de gato).

## 4. Por qué no se pesa el ojo entero a su hueso (medido)

El ojo es **una** malla (blanco + iris) que llena la abertura de los párpados; `LeftEye` está ~11 mm detrás del centro del
lazo (`ojos.json` `centro` − hueso = 5,0 / −1,8 / 10,8 mm). Si se pesara al 100 % a su hueso:
- girar 25° (`MIRADA_MAX`) a un lado: el vértice que más se mueve, 7,5 mm; el que más avanza, 6,3 mm hacia delante (atraviesa
  la piel del párpado); el iris solo se desplaza 4,1 mm (en el editor, 6,8 mm);
- girar 12° arriba: 3,6 mm y 3,2 mm hacia delante.

## 5. Decisión (D65)

**C ahora:** textura horneada completa; la mirada no sale en el `.glb` (el ojo mira al frente).
**B para la fase VRM** (fila M2b): como VRoid, el blanco sigue pesado a `Head` y el iris (con pupila y brillos fijos) va en una
malla aparte, transparente, un poco por delante, pesada al 100 % a `LeftEye`/`RightEye`; el VRM lleva `lookAt` de tipo hueso.
Riesgos de B: al girar, la malla del iris se inclina y, mirando muy a un lado, el iris puede asomar sobre el párpado o
cortarse por el borde del lazo (hay que limitar el giro o recortar el iris); suben a 10 + 2 las mallas del ojo (cambia lo que
espera `probar_glb --ojos`); la fila «Esqueleto» de `CLAUDE.md` pasaría a decir «`LeftEye` y `RightEye` con el peso del iris».
Sin VRM no se puede probar el `lookAt`, por eso va con él (D24 sigue sin decidir).

## 6. Diseño (C)

- `EYE_DEFAULTS` gana los uniforms de OV.2 (`iris_color2`, `iris_mix`, `iris_mode`, `iris_lines`, `pupil_size`,
  `pupil_shape`, `shine_style`, `shine_count`, `shine_size`, `tear`) y `lid_shade`, con los valores de serie del shader
  (`probar_glb --ojos` ya los compara con su texto). Así `eye_values` los lee del material de **cada** ojo (heterocromía).
- `Iris.color` copia `iris_layer` del shader (segundo color, rayas, `pupil_cover` con las 4 formas) y `shine_spots`
  (`shine_shape` con punto, ventana y estrella; 0 a 3 brillos; tamaño). `fwidth` se calcula por diferencias en un píxel.
- La sombra del párpado y la humedad dependen solo de la altura entre párpados (`UV2.x`, el campo de `_height_field`):
  se aplican al color final (en el shader van a las dos pasadas; mezclar con el mismo factor da lo mismo).
- **No se hornea** (depende de la vista o de la luz): `iris_depth`, `iris_flat`, `gaze` y `shine_follow`. Los brillos que
  siguen a la luz salen fijos, como con `shine_follow` = 0 (AC.5): una textura no sabe dónde está la luz del juego.
- Una sola fuente de verdad no es posible sin tarjeta gráfica (el horneado va en un hilo y con `--headless`): las cuentas
  siguen **copiadas** del shader, con los mismos nombres; los valores de serie y las constantes los vigila `probar_glb`.
- 256×256 se mantiene salvo que la medida del §7 diga que la pupila de gato o los brillos no caben.

## 7. Prueba

`(ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_ojo_exportado.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')`
Con valores distintos en cada ojo, exporta, relee el `.glb` y muestrea cada textura (posición del iris desde la caja de UV):
color del iris y del segundo color donde tocan, pupila oscura con su ancho, la de gato más alta que ancha, el brillo grande
claro donde cae (y no en el ojo con 0 brillos). Límites `# PROVISIONAL` con la medida real. Controles negativos: quitar la
pupila del horneado y quitar el segundo color.
Además: `generar_glb_piezas` + `probar_glb --ojos`, `probar_exportar` (+ `probar_glb_en_blender.py`), `probar_iris`
(ventana), `probar_pelo_proyecto_vacio`.

## 8. Resultado

**Hecho (C).** `probar_ojo_exportado`: TODO BIEN. Medidas (límites `# PROVISIONAL`): tono del iris a 0,7° / 2,5°,
segundo color a 2,1°, anillo sin segundo color a 2,5° (límite 15°); pupila 0,69 y 0,67 del iris de al lado (límite 0,75);
pupila redonda ×1,5: 3,62 mm, esperado 3,69 (±25 %); gato 0,77 × 11,63 mm (alto/ancho 15; límite 2); brillo 0,957 (límite
0,85); sin brillos 0,082 (límite 0,6). Controles negativos: sin pupila → 3 FALLOS; sin segundo color → 1 FALLO; deshechos.
Resolución: se queda en 256² (píxel 0,11 mm; la pupila de gato mide 7 px de ancho). `.glb` (iris azul, pupila de gato):
1 815 864 → 1 817 728 bytes. Con los ojos del editor, el `.glb` lleva ahora la sombra del párpado (`lid_shade` 0,28 de
`DEPTH_VALUES`), como se ve en el editor.
Pasan: `generar_glb_piezas` + `probar_glb --ojos`, `probar_exportar`, `probar_glb_en_blender.py`, `probar_iris` (ventana),
`probar_pelo_proyecto_vacio`. Ninguna prueba compara el `.glb` con una huella sha256 de referencia
(`probar_exportar_hilo` compara dos exportaciones de la misma ejecución): no se cambió ninguna.
