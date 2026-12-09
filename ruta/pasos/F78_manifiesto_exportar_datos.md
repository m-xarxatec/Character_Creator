# F78 — `exportar_datos.py` conserva los PNG de piel en el manifiesto

> Ficha del 2026-12-09 (nivel: simple). Fila F78 del listado. Escrita tras leer `blender/exportar_datos.py` (`manifest`) y `blender/generar_zonas_piel.py`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** al regenerar `datos/humana/`, el manifiesto sigue llevando el sha256 de `grosor.png`, `maquillaje.png` y `regiones.png`.
**Hecho cuando:**
1. `manifest()` incluye esos tres PNG si existen en la carpeta, con su sha256 real (igual que `piel.png`).
2. `version` y formato del manifiesto, presets, malla y `godot/datos/` sin cambios.

## 2. Archivos

- Tocado: `blender/exportar_datos.py` (constante `EXTRA_SKIN_FILES` y `manifest`). Prueba nueva: `pruebas/fase_6/probar_manifiesto_f78.py`.
- No se tocan: formato, presets, malla, `godot/datos/humana/manifiesto.json`.

## 3. Diseño

Los PNG los escribe `generar_zonas_piel.py` después de exportar, así que se tratan como `piel.png`: opcionales, y entran si están en la carpeta.

## 4. Prueba

Con Blender sin ventana, solo `manifest()` con una malla y un rig falsos, sobre una copia en el scratchpad: los `files` deben coincidir con el manifiesto actual.
