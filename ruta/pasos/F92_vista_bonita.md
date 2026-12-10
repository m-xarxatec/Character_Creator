# F92 — `probar_vista_bonita` en rojo

Nivel: simple.

**Qué:** la prueba daba SCRIPT ERROR: no encontraba `light_turn` en `settings_dialog.gd`.

**Archivos:** `pruebas/godot/probar_vista_bonita.gd`.

**Diseño:** no faltaba nada en el código: SL.6 cambió los deslizadores de la luz a `settings.light_controls["giro"]` e `["intensidad"]`, y la prueba usaba los nombres viejos. Se usan los nuevos (tras `refresh_light(main.preview_light)`) y la rotación esperada es `PreviewLight.rotation(120, altura)`. El chequeo «la luz no se guarda» fallaba porque desde SL.6 la luz se guarda en los ajustes (`vista/luz`); está invertido y queda pendiente de que lo decida el usuario.

**Aprobado por el usuario (2026-12-10):** la prueba comprueba que la luz se guarda en los ajustes (`vista/luz`) y no en el personaje.

**Resultado:** TODO BIEN en 13 s con ventana (`DISPLAY=:1`). Control negativo: sumar 1 a la intensidad en `body_view.set_preview_light` hace saltar el chequeo 4; deshecho, vuelve a verde.
