# F90 — PNG del Estudio en Android

> Ficha del 2026-12-10 (nivel: simple). Fila F90 del listado. Sale de M50 («Fuera: el PNG de 4096 px en Android»).

## 1. Objetivo y «Hecho cuando»
Ninguna foto o hoja del Estudio guardada con la plataforma «android» mide más de 4096 px de lado (misma proporción). En PC, igual que antes.

## 2. Diseño
1. El núcleo no sabe de plataformas: `StudioPhoto.fit_side(image, max_side)` baja la imagen (proporción fija) si pasa del lado dado.
2. `studio_view._save` lo llama con `Platform.max_image_side()` (4096 en Android, 8192 en PC: la foto de PC ya topa en `MAX_SIDE`; la hoja de giro, hasta 5792 px, no cambia).
3. 4096 es dato de la plataforma (`MAX_IMAGE_SIDE` en `platform.gd`), no un límite de prueba.

## 3. Archivos
`godot/addons/creador/studio_photo.gd`, `godot/app/studio_view.gd`, `pruebas/godot/probar_plataforma.gd`.

## 4. Prueba
`probar_plataforma`: imagen de 5000×2500 con `fit_side(…, 4096)` = 4096×2048; con 8192 no cambia; y `_save` con `simulated = android` de una imagen de 5792×1448 guarda 4096×1024; en pc, 5792×1448.
