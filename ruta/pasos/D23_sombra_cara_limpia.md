# D23 — Sombra de cara limpia

> Ficha del 2026-12-14 (nivel: fuerte; mapa nuevo, shader del núcleo). Partida en D23a–D23c. Rama `trabajo-b`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** en el estilo anime, la sombra de la cara no sale de la forma (que deja manchas en nariz, labios y
mejillas), sino de un **mapa de umbrales** dibujado para cada ángulo de la luz (la técnica de los juegos anime
actuales): sombras limpias, un triángulo pequeño junto a la nariz y una línea suave en la mejilla.
**Hecho cuando:**
- Girando la luz alrededor de la cabeza (en horizontal), la sombra de la cara **avanza sin saltos**: ningún punto se
  enciende y se apaga dos veces.
- Con la luz de frente, la cara queda entera en luz; con la luz de lado, la sombra cubre media cara con un borde limpio
  y el triángulo de la nariz.
- Con el deslizador a 0 (el de serie hasta que lo elija el usuario), se ve **igual que hoy**.
- Girar la cabeza (pose o animación) mueve la sombra con la cabeza, no con el mundo.

## 2. Qué pasa hoy (leído el 2026-12-14)

- La cara ya usa **normales de elipsoide** (`style_normals.gd`, pasos 3.16 y X.7): limpia, pero sin forma propia (sin
  sombra de nariz) y con el borde que sigue al elipsoide.
- `toon_soft.gdshader` tiene `face_light` (umbral más bajo en la cara) y `face_shadow_receive`; la máscara de la cara es
  el canal A de `piel.png` (0 en la cara).
- **`hair_head`** (mundo → cabeza, `mat4`) ya llega al shader **cada fotograma** (`body_view.gd:306`,
  `studio_view.gd:752`): sirve para pasar la luz al sistema de la cabeza sin nada nuevo.
- Mapas de piel generados desde la geometría con numpy (`blender/generar_zonas_piel.py`, `generar_relieve.py`, CC0).

## 3. Contexto mínimo

`style_normals.gd` 1–60 (elipsoide de la cara, `head_weights`); `toon_soft.gdshader` 139–150 (`face_light`,
`hair_head`), ~470–480 (umbral en la cara), la función de la luz; `blender/generar_zonas_piel.py` (`landmarks`,
`face`, `rasterize`, `pad`); `body_material.gd` (`SKIN`, `set_skin_maps`, copia al `.tres` ~710);
`species_data.gd` 17–68; `finish_panel.gd` (PARTS `estilo/Sombreado/luz`); `godot/datos/FORMATO.md`.

## 4. Decisiones del usuario (tomadas el 2026-12-14: 1b, 2a, 3a)

| # | Pregunta | Opciones | Recomendación |
| --- | --- | --- | --- |
| 1 | De serie | a) Encendida en anime · b) Apagada hasta que la elijas | **b**: nada cambia hasta que la veas; luego se pone de serie en `anime.json` si te gusta |
| 2 | Sombra de la nariz | a) La sombra real de la nariz, simplificada · b) Un triángulo fijo dibujado | **a**: sigue a la nariz de la cara neutra y queda en su sitio |
| 3 | Luz de arriba o abajo | a) Solo cuenta el giro horizontal (como en los juegos anime) · b) También la altura | **a**: con b vuelven las manchas al subir la luz |

## 5. Diseño (con 1b, 2a, 3a)

### 5.1 D23a — Mapa `cara_sombra.png` (★ rebanada: solo la nariz y una mejilla, medir y luego el resto)

Archivos: `blender/generar_cara_sombra.py` (nuevo; importa los ayudantes de `generar_zonas_piel.py`),
`godot/datos/humana/cara_sombra.png` (+ `manifiesto.json`), `FORMATO.md`, prueba `pruebas/fase_3/probar_cara_sombra.py`.

1. 1024², RGBA8 lineal. **R = umbral con luz desde la derecha del personaje; G = con luz desde la izquierda** (dos
   canales: no hace falta que las UV de la cara sean simétricas). Valor = el ángulo horizontal de la luz (0 = de frente,
   1 = de lado, 90°) desde el que ese punto queda en sombra; 1 = nunca. B = 0, A = 255. Fuera de la cara: 1.
2. Para cada ángulo θ de 0° a 90° en pasos de 1°, con la luz en el plano horizontal de la cabeza: en sombra si la normal
   del **elipsoide de la cara** (la misma de `StyleNormals`) da `N·L < 0`, **o** si un rayo hacia la luz choca con la
   nariz (sombra real de la nariz; solo los triángulos de la nariz, de `landmarks`). La sombra de la nariz se simplifica
   (cierre morfológico y suavizado) para que quede un triángulo limpio.
3. Umbral = el primer θ en sombra; se fuerza a que no vuelva a la luz (sin saltos, §1). Suavizado en la superficie y
   `pad` en las islas, como los otros mapas.

### 5.2 D23b — Shader y material

Archivos: `toon_soft.gdshader`, `body_material.gd`, `species_data.gd` y (visto en D23a: hoy `hair_head` solo se pone en
el pelo) `godot/app/body_view.gd` y `godot/app/studio_view.gd`, que lo ponen también en el material del cuerpo.

```glsl
uniform sampler2D face_shadow_map : hint_default_white, filter_linear_mipmap, repeat_disable;  // cara_sombra.png
uniform float face_sdf : hint_range(0.0, 1.0) = 0.0;  // 0: como hoy; 1: la cara sigue el mapa
uniform float face_sdf_soft : hint_range(0.0, 0.2) = 0.02;  // borde de la sombra del mapa
```

1. Luz en el sistema de la cabeza: `Lh = mat3(hair_head) * LIGHT`; ángulo `a = atan(abs(Lh.x), Lh.z) / (π/2)`
   (0 de frente, 1 de lado, > 1 por detrás); el canal según el signo de `Lh.x`.
2. `lit_sdf = smoothstep(a - soft, a + soft, umbral)`; luz desde detrás (`a > 1`): toda la cara en sombra.
3. En la cara (A de `piel.png`), la luz del toon pasa a `mix(lit_normal, lit_sdf, face_sdf)`, con el borde
   suavizado hacia el cuello como hoy. Rubor, labios y brillos siguen igual.
4. Clásico (`toon.gdshader`): no se toca. `.glb`: nada (es luz, D66). `.tres`: lleva el mapa reducido a 256², solo si
   `face_sdf > 0` (como el relieve).

### 5.3 D23c — Deslizadores y preset

Archivos: `finish_panel.gd` (en `estilo/Sombreado/luz`: «Sombra de cara limpia» y «Borde de la sombra de cara»).
Preset: claves en `"piel"`, sin subir VERSION.

## 6. Prueba

- **D23a** `probar_cara_sombra.py`: sin saltos (por cada texel, la sombra con θ creciente nunca vuelve a la luz);
  R y G simétricos (el umbral de un punto con luz desde la derecha ≈ el de su punto espejo con luz desde la izquierda,
  error medio `# PROVISIONAL`); con θ = 0, nada en sombra en la cara; con θ = 90°, el lado lejano en sombra y el
  triángulo de la nariz presente (píxeles junto a la nariz con umbral < 0,7). Control negativo: quitar la regla de
  «sin saltos» → falla.
- **D23b** `probar_cara_sombra_shader.gd` (sin ventana): uniforms y claves; la fórmula del shader evaluada en CPU sobre
  el mapa: `face_sdf` 0 = igual que hoy; luz de frente, cara entera en luz; de lado, la mitad; girar `hair_head` 90° =
  girar la luz. Control negativo: usar `LIGHT` sin `hair_head`.
- **D23c**: barras y preset (como `probar_relieve_panel.gd`).

## 7. Trampas

- **En un juego:** sin la vista, nadie pone `hair_head` cada fotograma; la sombra de cara se quedaría fija al girar la
  cabeza. Hoy le pasa lo mismo al brillo del pelo. Apuntarlo en `FORMATO.md` (cómo ponerlo en un juego) y como idea
  en el listado: un script pequeño que lo haga.
- **Formas de la cara** (nariz grande, cara ancha): el mapa es de la cara neutra; la sombra se estira con la piel.
  Si con una nariz muy grande la sombra no cuadra, se apunta para el usuario.
- **Expresiones y boca abierta:** el mapa no se mueve con la mandíbula abierta (pliegue de los labios); mirar en la
  revisión visual.
- **Estudio:** los invitados ya reciben `hair_head` (`studio_view.gd:752`).

## 8. Juicio visual

Lo mira el usuario en el editor y va a `revision-visual.md`: luz girando de frente a lado, cara de frente y de ¾,
hombre y mujer, nariz grande. Preguntas: ¿borde limpio?, ¿el triángulo de la nariz?, ¿de serie en anime?

## 9. Si te atascas

- La sombra real de la nariz sale con picos → plan B: triángulo fijo (decisión 2b) en el marco de la cara
  (`paint_frame`, como la pintura facial).
- `hair_head` no llega a algún material → usar el sistema del modelo (sin giro de cabeza) y avisar.

## Estado

Ficha escrita y aprobada el 2026-12-14 (decisiones §4: 1b, 2a, 3a). Después: D17 (semirrealista Quaternius) y D29 (la trampa de §7).

**D23a hecho (2026-12-14; falta revisión visual).** `blender/generar_cara_sombra.py` → `cara_sombra.png` (+ sha,
`FORMATO.md`, `.import` keep); prueba `pruebas/fase_3/probar_cara_sombra.py` (≈ 60 s, TODO BIEN).
- Rebanada (nariz y mejilla izquierda, luz desde la derecha): la sombra real de la nariz sale en 17–49 islas por ángulo
  (fosas por dentro y bolsa de los ojos, que no se ven); quitando lo que no se ve de frente y con cierre 2 px + suavizado
  2 px: **1 pieza** a 10–89°. Sin plan B (§9). Píxeles que volverían a la luz: 2224 reales, 1657 ya simplificados → 0
  con la unión acumulada.
- Triángulo de la nariz (junto a la nariz, umbral < 0,7 donde el elipsoide aún da luz): 600 px, **19 × 39 mm** (va de
  la base de la nariz a la altura de los ojos, por el costado de la nariz). Sombra solo de la nariz: 299 / 785 / 2027 px
  a 30 / 45 / 60°, siempre 1 pieza.
- Simetría R↔G (vértice y su espejo): error medio 0,0036, p95 0,016, máx. 0,16. De frente: umbral mínimo en la cara
  (peso ≥ 0,5) 0,067 / 0,082 (> borde 0,02). De lado: lado lejano (|x| > 3 cm) en sombra 100 %.
- Elipsoide = `StyleNormals.face` con peso 1 (caja Head+Jaw > 0,5: centro (0; 1,549; 0,0556), radios (0,0835; 0,1104;
  0,1041); la prueba lee `FACE_DEPTH`, `temple_blend` y `HEAD_BONES` de `style_normals.gd`).
- Para D23b: sistema = hueso `Head` (+X izquierda del personaje, +Y arriba, +Z delante; inclinado 2,7° respecto al
  modelo); R si `Lh.x < 0`. `LIGHT` está en el espacio de la vista: pasarlo al mundo antes de `hair_head`. Hoy la vista
  solo pone `hair_head` en el pelo: D23b tiene que ponerlo también en el cuerpo.

**D23b hecho (2026-12-14; falta revisión visual; sin ventana ni capturas).**
- `toon_soft`: uniform `face_shadow_map` (con `hint_default_transparent`, no blanco: su A dice si hay mapa; sin mapa, A 0
  y la cara como hoy), `face_sdf` (0) y `face_sdf_soft` (0,02). `fragment()`: `face_sdf_mix` = `face_sdf` × cara (1 − A de
  `piel.png`, el borde suave hacia el cuello de siempre) × A del mapa, y `face_limits` = RG del mapa. `face_lit(lit, luz
  en el mundo)` fuera del bloque común: `mat3(hair_head)` × luz, ángulo `atan(|x|, z)/(π/2)`, R si x < 0, y
  `smoothstep(a − s, a + s, umbral + s)` (el borde empieza en el umbral: «en sombra si ángulo > umbral» de FORMATO; así la
  luz de lado exacta no deja a medias el lado cercano y por detrás, > 1 + 2s, todo en sombra sin regla aparte).
- **Archivo no previsto:** el `light()` está en el bloque común con `eye_layers.gdshader` (`probar_base_ojo` lo exige
  idéntico): los dos llaman a `face_lit` con la luz pasada al mundo (`INV_VIEW_MATRIX`), en la luz y en el tono medio
  (con la cara limpia el tono medio sigue al mapa: dos tonos limpios). En el ojo, `face_lit` devuelve la luz tal cual.
- `BodyMaterial`: claves en `SKIN`, `SKIN_START` y `SOFT_DEFAULTS` (no en el clásico), `face_shadow_map` en
  `KEEP_ON_SWITCH`, `set_skin_maps(…, face_shadow)`; `.tres`: el mapa en 256² RG8 (su A sale 1) solo si `face_sdf` > 0.
  `SpeciesData.face_shadow` (`FACE_SHADOW_FILE`, opcional). `body_view._process` pone `hair_head` también en el cuerpo
  (en anime, aunque no haya pelo) y pasa el mapa; `studio_view.follow` lo pone en el cuerpo del horneado (la primera
  malla, como en `paint`; sirve también a los invitados de `studio_cast`). Comprobado aparte: tras girar la cabeza del
  horneado, cuerpo y pelo reciben la misma cabeza.
- Ejes comprobados en Godot: +Z del mundo en la cabeza en reposo = (0; −0,047; 0,999) (2,7°, solo cabeceo, sin giro).
- `probar_cara_sombra_shader.gd` (fórmula del shader con `Expression` en los 2942 vértices de la cara): `face_sdf` 0 y sin
  mapa, idéntico (diferencia 0); de frente, 100 % en luz; de lado (derecha), 48 % de la cara en sombra: lado lejano
  (x > 3 cm) 100 % en sombra, cercano 100 % en luz, y el espejo desde la izquierda; la altura en la cabeza no cuenta
  (0,00008); subida 45° en el mundo (luz a 60°) cambian 16 vértices (la cabeza está inclinada 2,7°); por detrás, todo en
  sombra (máx. 0); girando la luz de 0° a 180°, ningún punto vuelve a la luz; cabeza girada 90° = luz girada 90°
  (diferencia 0,000001; la sombra crece 0,48). Control negativo dentro de la prueba y a mano: sin `mat3(hair_head) *` →
  2 FALLOS. Límites PROVISIONAL: `FRONT_LIT` 0,99, `FAR_DARK` 0,95, `NEAR_LIT` 0,95 (medidos 1,000), `HEIGHT_SAME` 0,001.

**D23c hecho (2026-12-14; falta revisión visual).** `finish_panel.gd`: «Sombra de cara limpia» (`face_sdf`) y «Borde de
la sombra de cara» (`face_sdf_soft`) en la lista de Piel de Acabado y en `estilo/Sombreado/luz` («Cara limpia» y «Borde
cara»). Preset: las claves viajan en `"piel"`, sin subir VERSION; uno viejo abre con 0 y 0,02. `probar_presets.gd`
(cambio mínimo): `_without_brow` quita también las dos claves al comparar con los presets de serie (como con el relieve).
`probar_cara_sombra_panel.gd`: mapa en el material, `hair_head` en el cuerpo tras un fotograma, barras que mueven el
material, preset nuevo y viejo; control negativo: sin la línea del cuerpo en `body_view._process` → 1 FALLO.
Relanzadas: `probar_acabado`, `probar_presets`, `probar_estilos`, `probar_relieve_shader`, `probar_relieve_panel`,
`probar_panel`, `probar_exportar`, `probar_estudio`, `probar_escena_estudio`, `probar_base_ojo` y autoprueba, bien.
`probar_material` da 1 FALLO que ya estaba en HEAD (`outline.gdshader`: `has_zone_map`, ajeno a D23).
