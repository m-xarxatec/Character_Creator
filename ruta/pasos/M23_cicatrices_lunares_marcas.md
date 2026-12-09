# M23 — Cicatrices, lunares y marcas

> Ficha del 2026-12-09 (nivel: medio). Fila M23 del listado. Usa el sistema de tatuajes de PO.3 (D77, `ruta/pasos/PO3_tatuajes.md`)
> con otra biblioteca. Escrita tras leer `tattoo_library.gd`, `tattoo_paint.gd` (`layer`, `anchor`, `_compose`),
> `body_material.gd` (`set_tattoos`, `set_color`), `tattoo_panel.gd` y `zonas.json`. Hecho el 2026-12-09.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** una biblioteca de 17 marcas (cicatrices, lunares y manchas) de estilo anime que se ven bien en piel clara y oscura.
**Hecho cuando:**
1. La carpeta `godot/datos/tatuajes/marcas/` y una línea en `bibliotecas.json` (sin tocar el preset ni su formato).
2. Cada diseño sale con su zona y tamaño de serie; las zonas de la cara existen.
3. El color sale de la piel: «tono» (más claro o más oscuro) y «rojo», en `biblioteca.json`; cambia solo al cambiar la piel.
4. Se guardan y se abren con el preset, y salen en el `.glb`.

## 2. Qué no entra

- Cambiar el preset (campo, versión), la malla, los huesos, el renderizador, `manifiesto.json` o los presets de serie.
- Ocultar Color y «A color» del panel para las marcas (idea: se apunta si confunde en la revisión).

## 3. Archivos

- Nuevos: `godot/datos/tatuajes/marcas/` (17 PNG + `biblioteca.json`), `pruebas/godot/probar_marcas.gd`.
- Datos: `bibliotecas.json` (una línea), `zonas.json` (ojo_l/r, mejilla_l/r, puente, boca), `godot/datos/LICENCIA.txt`.
- Script: `scripts/generar_tatuajes.py` (`... <carpeta> marcas`; la de serie sale idéntica).
- Núcleo: `tattoo_library.gd` (`entry`, `uses_tone`, `tone_color`, lee `tono`/`rojo`/`inicial`), `tattoo_paint.gd` (`layer(..., skin)`;
  zonas con `mover` y `recto`), `body_material.gd` (`skin_tone`; `set_color` repinta si hay marcas con tono). Interfaz: `tattoo_panel.gd` (aplica `inicial`).
- Pruebas tocadas: `probar_tatuajes.gd` (su biblioteca de prueba se llama «otra»: chocaba con «marcas») y `probar_tatuajes_panel.gd`.

## 4. Diseño

- `biblioteca.json` por diseño: `"tono"` (-1 a 1: mezcla con blanco o negro, en lineal, desde la piel), `"rojo"` (0 a 1: hacia un rojo
  cálido sacado de la piel), `"inicial"` (zona, x, y, giro, tamano, espejo, opacidad). Con `tono`, el color y «A color» del tatuaje no cuentan.
- Piel = `skin_color` × promedio de la textura base (`BodyMaterial.skin_tone`). Los de serie (sin `tono`) quedan idénticos.
- Zonas de la cara: parten de los ojos (`hasta` = el otro ojo) con `mover` (m) y `recto: true`: el ancla queda sobre el rayo y su normal es
  `hacia`, porque la normal de la malla en la cara es ruidosa (medido: la de «entre los ojos» salía a 0,68 de lado).

## 5. Señales de alarma que no han saltado

Sin campo nuevo en el preset (el tono se calcula al pintar); 9 archivos tocados, previstos arriba.
