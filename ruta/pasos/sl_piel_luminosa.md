# SL — Piel luminosa: mejorar la luz del shader anime

> Ficha del 2026-11-30 (nivel: fuerte). Escrita tras leer `main` (`fff2da1`): `toon_soft.gdshader`, `body_material.gd`
> (`SKIN`, `SKIN_START`), `finish_panel.gd` y la escena de `body_view.gd`. **D63 decidida el
> 2026-11-30 (§7).** Límites PROVISIONAL hasta medirlos. Rama: `main` en toda la fase.

## 0. De dónde partimos

**El shader (`toon_soft.gdshader`):**
- Luz en una banda con `smoothstep`.
- Sombra de color propio (`shade_of`: más saturada y girada hacia el rojo).
- Borde de luz (`rim`, 0,075, muy flojo).
- Banda cálida entre luz y sombra (`edge`, SH.3c; de partida 0,6) y brillo suave de piel (`gloss`, SH.3d; 0,35).
- `face_light`, que pone más luz en la cara.
- `ground_weight`, que solo oscurece lo que mira hacia abajo.
- Varias luces con `max()` (SH.3a), sin sumarse.

**La escena (`body_view.gd:474-482`):**
- Una sola luz direccional.
- Luz ambiente a 0.
- **Sin resplandor (glow) ni tonemap.**

**Por qué la piel se ve «apagada»:** la sombra no recibe ninguna luz de relleno; el borde de luz es casi invisible;
nada brilla de verdad (sin HDR ni resplandor); y no hay luz que atraviese las zonas finas (orejas, nariz, dedos), que
es lo que da sensación de piel viva en el anime.

## 1. Mejoras propuestas

Cada mejora es un deslizador del panel «Acabado», con su valor de partida. **A 0 la imagen sale idéntica a la de hoy.**

| Mejora | Qué hace | Dónde | Coste |
| --- | --- | --- | --- |
| **1. Relleno cálido** | La sombra recibe un poco de luz rebotada (cálida desde abajo, fría desde arriba), así que no se queda «muerta» | Shader (sobre `shade_ratio`) | Muy bajo |
| **2. Borde de luz mejorado** | Más fuerte en el lado contrario a la luz (contraluz), con color propio y la opción de un corte nítido estilo anime | Shader (`rim`) | Bajo |
| **3. Brillos de cara** | Pequeños reflejos en punta de la nariz, pómulos y labio de abajo, solo donde da la luz | Shader + máscara nueva en `skin_zones` o en `maquillaje.png` (PO.2) | Bajo |
| **4. Translucidez** | En contraluz, las zonas finas (orejas, aletas de la nariz, dedos, borde de la mano) se iluminan cálidas, como la luz que atraviesa la piel | Shader + mapa de grosor nuevo (`datos/humana/grosor.png`, desde Blender o `python3`) | Bajo |
| **5. Resplandor (glow)** | Lo más brillante (los brillos de piel, el borde, el neón de MZ) desprende un halo suave | Escena: `Environment.glow`, con un umbral para que solo brille lo que pasa de 1 | Medio (pantalla completa) |
| **6. Rampa de 3 tonos** | Luz, tono medio cálido y sombra, en vez de dos tonos con una banda | Shader (amplía `edge`) | Bajo |

**Tonemap:** cambiaría todos los colores ya aprobados. Se mide en SL.0 (Linear frente a AgX), pero **por defecto se
queda Linear**: el resplandor funciona sin cambiar el tonemap.

## 2. Pasos

| Subpaso | Qué deja hecho | Nivel | Modelo |
| --- | --- | --- | --- |
| **SL.0** | Medir: capturas de referencia (5 escenas × 3 tonos de piel × anime/clásico), FPS en Forward+ y Mobile; prueba de glow y de AgX en una copia | Medio | Sonnet 5.5 |
| **SL.1** | Mejoras 1 y 2: relleno cálido y borde de luz (solo shader) | Fuerte | Opus 5.5 high |
| **SL.2** | Mejora 5: resplandor en la escena del editor y en el estudio | Medio | Sonnet 5.5 |
| **SL.3** | Mejoras 3 y 4: máscaras nuevas (brillos de cara y grosor) y su shader | Fuerte | Opus 5.5 high |
| **SL.4** | Mejora 6: rampa de 3 tonos | Medio | Sonnet 5.5 |
| **SL.5** | Exportación: el `.tres`/`.tscn` con todo; el VRM traduce lo que pueda a MToon (color de sombra, borde) | Medio | Sonnet 5.5 |
| **SL.6** | **Iluminación de vista previa** para el usuario (§6) | Medio | Sonnet 5.5 |

**Cada subpaso sigue la misma forma de trabajo:**
- El agente añade el efecto con su deslizador a 0.
- Comprueba con `comparar_capturas` que a 0 nada cambia.
- Da al responsable un comando para abrir el editor con el deslizador a la vista, y las capturas con 3 valores en los
  3 tonos de piel.
- El responsable elige el valor de partida (va a `SKIN_START`).

## 3. Hecho cuando (toda la fase)

1. Con todas las mejoras a 0, las capturas de referencia salen **idénticas** a las de hoy.
2. Con los valores de partida elegidos, el responsable aprueba las capturas en los 3 tonos de piel (clara, media y
   oscura), en anime y clásico, de frente y en contraluz.
3. El coste total no baja los FPS más de un 10 % en Forward+ ni un 15 % en Mobile (PROVISIONAL, medido en SL.0).
4. Los ojos (`eye_layers`) siguen igual o reciben lo mismo, porque el bloque «Común» es idéntico.

## 4. Trampas conocidas

- **Bloque «Común» (SH.2b, D50):** `light()` y las constantes son idénticas en `toon_soft.gdshader` y
  `eye_layers.gdshader`. Todo cambio en `light()` va a los dos; lo vigila `probar_base_ojo`. Si una mejora no debe
  tocar los ojos, sus uniforms quedan a 0 en el ojo, como hoy `rim_strength`.
- **`DIFFUSE_LIGHT = max(...)` (SH.3a):** las luces no se suman. El relleno y la translucidez tienen que respetarlo:
  contraluz y luz frontal no deben acumularse hasta quemar la cara.
- **Pieles oscuras (D47):** los efectos cálidos y los brillos se ven distintos en piel oscura. `SHADE_MIN_DROP` y
  `DARK_FLOOR` siguen mandando. La captura en piel oscura es obligatoria en cada paso.
- **El resplandor también afecta a la ropa blanca y al neón:** el umbral se elige con el traje blanco y el casco felino
  en la escena.
- **Las piezas usan hoy el mismo shader** (lo cambia MZ). Las mejoras son **solo de piel** (`skin` = 1 − `garment`);
  las piezas recibirán las suyas a través de los materiales de MZ.
- **Mobile y Android:** el resplandor es caro en móvil. Allí, apagado por defecto o en calidad baja.

## 5. Juicio visual del responsable

El valor de partida de cada mejora, el umbral del resplandor y el tonemap (si se quiere cambiar). El agente no describe
cómo se ve.

## 6. Iluminación de vista previa (SL.6)

Hoy el usuario solo puede girar la luz e intensificarla (`settings_dialog.gd`: giro e intensidad; no se guarda ni se
exporta). SL.6 lo amplía para previsualizar al personaje con la luz que quiera:

- **Luz principal:** giro, **altura**, intensidad y **color**.
- **Contraluz:** una segunda luz por detrás (giro, intensidad, color), apagada por defecto. Es la que luce el borde y la
  translucidez.
- **Relleno:** color e intensidad del ambiente (cálido o frío).
- **Resplandor:** encendido o apagado, y su fuerza.
- **Estilos de serie:** «estudio» (el de hoy), «día», «atardecer», «noche» y «neón». Un botón «volver al de serie».
- **Dónde va:** en el panel de ajustes de la vista (no en «Acabado», que es del personaje). Se recuerda entre sesiones
  como preferencia del editor. **No va al `.gmolde` ni a la exportación** (D63 P2).
- La vista previa del estudio de poses usa la misma iluminación.
- Las capturas de referencia de las pruebas usan siempre «estudio», para que no cambien.
- Juicio visual del responsable: los estilos de serie y el aspecto del panel (maqueta antes).

## 7. Decisiones tomadas (D63, 2026-11-30)

- **P1 — Mejoras:** primero relleno cálido, borde de luz y resplandor (SL.1 y SL.2). Las demás, después, si el
  responsable da el visto bueno al camino.
- **P2 — Resplandor:** solo en el editor y en el estudio. La iluminación es del usuario para previsualizar (SL.6) y no
  se exporta.
- **P3 — Tonemap:** Linear, como hoy.

## 8. Lo que abre (a `GameMolde listado de tareas.md`)

- **Sombra de cara limpia con mapa de sombras facial:** el umbral de la luz en la cara sale de una textura según el
  ángulo de la luz. Es la técnica habitual del anime 3D para la nariz y las mejillas. Fuerte; necesita datos de
  Blender.
- Brillo de sudor o de aceite (más brillo de piel por zonas) y piel mojada, con el mismo mecanismo de brillos.
