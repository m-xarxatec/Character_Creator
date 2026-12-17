# D15 — Especies sencillas

> Ficha del 2026-12-17 (nivel: simple). Fila D15 del listado. Versión mínima pedida por el usuario: solo deslizadores y
> colores, sin piezas (ni colmillos, ni barba, ni pelo) y sin gigante. Usa los deslizadores de D14 («Hueso largo» y
> «Hueso grueso»). Rama `trabajo-b`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** empezar un personaje orco, enano o elfo desde la ventana «Nuevo personaje».
**Hecho cuando:**
1. La ventana «Nuevo personaje» tiene un desplegable «Especie»: Humano (las tarjetas de siempre) y una entrada por cada
   preset de `godot/datos/humana/presets/especies/`. Con otra especie, la fila muestra solo su tarjeta.
2. Elegir la tarjeta abre el preset entero (cuerpo y colores) como personaje nuevo (`open_example`: Guardar no lo pisa).
3. Tres presets: **Orco** (verde, robusto, panzón y grueso), **Enano** (bajo, ancho, manos y pies grandes, piel cálida),
   **Elfo** (pálido, esbelto, orejas de elfo). Cada uno con su miniatura.
4. Una especie futura con la misma malla = un `.json` y su `.png` en esa carpeta, sin código.

## 2. Diseño

- Misma malla y misma especie `humana` del manifiesto: son presets, no bases nuevas (ficha 16, «Especies con la misma
  malla»). El formato del preset no cambia.
- Carpeta aparte (`presets/especies/`) para que no salgan en la galería «Género» (que solo cambia el cuerpo, no colores).
- Miniaturas: `generar_miniaturas.gd -- especies` (solo las de esa carpeta).

## 3. Archivos

`godot/app/start_screen.gd`, `godot/app/main.gd` (conectar), `godot/datos/humana/presets/especies/{orco,enano,elfo}.json`
y sus `.png` / `.png.import`, `pruebas/godot/generar_miniaturas.gd` (argumento), `pruebas/godot/probar_especies.gd`.

## 4. Pruebas

`probar_especies.gd`: los 3 presets cargan sin error ni claves desconocidas y tienen miniatura; el desplegable lista
Humano + 3; con Orco solo se ve su tarjeta; elegirla pone su cuerpo y piel verde sin ruta. También `probar_inicio.gd`
(la ventana sigue cabiendo).

## 5. Fuera

Colmillos, barba, pelo y orejas como piezas; gigante; variantes por género. Decisión del usuario (2026-12-17):
las especies se quedan sencillas; no se apuntan en el listado.
