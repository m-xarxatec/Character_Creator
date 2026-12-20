# SH.13 — Semirrealista tipo Overwatch

> Ficha del 2026-12-20 (nivel: fuerte el diseño, ya hecho; medio colocarlo). Aspecto elegido por el responsable el 2026-12-20: Overwatch; lo demás vendrá de texturas y assets. El código está escrito y probado: `ruta/codigo/sh10_luz/SH.13.patch`.

## 1. Objetivo y «Hecho cuando»

Que el semirrealista tenga volumen: sombra más honda, luces que se suman, brillo según la rugosidad y relieve sin cuadritos. El anime no cambia.

Hecho cuando: `probar_semirrealista` da TODO BIEN (sin ventana, con ventana en Forward+ y en Mobile) y te gusta lo que ves.

## 2. Nivel de modelo

Medio: aplicar, probar y mirar. Tocar la fórmula es nivel fuerte.

## 3. Contexto mínimo

- `light()` en `godot/addons/creador/toon_soft.gdshader`.
- `godot/addons/creador/estilos/semirrealista.json`.
- `BodyView._copy_light()`.

## 4. Archivos

| Se cambian | Se crea |
| --- | --- |
| `toon_soft.gdshader`, `eye_layers.gdshader`, `eye_line.gdshader` (bloque común), `piece_shader.gd`, `body_material.gd` | `pruebas/godot/probar_semirrealista.gd` |
| `estilos/semirrealista.json`, `estilos/anime.json` (las claves nuevas), `body_view.gd`, `finish_panel.gd` (una palabra), `probar_dibujo_piel_relieve.gd` (lee la fórmula del relieve del shader) | |

No se toca el formato del preset ni el del `.gmolde`. No hay barras nuevas.

## 5. Diseño

- **Un interruptor:** `real_light` (0 anime, 1 semirrealista), en el archivo del estilo. Con 0, cada cuenta da lo de antes.
- **Sombra:** lo que queda en ella es «Relleno» (`fill_strength`) × el color de sombra, algo frío por arriba y cálido por abajo. Hace de luz ambiente sin HDRI: funciona igual en Android y en las imágenes, y no cambia D48.
- **Las luces se suman.** Lo iluminado va a `DIFFUSE_LIGHT` con `+=`; la sombra de la luz principal, a `SPECULAR_LIGHT` con `max()`. Son dos acumuladores, así que el orden de las luces no importa. Con una sola luz, la suma da el mismo tono que la fórmula de siempre.
- **Contraluz:** luce entero en el borde y al 45 % (`ACCENT_FLAT`) en lo que mira a la cámara, para que no queme al girarla.
- **Brillo:** «Brillo» (`gloss_strength`) mueve un reflejo con la rugosidad `real_rough` (0,56), no la mancha del anime.
- **Relieve:** la pendiente sale de `relieve.png`, un punto a cada lado, no de restar píxeles de pantalla.
- **Ropa, pelo y ojos:** `_copy_light` les copia `real_light`, `shade_strength` y «Relleno».
- **Metal de las piezas:** con las luces de acento refleja la cuarta parte (`ACCENT_METAL`); si no, se quemaba.

Valores de serie: «Relleno» 0,7 (Estilo › Sombreado › Luz), «Brillo» 0,6 (Cuerpo › Piel), «Músculos» 0,45 y «Surcos» 0,4 (Cuerpo › Piel › Relieve). Con menos relleno y más de lo demás, el aspecto se acerca a Tekken.

## 6. Prueba

- `probar_semirrealista.gd`: sin ventana, con ventana y con ventana en Mobile. Los comandos están en su cabecera.
- Sin ventana: `probar_luz_continua.gd`, `probar_relieve_bump.gd`, `probar_dibujo_piel_relieve.gd`, `probar_estilos.gd`, `probar_materiales.gd` y `probar_luz_acento.gd`, como antes.

Límites PROVISIONALES: `DEEPER` 1,1 (medido: 1,34 en PC), `SUM` 3/255 (medido: 1) y `MAX_GREEN` 240 (medido: 217).

Que detecta el fallo: en `toon_soft.gdshader`, cambiar `DIFFUSE_LIGHT += tone + passed - floor_tone;` por `DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, tone + passed - floor_tone);` → falla «dos luces de delante se suman» (medido: 8/255).

## 7. Trampas conocidas

- **Un personaje ya guardado en semirrealista conserva sus barras de antes** y se verá más oscuro de lo previsto. No se convierte solo, para no pisar lo que ajustaste. Dos salidas: poner a mano los cuatro valores de §5, o el botón ↺ del panel Estilo, que devuelve todo el acabado a lo de serie, también el color de la piel y las pecas.
- Hasta SH.15 falta la luz Héroe: con «Estudio» no hay contraluz y el aspecto queda a medias.
- `SPECULAR_LIGHT` no se multiplica por el color de la piel; por eso la fórmula lleva `* ALBEDO`.

## 8. Juicio visual

`(ulimit -v 8000000; timeout 900 godot --path godot)`, personaje nuevo, Estilo › Sombreado › Semirrealista. Para comparar: `pruebas/capturas/sh10_muestras/semirrealista.png` y `semirrealista_cuerpo.png` (con la luz Héroe, que llega en SH.15).

1. ¿La sombra y el volumen son lo que querías? Si no, dime si más o menos en «Relleno» y en «Brillo».
2. Acércate a la barriga y a los brazos: ¿el relieve se ve liso, sin cuadritos?
3. Vuelve al Anime: ¿está igual que siempre?

## 9. Documentos

`ruta/codigo/sh10_luz/SH.13.docs.patch` (decisión D85).

## 10. Si te atascas

Si el anime cambia o sale un `SHADER ERROR`, para y deshaz el parche. Los valores del estilo los decide el responsable: propónlos, no los cambies.
