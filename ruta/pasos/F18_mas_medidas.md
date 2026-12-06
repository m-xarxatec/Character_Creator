# F18 — Más medidas

> Ficha del 2026-12-06 (nivel: simple). Código pequeño y una prueba.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la barra de estado diga también el contorno de la cintura en cm y el volumen del cuerpo en litros, y se actualice al soltar un deslizador.

**Hecho cuando:** `probar_medidas.gd` da TODO BIEN con las comprobaciones nuevas y los controles negativos saltan.

## 2. Nivel de modelo

**Simple.**

## 3. Archivos

- Nuevo `godot/addons/creador/body_girth.gd` (núcleo, sin interfaz): `volume`, `waist_girth`, `section_points`, `hull_perimeter`.
- `godot/app/measures.gd`: `girth()` (cintura y volumen con la malla horneada); `waist_slice` y `torso_of` salen de `proportions()` (mismo resultado).
- `godot/app/main.gd` (`refresh_measures`) y `godot/app/status_bar.gd`: suman «cintura N cm · volumen N L».
- `pruebas/godot/probar_medidas.gd`: `_check_girth`.
- No se toca: malla, huesos, shaders, exportación.

## 4. Diseño

- Contorno: se corta con un plano horizontal, a la altura del corte más estrecho del torso, los triángulos con sus 3 vértices en el torso (sin brazos), y se mide la envolvente convexa de los puntos del corte. Elegida frente a encadenar el lazo: una cinta rodea la cintura, no entra en el ombligo, y no depende de la topología.
- Volumen: teorema de la divergencia (tetraedros con el origen) sobre toda la malla; valor absoluto (el giro de Godot es horario). La malla de MakeHuman es cerrada tras soldar vértices por posición (0 aristas abiertas, una sola pieza; las «abiertas» sin soldar son costuras de UV): sin error estimado por agujeros. La prenda base es solo color, no geometría. La bolsa de la boca forma parte de la pieza (volumen despreciable).
- Texto: `cintura 70 cm  ·  volumen 55 L`.

## 5. Pruebas y controles negativos

Caja conocida (volumen y perímetro exactos); neutro en rango; Cintura › Ancho y Grasa suben el contorno; Grasa y Altura suben el volumen; tiempo < 30 ms; la barra dice el texto. Controles: `/6` → `/5` y un segmento de menos en el perímetro.

## 6. Trampas

- Los vértices son float32: la caja da exacto solo a 1e-6.
- El volumen es del cuerpo MakeHuman (el neutro es delgado, ~55 L): los 60–80 L de un adulto son orientativos.
