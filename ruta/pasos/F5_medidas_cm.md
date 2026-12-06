# F5 — Medidas en cm

> Ficha del 2026-12-06 (nivel: simple). Código pequeño y una prueba.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la barra de estado, además de altura y cabezas, diga la envergadura, el largo de pierna y el ancho de hombros en cm, y se actualice al mover un deslizador.

**Hecho cuando:** `probar_medidas.gd` da TODO BIEN con las comprobaciones nuevas y el control negativo salta.

## 2. Nivel de modelo

**Simple.**

## 3. Archivos

- Nuevo `godot/addons/creador/body_lengths.gd`: `BodyLengths.measure(puntos, skeleton)` → `{span, leg, shoulders}` en metros (núcleo, sin interfaz).
- `godot/app/measures.gd`: `measure()` suma esas tres claves (mismo método y mismos puntos que la altura).
- `godot/app/status_bar.gd`: segunda etiqueta (`lengths_label`, estilo «Pista») tras la de altura y cabezas.
- `pruebas/godot/probar_medidas.gd`: `_check_lengths`.
- No se toca: malla, huesos, shaders, exportación, `main.gd` (ya llama a `refresh_measures`). F18 (cintura y volumen) es otra tarea.

## 4. Diseño

- Envergadura: el reposo del editor no es la pose T, así que no se mide el ancho de la malla. Se suman huesos (pose independiente): hombro a hombro + por lado hombro→codo→muñeca→dedo medio, y una falange más como punta.
- Pierna: articulación de la cadera (media de ambos lados) menos el punto más bajo. Hombros: de articulación a articulación.
- Texto: `envergadura 168 cm  ·  pierna 87 cm  ·  hombros 34 cm`.

## 5. Pruebas y controles negativos

Neutro en rango humano; envergadura frente a la malla horneada entera en pose T (margen 3 cm); Altura y Brazo suben la envergadura, Pierna la pierna, Hombros los hombros; la barra dice el texto. Control: quitar el término de hombros de la suma y ver que salta.

## 6. Trampas

- La malla en reposo no está en T: medirla en X daba 1,05 m.
- La envergadura por huesos es aproximada (la punta es una estimación), por eso el margen de 3 cm.
