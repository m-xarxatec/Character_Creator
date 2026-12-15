# D17 — Estilo semirrealista (como la hoja de Quaternius)

> Ficha del 2026-12-14 (nivel: fuerte; shader del núcleo, normales y exportación). Partida en D17a–D17c. Rama `trabajo-b`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** al elegir el estilo **Semirrealista**, el personaje deja de verse anime y se parece a
`diseno/referencia_estilo_quaternius.png`: luz **continua** (sin bandas ni corte de sombra), **sin contorno**, piel
cálida, la forma de la cara (nariz, pómulos, labios) y de los músculos se ve con la luz, y brillo suave.
**Hecho cuando:**
- Con Semirrealista, la luz pasa de claro a oscuro **sin escalones**: al girar la luz, ningún punto salta de tono.
- Sin contorno, ni banda cálida, ni rampa de 3 tonos.
- La nariz, los pómulos y los músculos (y el relieve de M69) se ven por la luz, no por líneas.
- Anime y Clásico se ven **igual que hoy** (mismas normales y mismos valores).
- El `.glb` y el `.tres` exportados en Semirrealista se ven como en el editor.

## 2. Qué pasa hoy (leído el 2026-12-14)

- `estilos/semirrealista.json` usa `toon_soft` (el anime) con `softness` 0,5 y contorno de 0,6 px: sigue siendo un
  corte de sombra (`smoothstep` alrededor de `edge_from`), solo que más ancho.
- **Normales del estilo** (`style_normals.gd`, pasos 3.16 y X.7): **siempre**, en cualquier estilo, el torso se
  suaviza 10 veces y la cara usa la normal de un elipsoide. Las pone la vista del editor (`style_view.gd`) y el
  exportador (`glb_exporter.gd:280`). Por eso, aunque se suavice la luz, la cara sale plana y sin nariz y los músculos se
  borran: es la causa principal de que el semirrealista parezca anime.
- `light()` de `toon_soft` es el «común» que comparte con `eye_layers.gdshader` (una prueba exige el bloque idéntico).
- El shader de las piezas (`piece_shader.gd`) está en **32 varyings, el máximo** (visto en D23): D17 no puede añadir
  ninguno. Los uniforms no cuentan.
- El relieve de M69 hoy solo sube el umbral de la sombra y tiñe (`relief_depth`): con luz continua oscurece igual
  venga la luz de donde venga.

## 3. Contexto mínimo

`toon_soft.gdshader` (uniforms 1–110, `light()` ~243–287, `relief_depth` ~463, `fragment()` ~492);
`eye_layers.gdshader` (el común); `style_library.gd` 1–130 (formato del estilo, `use`, `_load_material`);
`body_material.gd` (`SOFT_DEFAULTS`, `set_style` ~245, contorno por zonas); `style_normals.gd` 1–60;
`godot/app/style_view.gd` (las normales en vivo); `glb_exporter.gd` ~210–285; `estilos/semirrealista.json`.

## 4. Decisiones del usuario (tomadas el 2026-12-14: 1a, 2a, 3a)

| # | Pregunta | Opciones | Recomendación |
| --- | --- | --- | --- |
| 1 | Cómo hacer la luz continua | a) Un modo nuevo dentro de `toon_soft` (un deslizador «Luz continua», 0 = anime de hoy) · b) Un shader nuevo solo para el semirrealista | **a**: reutiliza todo lo que ya tiene la piel (maquillaje, pecas, tatuajes, relieve, piezas) sin duplicar código |
| 2 | Normales en el semirrealista | a) Las reales de la malla (nariz, pómulos y músculos con su sombra) · b) Las del anime (cara plana) · c) A medias (cara medio elipsoide, torso poco suavizado) | **a**: sin ellas no puede parecerse a la hoja; si en algún sitio salen manchas, plan B = c |
| 3 | Relieve de M69 en el semirrealista | a) Como un relieve de verdad (la luz lo ilumina por un lado y lo sombrea por el otro) · b) Como hoy (solo oscurece) | **a**: es lo que da el aspecto de la hoja; si da problemas, se queda en b |

## 5. Diseño (con 1a, 2a, 3a)

### 5.1 D17a — Luz continua (★ rebanada: solo el cuerpo, medir y luego piezas y ojos)

Archivos: `toon_soft.gdshader`, `eye_layers.gdshader` (el común, idéntico), `body_material.gd` (`SOFT_DEFAULTS`),
`estilos/semirrealista.json`, `godot/app/finish_panel.gd` (deslizador en Estilo › Sombreado › Luz).

```glsl
uniform float smooth_light : hint_range(0.0, 1.0) = 0.0;  // D17: 0 = corte de sombra (anime); 1 = luz continua
```

1. En `light()`: `lit = mix(lit_toon, lit_smooth, smooth_light)`, con
   `lit_smooth = pow(clamp(0.5 + 0.5 * (dot(NORMAL, LIGHT) - edge_from), 0.0, 1.0), 2.0)` (media Lambert al cuadrado:
   suave, sin corte, y con fondo en la parte de atrás). Igual para `lit_high`. La sombra proyectada y `face_lit` (D23)
   siguen aplicándose encima.
2. `semirrealista.json`: `smooth_light` 1; `edge_strength` 0 (sin banda); `mid_strength` 0; contorno **apagado**
   (`grosor_px` 0, y con 0 no se dibuja la pasada del contorno, ver §7); relleno cálido (`fill_strength`, `fill_warm`),
   translucidez cálida en orejas y nariz, brillo de piel ancho y suave; pelo sin banda anime (brillo suave). Valores
   de partida; los afina el usuario.
3. Con `smooth_light` 0, el resultado es idéntico al de hoy (anime y piezas no cambian).

### 5.2 D17b — Normales según el estilo

Archivos: `style_normals.gd`, `style_library.gd` (campo opcional nuevo), `estilos/semirrealista.json`,
`godot/app/style_view.gd`, `glb_exporter.gd`, `body_material.gd` (guarda qué normales pide el estilo), `FORMATO.md`
si lo cita.

1. Campo opcional del estilo `"normales": {"suavizado": pasos (0–10), "cara": 0–1}` (lo que falta: 10 y 1, como
   hoy). El formato del estilo sigue en versión 1 (el campo es opcional; un estilo viejo se lee igual).
2. `StyleNormals.apply(..., steps, face)` con esos dos valores; con los de hoy da **exactamente** lo mismo.
3. La vista en vivo y el exportador usan los del estilo elegido. Semirrealista: `suavizado` 0, `cara` 0 (las reales).

### 5.3 D17c — Relieve como relieve de verdad

Archivos: `toon_soft.gdshader` (sin varyings nuevos: se calcula en `fragment()`), `body_material.gd`,
`estilos/semirrealista.json`.

```glsl
uniform float relief_bump : hint_range(0.0, 1.0) = 0.0;  // D17c: 0 = el relieve solo oscurece (hoy); 1 = inclina la normal
```

1. En `fragment()`: la hondura de `relief_depth` (la misma de M69, con sus deslizadores por zona) inclina `NORMAL` con
   las derivadas de pantalla (`dFdx`/`dFdy` de la hondura y de `VERTEX`): no hace falta tangente ni mapa nuevo.
2. Con `relief_bump` > 0, el oscurecido fijo de M69 baja en la misma medida (para no contar el relieve dos veces).
3. Semirrealista: `relief_bump` 1. Anime y Clásico: 0 (como hoy). `.glb`: nada (es luz, D66); `.tres`: lo lleva.

## 6. Prueba

- **D17a** `probar_luz_continua.gd` (sin ventana): uniform y valor de serie; la fórmula de `light()` leída del shader
  y evaluada en CPU (como `probar_cara_sombra_shader.gd`): con `smooth_light` 0, igual que hoy en 200 ángulos; con 1,
  sin escalones (la mayor diferencia entre dos ángulos seguidos ≤ un límite `# PROVISIONAL`) y siempre a más luz cuanto
  más mira a la luz; el común de `eye_layers` idéntico. El estilo Semirrealista carga sin error, sin contorno y con
  `smooth_light` 1. Control negativo: volver a usar el corte del anime → falla.
- **D17b** `probar_normales_estilo.gd` (la del 3.16, ampliada; sus casos de hoy no cambian): anime y clásico dan las normales de hoy (idénticas, vértice a vértice);
  semirrealista da las de la malla; un estilo sin `"normales"` = hoy; el `.glb` de un semirrealista lleva las reales.
- **D17c**: con `relief_bump` 0, igual que hoy; la fórmula de la inclinación evaluada en CPU sobre una hondura de
  prueba (un surco): un lado más claro y el otro más oscuro según la luz.
- Además: `probar_base_ojo`, `probar_exportar`, `probar_estilos` (M8; el semirrealista cambia sus valores) y `probar_relieve_shader`.

## 7. Trampas

- **32 varyings:** nada de varyings nuevos en `toon_soft` (las piezas dejan de compilar). Comprobarlo también abriendo
  el editor y buscando `SHADER ERROR` en su salida: las pruebas sin ventana no compilan el shader de verdad (así se
  escapó en D23).
- **Contorno a 0 px:** la pasada del contorno puede seguir dibujándose (parpadeo con la piel). Con 0, se quita la
  pasada (`next_pass`), y vuelve al cambiar de estilo.
- **Normales reales en la cara:** la malla base puede dar manchas en las comisuras, los párpados o la sien. Si se ven,
  plan B (decisión 2c).
- **La sombra de cara limpia (D23)** está pensada para el anime: en el semirrealista se queda en 0.
- **Piezas y pelo:** usan el mismo shader con reemplazos de texto (`piece_shader.gd`): comprobar que los reemplazos
  siguen encontrando el texto tras cambiar `light()`.
- **Cambiar de estilo** en el editor debe recalcular las normales (D17b) sin congelar la ventana (va en el hilo de
  OPT.2).

## 8. Juicio visual

Lo mira el usuario en el editor, al lado de la hoja de Quaternius, y va a `revision-visual.md`: cara de frente y de ¾,
luz girando, hombre y mujer, cuerpo musculoso, piel clara y oscura, con ropa y pelo, y en el Estudio. Preguntas:
¿se parece a la hoja?, ¿piel cálida?, ¿la nariz y los músculos se ven bien?, ¿alguna mancha?

## 9. Si te atascas

- Manchas con las normales reales → decisión 2c (cara medio elipsoide, torso 2–3 pasos de suavizado).
- El relieve con derivadas sale con dientes de sierra o ruido al alejarse → se queda como hoy (decisión 3b) y se apunta.
- Las piezas no compilan → no se toca su shader en D17 (solo cuerpo) y se apunta.

## Estado

Ficha aprobada el 2026-12-14 (1a, 2a, 3a). Sin empezar.
