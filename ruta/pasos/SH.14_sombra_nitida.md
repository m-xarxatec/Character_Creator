# SH.14 — Sombra nítida a cualquier distancia y en las hojas

> Ficha del 2026-12-20 (nivel: medio). Pedido del responsable: que las imágenes salgan igual que el editor. El código está escrito y probado: `ruta/codigo/sh10_luz/SH.14.patch`. Colocarlo es nivel simple.

## 1. Objetivo y «Hecho cuando»

Hoy la sombra se reparte siempre por 6 metros. De cerca, el borde sale a dientes; con un teleobjetivo del estudio (más de 6 m) no hay sombra; y en la hoja de giro, en el giro animado y en la de expresiones sale rota, porque la cámara ortográfica la reparte por 100 m.

Hecho cuando: `probar_sombra_nitida` da TODO BIEN y la sombra del cuello es la misma en el editor y en la hoja de giro.

## 2. Nivel de modelo

Simple: aplicar, probar y mirar.

## 3. Contexto mínimo

- `body_view.gd`: constante `SHADOW`, `_set_shadow()` y `_process()`.
- `studio_view.gd`: `_sheet_camera()` y `_face_camera()`.
- `piece_shader.gd`: `vertex()` dentro de `UNIFORMS`.

## 4. Archivos

Se cambian `body_view.gd`, `studio_view.gd` y `piece_shader.gd`. Se crea `pruebas/godot/probar_sombra_nitida.gd`. No se tocan los límites de `probar_sombra.gd`.

## 5. Diseño

- `BodyView._fit_shadow()`, cada fotograma: la sombra llega hasta 1,5 m por detrás del punto que mira la cámara (`SHADOW_REACH`), en saltos de 0,25 m para que el borde no tiemble al acercarse.
- En ortográfica, Godot no mira ese alcance: usa los planos de la cámara. Se ajustan a 4 m por delante y por detrás (`ORTHO_REACH`), y al volver a la perspectiva quedan como antes.
- Las cámaras de las hojas, igual: de 8 a 12 m en lugar de 0,05 a 100.
- **La ropa se daba sombra a sí misma.** Las piezas se adelantan hasta 15 mm hacia la cámara para tapar la piel, y en el mapa de sombra ese adelanto iba hacia la luz. Con la sombra más fina se veía una trama en la chaqueta. Ahora, en ese mapa, la pieza se queda en su sitio (`IN_SHADOW_PASS`).

## 6. Prueba

- `probar_sombra_nitida.gd`: sin ventana y con ventana. Los comandos están en su cabecera.
- Con ventana: `probar_sombra.gd`, `probar_foto_estudio.gd`, `probar_giro_animado.gd` y `probar_hoja_expresiones.gd`, como antes.

Límites PROVISIONALES: `SPARE` 2 m (medido: 1,5) y `SAME` 2/255 (medido: 0; sin el arreglo de las piezas, 19).

Que detecta el fallo: en `piece_shader.gd`, `if (!IN_SHADOW_PASS) {` → `if (true) {` → «la pieza adelantada no se da sombra a sí misma».

## 7. Trampas conocidas

- En ortográfica, un objeto del estudio a más de 4 m por detrás del personaje deja de verse.
- `directional_shadow_fade_start` vale 1: si se baja, la sombra se apaga antes de llegar al personaje en las hojas.

## 8. Juicio visual

`(ulimit -v 8000000; timeout 900 godot --path godot)`. Para comparar: `pruebas/capturas/sh10_muestras/hoja_de_giro.png`.

1. Acércate a la cara: ¿el borde de la sombra del cuello sale liso?
2. Pose › Escena › Cámara, lente de 135 mm: ¿hay sombra?
3. Pose › Foto, guardar la hoja de giro: ¿la sombra del cuello es la del editor?

## 9. Documentos

Solo el listado y `PLAN.md`.

## 10. Si te atascas

Si aparece una trama o manchas en la ropa, dime en qué prenda y con qué luz. No subas `bias` sin proponerlo.
