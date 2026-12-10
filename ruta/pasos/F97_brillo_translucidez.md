# F97 — `probar_brillo_translucidez` en rojo

Nivel: simple.

**Qué:** con la luz de frente, la translucidez cambiaba la imagen (2 672 píxeles en clara, 2 616 en oscura) y los brillos de cara pasaban del 5 % (7 645 y 11 172 píxeles).

**Archivos:** `pruebas/godot/probar_brillo_translucidez.gd`.

**Diseño:** no es el shader ni la luz: lo rompió M34 (parpadeo y micro-movimientos de ojos con azar, encendidos por defecto en `body_view.gd`), igual que en F96. Entre capturas los ojos se movían. Se añade `view.life_on = false` tras `gaze_mode`, como en las demás pruebas con capturas. No cambia lo que mide la prueba ni sus límites.

**Resultado:** TODO BIEN dos veces seguidas, con ventana (`DISPLAY=:1`): translucidez de frente 0; contraluz cara 29 181 y mano 12 681 (clara), 8 173 y 14 237 (oscura); brillos cara 4 973 (clara) y 4 703 (oscura), mano 0 (límite 5 120). Control negativo: `through_amount = 0.0` en `toon_soft.gdshader` → 2 FALLOS (contraluz: cara 0, mano 0); deshecho, verde.
