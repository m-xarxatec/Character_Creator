# SH.15 — Luz Héroe, y cada estilo con la suya

> Ficha del 2026-12-20 (nivel: medio, en dos subpasos). Los valores de las luces son PROVISIONALES: los juzga el responsable. El código está escrito y probado: `ruta/codigo/sh10_luz/SH.15a.patch` y `SH.15b.patch`. Colocarlo es nivel simple.

## 1. Objetivo y «Hecho cuando»

- **SH.15a, las luces:** una luz nueva, Héroe (principal cálida y dos bordes fríos), y el contraluz «a los dos lados». Neón recupera el celeste que perdió en SH.12.
- **SH.15b, cada estilo con la suya:** al elegir Semirrealista, la vista pasa de Estudio a Héroe y, en el PC, aparece la sombra suave de pliegues y contactos. Al volver al Anime, vuelve Estudio. Si elegiste tú otra luz, no se toca.

Hecho cuando: `probar_presets_luz`, `probar_ajustes` y `probar_estilos` dan TODO BIEN.

## 2. Nivel de modelo

Simple: aplicar, probar y mirar.

## 3. Contexto mínimo

- `preview_light.gd` entero.
- `body_view.gd`: `set_preview_light()` y `set_style_name()`.
- `style_library.gd`: la parte de "luz" en `read()`.
- `main.gd`: `set_light()`.

## 4. Archivos

| Subpaso | Se cambian | Pruebas |
| --- | --- | --- |
| SH.15a | `preview_light.gd`, `settings_dialog.gd`, `body_view.gd` | `probar_presets_luz.gd`, `probar_ajustes.gd` |
| SH.15b | `style_library.gd`, `estilos/semirrealista.json`, `body_view.gd`, `main.gd` | `probar_presets_luz.gd`, `probar_estilos.gd` |

No se toca «Estudio»: las capturas de las pruebas dependen de ella.

## 5. Diseño

- `contraluz_doble` (0 a 1): otro contraluz, reflejado al otro lado, con esa parte de la intensidad. A 0 está apagado y no cuesta nada. En Ajustes sale como «A los dos lados». Los ajustes guardados de antes lo leen como 0.
- En el archivo del estilo, "luz" admite dos campos opcionales: `"vista"` (la luz que le va; sin él, `"estudio"`) y `"oclusion"`. El formato sigue en la versión 1.
- `BodyView.style_changed` avisa del cambio y `main.gd` pone la luz. **No la guarda:** en los ajustes solo queda la que eliges tú.
- La oclusión (SSAO) solo existe en Forward+. En Android no se enciende.

## 6. Prueba

Sin ventana: `probar_presets_luz.gd`, `probar_ajustes.gd`, `probar_estilos.gd` y `probar_luz_continua.gd`.

Que detecta el fallo: en `main.gd`, quitar `body_view.style_changed.connect(…)` → «semirrealista: pasa de «estudio» a «héroe»».

## 7. Trampas conocidas

- Al abrir el programa sale la luz guardada, aunque el estilo sea otro: es la que elegiste tú.
- Con Héroe, la piel muy clara llega al tope del rojo en el centro del brillo. El verde y el azul conservan la forma.
- La oclusión mide en metros, no en píxeles: sale igual en las fotos a 2× y 4×.

## 8. Juicio visual

`(ulimit -v 8000000; timeout 900 godot --path godot)`. Para comparar: `pruebas/capturas/sh10_muestras/semirrealista.png` y `neon.png`.

1. Semirrealista con Héroe, con ropa y con armadura: ¿es el Overwatch que elegiste?
2. Gira la cámara hasta la espalda: ¿se ve bien o queda muy clara?
3. Neón en los dos estilos: ¿te gusta con el celeste de lado?
4. Día, Atardecer, Noche, Mazmorra y Vela en semirrealista: ¿alguna queda muy oscura o muy quemada?
5. ¿Va fluido en tu PC con Semirrealista? Aquí no se pudo medir con una tarjeta gráfica real.

## 9. Documentos

Con el paso b: `ruta/codigo/sh10_luz/SH.15b.docs.patch` (decisión D86, por confirmar por el responsable).

## 10. Si te atascas

Si va lento, prueba a poner `"oclusion": false` en `semirrealista.json` y dilo. Los colores y las intensidades los decide el responsable.
