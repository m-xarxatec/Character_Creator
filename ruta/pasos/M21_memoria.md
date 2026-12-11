# M21 — Memoria: los 0,48 GB de más al arrancar

> Ficha del 2026-12-08 (nivel: medio; §5, nivel fuerte). Fila M21 del listado. Origen: `IDEAS.md` del commit `ce77ab6` («0,83 → 1,31 GB
> al arrancar, medido el 2026-11-25»), con el método M5 de `ruta/RENDIMIENTO.md` (RSS del proceso con ventana, a los 20 s).
> Escrita tras leer `app/body_view.gd`, `app/style_view.gd`, `addons/creador/mesh_baker.gd`, `body_fit.gd`, `body_derived.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** saber en qué se va la RAM al arrancar y quitar lo que sobre si el arreglo es pequeño y seguro.
**Hecho cuando:** hay una medida por partes, repetible, y el culpable queda arreglado o propuesto aquí.

## 2. Archivos

- Nuevo: `pruebas/godot/medir_memoria.gd` (herramienta, sin límites; no es prueba).
- No se tocan: código del programa, formato, presets, malla base, huesos, renderizador, límites.

## 3. Medida (2026-12-08, GTX 1650, Forward+, Godot 4.7.2)

M5 hoy: **1.496–1.537 MB** (sube de 1,31 GB). Por partes, con
`(export DISPLAY=:1; ulimit -v 8000000; timeout 300 godot --path pruebas/godot -s medir_memoria.gd -- --solo-programa)`:

| Parte | MB de RSS | Cómo se sabe |
| --- | --- | --- |
| Godot + Vulkan + driver, sin nada nuestro | 543 | paso «inicio» |
| Subir el cuerpo a la tarjeta (14.517 vértices × **396 formas** = 117 MB de búfer) | +256 (driver) | prueba aislada: 0,65 MB de driver por forma; 0/100/200/396 formas → 0/64/128/256 |
| **Leer todas las formas desde la tarjeta** (`surface_get_blend_shape_arrays`, al primer refresco de `StyleView`/`MeshBaker`) | +256 (driver) | prueba aislada: leerlas una vez suma otros 256 y no se devuelven |
| Pico de esa lectura (las 396 formas como arrays: estática 488 MB → 262 tras el fotograma) | ~+230 (montón) | Godot lo libera, pero el montón (`[heap]`) no baja |
| Datos vivos de Godot (especie, piezas derivadas, cachés, interfaz) | +124 | `MEMORY_STATIC` 138 → 262 |
| Resto del montón (shaders, ventana) | ~+60 | |
| **Total** | **~1.510** | |

- Vídeo: 344 MB (búferes 133, texturas 72). Packs: el `scan` no suma nada (los `.glb` se abren al ponerlos).
- Los 256 MB del driver son búferes de subida/bajada de Godot que crecen hasta la mayor copia y **no se sueltan** (liberar
  la malla no los baja; una 2.ª malla igual los reutiliza: +0).
- De 286 a 396 formas (9.2, expresiones): +110 × 1,3 MB (subida + bajada) ≈ +142 MB; el resto del salto sale del pico de
  lectura, que crece igual.

## 4. Arreglo propuesto (NO aplicado: grande)

**Formas del cuerpo en la CPU, leídas del glTF:** `SpeciesData` guarda, antes de `generate_scene`, los desplazamientos de
cada forma del `ImporterMesh` (solo los vértices que se mueven), y `MeshBaker.shape_arrays`, `StyleView.refresh_async`,
`CharacterBaker` y `BodyFit` los usan en vez de leer la tarjeta.
- Ahorro esperado: ~256 MB de driver + ~230 MB de pico (≈ 0,45–0,5 GB); coste: la copia dispersa (por medir).
- Por qué no se aplica: toca 5 archivos del núcleo y de la interfaz (señal 1) y cambia de dónde salen las formas al
  exportar: necesita su ficha, aprobación y las pruebas de `.glb` (sha256 iguales).
- Lo de subir el cuerpo (256 MB) solo baja con menos formas en la tarjeta: cambio de malla/formato, fuera de M21.
- Descartado: `rendering_device/staging_buffer/max_size_mb` = 16 (`override.cfg`) no cambia nada (no comprobé que Godot leyera el archivo).

## 5. Resultado (2026-12-11): arreglo de la §4 aplicado (aprobado, nivel fuerte)

**Hecho:** `SpeciesData` llama a `MeshBaker.keep_shapes` con el `ImporterMesh` del glTF: guarda en la malla (metadato
`cpu_shapes`) la base y, por forma, solo los vértices que cambian (1,8 M entradas, 50 MB); las normales, cuantizadas como
las devuelve la tarjeta (octaedro de 2 × 16 bits, `gpu_normals`). `shape_arrays`, `cache_shapes`, `StyleView.refresh_async`,
`CharacterBaker._morphs` y `BodyFit._build_cache` la usan (`kept_shapes`, `dense_shape`, `read_shapes`); sin copia, como
antes. Sustituye la caché F99 (`keep_expressions`, borrada). Archivos: `mesh_baker.gd`, `species_data.gd`,
`character_baker.gd`, `body_fit.gd`, `app/style_view.gd`.

**Igual byte a byte:** las 460 formas de la copia = `surface_get_blend_shape_arrays`, con y sin ventana. Huella (script
en el scratchpad: `probar_exportar` t/a/b, `probar_exportar_hilo`, 3 presets —femenino con casquete y bikini, masculino
con chaqueta— exportados con y sin caché): 28 sha256 iguales (los `.tres` sin los id aleatorios) y 12 capturas de la
vista (anime y clásico, con `refresh_async` y con `refresh`) iguales píxel a píxel; «antes» sacada dos veces, idéntica.
Control negativo (redondear en vez de truncar las normales): 11 `.glb` cambian de sha256 (las capturas no).

**Memoria (M5, `medir_memoria.gd --solo-programa`, 2 tiradas):**

| | RSS | heap | driver | estática |
| --- | --- | --- | --- | --- |
| Antes | 1.659–1.660 MB | 707 | 607 | 353 |
| Después | 1.596 MB | 589 | 607 | 390 |

Ahorro: **64 MB**, no los ~480 esperados. Carga de las formas: 88 ms (antes, F99: 325 ms leyendo de la tarjeta).
Peor fotograma de `probar_exportar_hilo` (sin ventana): 58 ms (antes 184–185).

**Por qué el driver no baja (medido):** `surface_get_arrays(0)` de una malla con formas baja también el búfer de formas
(sonda: cargar 346 → `surface_get_arrays` 602 → `surface_get_blend_shape_arrays` 602). Basta una lectura de la base del
cuerpo (`StyleView.setup`, `MeshBaker.bake`, `_read_mesh`, ojos, encuadre…; 42 llamadas en 25 archivos) para los 256 MB.
Propuesta (no hecha): la base también en la CPU, igual byte a byte, leyéndola una vez de una malla temporal sin formas, y
que esas lecturas del cuerpo la usen. El pico de `shape_arrays` (todas las formas densas, ojos y encuadre al abrir)
sigue; quitarlo pide tocar `eye_mesh.gd`, `body_derived.gd` y `app/character_box.gd`.
