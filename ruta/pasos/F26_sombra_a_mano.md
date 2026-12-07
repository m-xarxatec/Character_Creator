# F26 — Sombra elegida a mano

> Ficha del 2026-12-07 (nivel: fuerte). Toca el shader del cuerpo, su material, el guardado y el panel Acabado.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** en el estilo anime, poder elegir a mano el color de la sombra de la piel, en un apartado «Avanzado» plegado de Acabado. Lo de serie sigue siendo la sombra calculada desde el color (D48, que permite «una sombra a mano, como mucho, en avanzado»).

**Hecho cuando:** `probar_sombra_a_mano.gd` da TODO BIEN (sin ventana y con ventana), sus controles negativos saltan y `probar_acabado`, `probar_presets`, `probar_material` y `probar_toon_soft` siguen en verde.

## 2. Nivel de modelo

**Fuerte** (shader del núcleo + formato del preset).

## 3. Archivos

- `godot/addons/creador/toon_soft.gdshader`: uniforms `shade_pick` (0–1) y `shade_color`; una línea en `fragment()`.
- `godot/addons/creador/body_material.gd`: `shade_pick` en `SOFT_DEFAULTS`, `SKIN` y `SKIN_START` (0); `shade_color` en `SOFT_DEFAULTS`, `EXTRA_COLORS` y `KEEP_ON_SWITCH`.
- `godot/addons/creador/preset.gd` y `godot/app/preset_file.gd`: `shade_color` en sus listas de colores.
- `godot/app/finish_panel.gd`: apartado «Avanzado ▸» plegado al final de la sección Piel, con la barra y su color.
- Nueva `pruebas/godot/probar_sombra_a_mano.gd`.
- `godot/datos/humana/presets/{anime,femenino,masculino}.json` (`shade_color` y `shade_pick`) y sus sha256 en `godot/datos/humana/manifiesto.json`, como PO.1, PO.2, SL.3 y SL.4: `probar_presets` exige que cargar y guardar dé el mismo texto (aprobado el 2026-12-07).
- No se toca: `toon.gdshader` (clásico), `eye_layers.gdshader` (el bloque común no cambia), `piece_shader.gd`, el `.glb`, la malla, los huesos y los pesos.

## 4. Diseño

- Zonas: solo la **piel**. Acabado solo tiene el color de piel; la prenda base y las piezas tienen su color en otros paneles (no se inventan zonas).
- Shader: `shade_ratio` = mezcla entre la calculada (`shade_of`) y la elegida (`shade_color / floor_dark(skin_color)`, con la fuerza `shade_strength`) por `shade_pick × skin`. Así rubor, labios y pecas siguen viéndose en la sombra, y la piel lisa queda con el color elegido. Con `shade_pick = 0` el resultado es el de antes (mezcla por 0). Sin ramas ni texturas.
- Piezas: su `skin` es 0, así que no les afecta.
- Clásico: `toon.gdshader` no calcula la sombra desde el color (multiplica por `mid_shade` y `shadow_shade`): no cambia, y el apartado está en la sección Piel, que solo se ve en anime.
- Panel: como «Rubor elegido» (PO.1): barra «Sombra elegida» (0: calculada; 1: la elegida) y su botón «Color de sombra». Es barra y no casilla porque cada valor de `SKIN` tiene su barra (`probar_acabado` lo vigila). Plegado con un botón `▸/▾` (como «Zonas ▸» de `pieces_panel.gd`).
- Guardado: `shade_pick` va en «piel» y `shade_color` en los colores opcionales: un archivo viejo sin ellos abre con 0 y el color de serie. El código de personaje (F8) lo lleva solo.
- Exportación: `standalone()` copia todo `SOFT_DEFAULTS`, así que el `.tres` lleva los dos. El `.glb` no lleva sombra: no cambia.

## 5. Pruebas y controles negativos

Sin ventana: claves y valores de serie; el panel tiene «Avanzado» plegado con la barra y el color; la barra y el color llegan al material; guardar y leer conserva los dos; un preset viejo da 0 y el color de serie; el `.tres` lleva los dos. Con ventana (cuadrado plano, luz de lado, sin ambiente): apagado, el píxel en sombra no cambia al poner otro color y es la sombra calculada; encendido, es el color elegido. Controles: el shader ignora `shade_pick`; `shade_color` fuera de `OPTIONAL_COLORS`.

## 6. Trampas

- `shadow_color` ya existe y es la **sombra de ojos** (PO.2): la nueva se llama `shade_color`.
- El color por vértice falta en un cuadrado de prueba (COLOR = 1: prenda): hay que apagar `show_garment`.
