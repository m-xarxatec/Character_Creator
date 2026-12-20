# SH.12 — Luces que no tiñen lo que no alcanzan

> Ficha del 2026-12-20 (nivel: fuerte el diseño, ya hecho; medio colocarlo). Decidido por el responsable el 2026-12-20: también en el anime. El código está escrito y probado: `ruta/codigo/sh10_luz/SH.12.patch`.

## 1. Objetivo y «Hecho cuando»

Hoy cada luz pone su color de sombra en todo el personaje, también donde no llega: una luz roja por detrás enrojece la cara. Ahora las luces de acento (contraluz, luces de color del estudio y las de las piezas) solo cuentan donde dan.

Hecho cuando:

- Una luz roja fuerte por detrás no cambia lo de delante (≤ 1/255).
- Con una sola luz, el anime sale idéntico a antes.
- `probar_luz_acento` da TODO BIEN sin ventana, con ventana en Forward+ y con ventana en Mobile.

## 2. Nivel de modelo

Medio: aplicar, probar y mirar. Si algo del shader no sale como aquí, parar y pasar a un modelo fuerte.

## 3. Contexto mínimo

- El final de `light()` en `godot/addons/creador/toon_soft.gdshader`.
- `piece_shader.gd`, `compose()`.
- SH.3 (`ruta/pasos/SH.3_luces_y_ambiente.md`) §5: por qué manda la luz más fuerte y no se suman.

## 4. Archivos

| Se cambian | Se crea |
| --- | --- |
| `toon_soft.gdshader`, `eye_layers.gdshader`, `eye_line.gdshader` (bloque común), `piece_shader.gd` | `pruebas/godot/probar_luz_acento.gd` |
| `body_view.gd`, `studio_lights.gd`, `piece_light.gd` (una línea en cada luz que crean) | |

Son siete archivos porque el bloque común va repetido en tres. No se tocan los presets de luz ni los estilos.

## 5. Diseño

- **La señal es el «Specular» de la luz** (`light_specular`), que `light()` lee como `SPECULAR_AMOUNT`. 1, el de serie en Godot: luz principal, como siempre. 0: luz de acento.
- En `light()`, antes del `max()`: `tone *= mix(clamp(max(lit, back), 0.0, 1.0), 1.0, main_light);`. Con 1 multiplica por 1 exacto; con 0 deja solo lo que la luz ilumina.
- El editor pone 0 en el contraluz, en `StudioLights` y en `PieceLight`. La principal se queda en 1.
- **En un juego** no cambia nada por sí solo: las luces de Godot vienen con 1. Quien quiera una luz de color que no tiña la sombra le pone Specular 0.
- **Translucidez** (orejas y dedos con la luz detrás, SL.3): lo que deja pasar una luz de acento se suma a lo que ya da la principal (`passed`). Con `max()` quedaría tapado.
- En las piezas, el metal y el brillo se calculan antes de esa línea.
- `eye_line.gdshader` recibe el mismo cambio que los otros dos.

## 6. Prueba

- `probar_luz_acento.gd`: sin ventana, con ventana y con ventana en Mobile. Los comandos están en su cabecera.
- Con ventana, sin más opciones: `probar_linea_ojo.gd`, `probar_base_ojo.gd` y `probar_brillo_translucidez.gd`.
- Sin ventana: `probar_luces_estudio.gd`, `probar_luz_pieza.gd` y `probar_luces_glb.gd`, como antes.

Límites PROVISIONALES: `SAME` 1/255 (medido: 0) y `CHANGES` 12/255 (medido: 52 a 72, el control negativo).

Que detecta el fallo: quitar la línea `tone *= mix(clamp(…` de `toon_soft.gdshader` → fallan «de acento, detrás» y «donde no llega, nada».

## 7. Trampas conocidas

- El bloque común es idéntico en los tres shaders. Si se cambia en uno, se cambia en los tres.
- `PieceShader.compose()` busca `float main_light = clamp(SPECULAR_AMOUNT, 0.0, 1.0);` como texto: si se reescribe, la ropa pierde el metal.
- La luz Neón se verá mucho más rosa: el celeste ya no tiñe lo de delante. Se retoca en SH.15a.

## 8. Juicio visual

`(ulimit -v 8000000; timeout 900 godot --path godot)`. Para comparar: `pruebas/capturas/sh10_muestras/anime_luces_de_color.png`.

1. Pose › Luces: pon una roja detrás del personaje. ¿La cara se queda con su color?
2. Pon una antorcha en la mano: ¿solo ilumina lo que tiene cerca?
3. Anime con la luz «Estudio»: ¿está igual que siempre?
4. Cuerpo › Piel › Translucidez a 1, con contraluz: ¿las orejas se encienden como antes?

## 9. Documentos

`ruta/codigo/sh10_luz/SH.12.docs.patch` (decisión D84).

## 10. Si te atascas

Si el anime con una sola luz cambia, para: es un fallo. No subas los límites.
