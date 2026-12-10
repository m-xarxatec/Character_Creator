# F96 — `probar_materiales_piel` y `probar_piel_mojada` en rojo

Nivel: simple.

**Qué:** con el material o Mojado a 0, la imagen no volvía a ser la de antes (materiales: 301 y 286 píxeles; mojada: 0 en clara y 2 637 en oscura).

**Archivos:** `pruebas/godot/probar_materiales_piel.gd`, `pruebas/godot/probar_piel_mojada.gd`.

**Diseño:** no es un uniforme que no vuelve: los uniforms vuelven a 0 (lo mira «Acabado: a 0 … uniforms a 0»). Lo rompió M34 (parpadeo y micro-movimientos de ojos con azar, encendidos por defecto en `body_view.gd`): entre la primera captura y la última los ojos se movían. Las demás pruebas con capturas ya ponen `view.life_on = false`; estas dos no. Se añade esa línea tras `gaze_mode`. No cambia lo que mide la prueba ni sus límites.

**Resultado:** TODO BIEN las dos, dos veces seguidas, con ventana (`DISPLAY=:1`), diferencia 0. Control negativo: en `body_material.set_skin`, no volver `skin_mat_gloss` a 0 → 6 FALLOS en materiales (vuelta a 0: 14 778); no poner `wet_amount` a 0 → 2 FALLOS en mojada; deshecho, verde.
