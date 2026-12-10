# F99 — `probar_exportar_hilo` en rojo

Nivel: fuerte (toca la exportación).

**Qué:** mientras se exporta en un hilo, la ventana deja de dibujar 498–584 ms (límite `MAX_GAP_MS` 400).

**Archivos:** `godot/addons/creador/character_baker.gd` (`keep_expressions` y su uso en `_read_expressions`), `godot/addons/creador/species_data.gd` (la llama al cargar).

**Diagnóstico (medido con ventana, máquina en reposo, carga 0,05):** 3 tiradas: 547, 498 y 511 ms; estable, no es ruido. Por fases: `start_export` 200–219 ms, `after_bake` 91, `finish_export_begin` 47, `write_prepare` 14, `finish_export_end` 41; hilo `compute` peor 22 ms, `write_part` peor 48; hilo `compute_bake` **2 fotogramas en 579 ms, peor 567**. Dentro de `compute_bake`, el tirón es `CharacterBaker._morphs` del cuerpo: `surface_get_blend_shape_arrays(0)` lee las 460 formas de la malla (faltan 109 expresiones en la caché de la vista) y, aunque se llama desde el hilo, para el hilo principal ~550 ms (comprobado aislado: hilo que duerme, lee y duerme → un solo fotograma de 549 ms, justo durante la lectura). Sin cambiar la altura durante la exportación, igual (584 ms).

**Origen:** la lectura en el hilo es de la revisión del 9.7.3 (`d31b088`), que la sacó del principal suponiendo que en el hilo no paraba la ventana. El cuerpo pasó de 412 a 460 formas en F81 (`cuerpo.glb` 29,8 → 32,4 MB) y M5 añadió las 50 correcciones `expr_*`. F67 midió aún 253 ms; no se pudo aislar qué paso lo subió sin volver a un commit viejo (git es del usuario).

**Opciones (por decidir):** A) caché en memoria de las formas `expr_*` del cuerpo por malla, llenada una vez (el primer tirón se pasa a la carga o a la primera exportación; ~19 MB); B) leerlas al cargar la especie desde los datos y guardarlas con ella; C) aceptar y subir el límite (no recomendado: es un tirón real de medio segundo).

**Decidido (usuario, 2026-12-10): B.** Diseño: `CharacterBaker.keep_expressions(mesh)` lee una vez las formas de la malla y guarda solo las posiciones de las `expr_*` en un metadato del nodo, junto a la ArrayMesh de la que salen; `SpeciesData` la llama al cargar `cuerpo.glb`. `_read_expressions` las toma de ahí (si la malla es la misma) antes que pedirlas a `_morphs`. Sin tocar formato, manifiesto ni datos; el núcleo no nombra la interfaz.

**Prueba:** `probar_exportar_hilo.gd` con ventana, varias tiradas; `.glb` igual byte a byte (sha256) que antes del cambio; `probar_exportar.gd` y la autoprueba. Medir la carga y la memoria antes y después. Control negativo: sin el metadato, la prueba del hilo vuelve a saltar.

**Resultado (2026-12-10):** peor fotograma 359, 384 y 362 ms (antes 505); `.glb` con el mismo sha256 que antes. Carga de la especie +~300 ms y +19 MB. El tirón que queda (~370 ms) no es del hilo (`compute_bake` ya va en ~60 ms sin parar la ventana): es el primer fotograma del hilo principal tras `start_export`. El margen con el límite es corto (16–41 ms).
