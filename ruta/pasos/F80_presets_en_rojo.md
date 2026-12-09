# F80 — `probar_presets.gd` en rojo (6 FALLOS)

Nivel: simple.

## Causa
M27, M27b y M30 añadieron 8 deslizadores a `deslizadores.csv` (12 claves: los de dos lados llevan `_l` y `_r`). Los 3 presets (`anime`, `femenino`, `masculino`) siguen con las claves de antes: ya no están «completos» y al cargar y guardar el texto cambia. Son los 6 FALLOS (3 de «completo/en el manifiesto», 3 de «mismo texto»). El manifiesto está bien.

## Arreglo propuesto (lo aprueba el usuario: tocar presets)
Añadir a los 3 `godot/datos/humana/presets/*.json`, a 0.5 (neutro del CSV): `thumb_size_l/_r`, `toe_size_l/_r`, `foot_width_l/_r`, `foot_length_l/_r`, `ankle`, `ear_height`, `ear_tilt`, `ear_elf`. Después regenerar los sha256 del manifiesto de esos 3 archivos. La prueba y los límites no cambian.

## Archivos
`godot/datos/humana/presets/{anime,femenino,masculino}.json`, `godot/datos/humana/manifiesto.json`.

## Prueba
`godot --headless --path pruebas/godot -s probar_presets.gd` en verde.

## Hecho
Las 12 claves a 0.5 añadidas a los 3 presets (orden alfabético) y sus 3 sha256 recalculados en el manifiesto. `probar_presets.gd` TODO BIEN y autoprueba TODO BIEN. Control negativo: sin `ankle` en anime.json la prueba ya no llega a TODO BIEN.
