# D20c — Runas o venas que brillan

> Ficha del 2026-12-17 (nivel: fuerte, Opus 5.5 high). Fila D20c del listado; esbozo en `D20_pieles_especiales.md` §8.
> Se apoya en el dibujo de la piel (D19, `D19_manchas_rayas_escamas.md`). Escrita tras leer `skin_pattern.gd`
> (`TYPES`, `layer`, `relief`, `clean`), `body_material.gd` (`set_pattern`, `skin_mat_emission`), `toon_soft.gdshader`
> (11 texturas; `EMISSION` en las líneas 617 y 621), `glb_exporter.gd` (la piel sale con `zone_emission` 0),
> `zone_export.gd` (emisión de lineal a sRGB) y `preset.gd` (`OPTIONAL_FIELDS`). Rama `trabajo-b`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** dibujos de piel que brillan en la oscuridad: venas ramificadas (de lava, de energía) o runas repartidas
por el cuerpo, con el color elegido, y que sigan al cuerpo como el dibujo de D19.
**Hecho cuando:**
1. Se elige Venas o Runas y se ajusta: color, brillo, tamaño, irregularidad, semilla y zonas («Solo por encima», como D19).
2. Brilla en los tres estilos (anime, clásico, semirrealista) y no se corta en las costuras de UV.
3. Sale en el `.glb` (`emissiveTexture` + `KHR_materials_emissive_strength`) y en el `.tres`.
4. Se guarda y se abre con el preset y el `.gmolde`; sin brillo, todo sale **idéntico** a antes (también el `.glb`, byte a byte).
5. Los tatuajes **no** brillan.

## 2. Qué ya está y qué no entra

- **Ya está:** la cuenta en 3D de `SkinPattern` (rasterizado por bandas en hilos, zonas, «Solo por encima», semilla,
  caché), su panel (`pattern_panel.gd`) y la emisión de la piel por material (M26, `skin_mat_emission`).
- **No entra:** brillo en piezas o ropa (ya lo hace el mapa de zonas, MZ.1), pintar runas a mano, runas de una imagen
  propia, resplandor de la escena (el *glow* del editor no viaja, D63 P2).

## 3. Pasos

| Subpaso | Qué deja hecho | Nivel |
| --- | --- | --- |
| **D20c1** | Núcleo: tipos `venas` y `runas`, capa de brillo, uniform en `toon_soft`, guardado, `.glb` y `.tres` | Fuerte |
| **D20c2** | Interfaz (sección en Cuerpo › Piel) y Deshacer | Medio |

## 4. Decisiones del usuario

| # | Pregunta | Opciones | Recomendación |
| --- | --- | --- | --- |
| 1 | ¿Junto a un dibujo de D19 o en su lugar? | a) Campo aparte `"brillo_piel"`: se puede tener rayas de tigre **y** venas a la vez · b) Dos tipos más en «Manchas y rayas»: uno u otro | **a**: la capa de brillo ya tiene que ir aparte, y un tigre con venas de lava es justo el uso típico |
| 2 | ¿Cómo se hacen las runas? | a) Por código: cada runa son 2–4 trazos rectos en una rejilla de 3×3 puntos, sembrados, repartidos en celdas sobre la piel · b) Una biblioteca de runas en PNG (hay que dibujarlas o buscarlas con licencia CC0) | **a**: sin archivos ni licencias, y cada semilla da runas nuevas |
| 3 | ¿Laten? | a) Brillo fijo · b) Latido suave (barra «Latido» 0–1; en el editor y en el `.tres`; el `.glb` lleva el brillo fijo, porque glTF no anima la emisión) | **a**: más simple |

## 5. Diseño (con 1a, 2a, 3a)

Archivos: tocados `godot/addons/creador/skin_pattern.gd` (tipos y `glow`), `body_material.gd` (`set_glow`,
`get_glow`), `toon_soft.gdshader` (uniform y `EMISSION`), `glb_exporter.gd` y `skin_paint.gd` (emisión de la piel),
`preset.gd` (campo opcional), `godot/app/preset_file.gd` (guardar), `style_library.gd` (`NOT_STYLE`: el brillo es del usuario, no del estilo); D20c2: nuevo `godot/app/glow_panel.gd`,
tocados `finish_panel.gd` y `herramientas.gd` (como `pattern_panel.gd` en D19c). Pruebas nuevas
`pruebas/godot/probar_brillo_piel.gd` (D20c2: `probar_brillo_piel_panel.gd`). Documentos: listado, `PLAN.md`,
`revision-visual.md`, `D20_pieles_especiales.md` §8.

1. **Venas** (`kind` 3): ruido de Worley en 3D, distancia F2 − F1 (las líneas entre celdas), con dos escalas sumadas
   (troncos gruesos y ramas finas) y deformado por ruido para que no parezcan panales; grosor que adelgaza con
   `irregular`. Misma posición de reposo en pose T que D19: la misma cuenta en el editor y en el `.glb`.
2. **Runas** (`kind` 4): celdas de Worley grandes (`cell` ≈ 0,09 m × `tamano`); en cada celda, si su número
   aleatorio pasa un umbral (densidad ≈ 40 %), una runa de 2–4 trazos sobre una rejilla 3×3, en el plano tangente
   (normal de la malla base y eje del hueso más cercano, que ya da `_nearest`). Distancia al trazo → línea con borde suave.
3. **Lo que se guarda:** campo opcional `"brillo_piel"` en el preset, sin subir VERSION (como `"dibujo_piel"`):
   `{"tipo": "venas", "color": [r, g, b], "brillo": 1.0, "tamano": 1.0, "irregular": 0.5, "semilla": 0,
   "zonas": [9 × 0/1], "solo_encima": false}`. `SkinPattern.clean_glow(value)` recorta rangos (`brillo` 0–3). Sin
   brillo, el campo no se escribe.
4. **Capa:** `SkinPattern.glow(mesh, glow) -> Image` L8 (cobertura) a 1024² (la emisión no necesita más; mide y se
   dice), con la misma maquinaria de bandas, zonas y caché que `layer`. El color va en un uniform, no en la imagen.
5. **Shader:** `uniform sampler2D glow_layer` (12 texturas; el límite de Mobile no está comprobado: se mira al
   empezar D20c1), `glow_color` y `glow_strength`. Al final, `EMISSION += glow_color * cobertura * glow_strength * skin`,
   también en el clásico y el semirrealista y con la piel transparente (D20a). Las dos líneas que hoy hacen
   `EMISSION =` pasan a `+=` sin cambiar su resultado cuando no hay brillo. Bajo la ropa (`hide_mask`), apagado.
6. **`.glb`:** si hay brillo, la piel lleva `emission_texture` = cobertura × color (RGB8, 1024²) y
   `emission_energy_multiplier` = `brillo`, con la misma corrección lineal/sRGB que `zone_export.gd`. Sin brillo,
   el material sale igual que hoy (byte a byte).
7. **`.tres`:** la cobertura (512²) y los dos uniforms, como `pattern_relief` en D19b.
8. **Interfaz (D20c2):** sección «Brillo» en Cuerpo › Piel, tras «Manchas y rayas»: Tipo (Ninguno, Venas, Runas),
   Color, barras Brillo, Tamaño e Irregularidad, Semilla («Otro»), 9 zonas y «Solo por encima». Pinta al soltar.
   Deshacer: `editor.watch("brillo_piel", …)`.

## 6. Prueba (`probar_brillo_piel.gd`, sin ventana)

- Venas y runas pintan cobertura en la piel; nada con todas las zonas apagadas; con solo «brazos», nada fuera.
- Sin costuras (como D19, tolerancia PROVISIONAL); la misma capa con otras formas y otra pose; misma semilla, misma capa.
- El shader recibe `glow_layer` y `glow_strength`; con un tatuaje encima, `tattoo_layer` no cambia y la emisión sí sale
  donde hay venas (los tatuajes no brillan).
- Guardar y abrir (preset y `.gmolde`): vuelve igual; sin brillo, el preset es idéntico al de antes.
- Exportar: el `.glb` tiene `emissiveTexture` y `emissiveStrength` = brillo; sin brillo, el `.glb` es idéntico byte a byte.
- Control negativo: sin la máscara de zonas, o con la emisión escrita en `tattoo_layer` → FALLO.
- Se relanzan: `probar_dibujo_piel`, `probar_piel_transparente`, `probar_tatuajes`, `probar_materiales_piel_nuevos`
  y la autoprueba.

## 7. Trampas

- Cualquier cambio en `toon_soft` puede mover las pruebas de imagen: sin brillo, cada píxel tiene que salir igual.
- Godot escribe `emissiveFactor` pasando de lineal a sRGB (medido en MZ.5): usar la misma corrección.
- Las venas F2 − F1 salen como panal si no se deforman: el ruido de deformación es parte del diseño, no un adorno.
- Runas en zonas curvas (dedos, orejas): la región «cara» y las manos vienen apagadas de serie.
- `probar_acabado` exige una barra por clave de `SKIN`: el brillo **no** es clave de `SKIN`.

## 8. Juicio visual

En `revision-visual.md`: el usuario prueba venas y runas en piel clara y oscura, con y sin rayas de tigre, en los tres
estilos y con la luz baja, y exporta uno para abrirlo en otro visor.

## 9. Si te atascas

- La capa tarda más de 2 s → bajar la densidad de las ramas finas y se dice.
- 12 texturas no caben en Mobile → juntar `glow_layer` en un canal libre de otra textura y se dice.

## Estado

Ficha escrita el 2026-12-17. Elegido 1a, 2a, 3a (el latido no se apunta). El usuario pidió hacer D20c entero (1 y 2).

D20c1 y D20c2 hechos el 2026-12-17 (falta revisión visual). Cambios frente al diseño: la capa va a 2048² (la de
`SkinPattern`, sin bajar a 1024²: la cuenta ya se hace a ese tamaño); uniforms `skin_glow_*` (`glow_color` ya era el
iluminador de M24b); como D19, solo en anime y semirrealista (el clásico no tiene capas de piel), y el `.glb` lleva
emisión solo en esos estilos. Medido: venas 1,85 s y runas 1,1 s al recalcular; exportar con brillo 1,6 s. Mobile:
`toon_soft` compila y dibuja con 12 texturas (13 en piezas) con `--rendering-method mobile` en el PC; en un Android
real no está comprobado.
