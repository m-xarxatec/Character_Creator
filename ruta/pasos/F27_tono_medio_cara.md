# F27 — Tono medio de la cara

> Ficha del 2026-12-07 (nivel: fuerte). Toca el shader del cuerpo (y el bloque común de los del ojo), su material y el panel Acabado.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** poder ajustar dónde empieza la luz alta en la rampa de 3 tonos (SL.4), es decir, lo ancho que es el tono medio. Hoy es la constante `MID_GAP = 0.3` de `toon_soft.gdshader`; pasa a ser un valor más de Acabado → Piel. Vale para toda la piel, no solo la cara (no hay zona «cara» para el tono medio; no se inventa).

**Hecho cuando:** `probar_tono_medio.gd` da TODO BIEN (sin ventana y con ventana), sus controles negativos saltan y `probar_acabado`, `probar_material`, `probar_guardar_abrir`, `probar_codigo_personaje`, `probar_toon_soft`, `probar_base_ojo`, `probar_linea_ojo` `probar_ventana`, `probar_presets` y la autoprueba siguen en verde.

## 2. Nivel de modelo

**Fuerte** (shader del núcleo, bloque común con los ojos y formato del preset).

## 3. Archivos

- `godot/addons/creador/toon_soft.gdshader`: uniform `mid_gap` (0–0,6; 0,3 de serie); en el bloque común, `MID_GAP` → `mid_gap`.
- `godot/addons/creador/eye_layers.gdshader` y `eye_line.gdshader`: el mismo cambio en el bloque común (lo exigen `probar_base_ojo` y `probar_linea_ojo`) y el uniform a 0,3. En el ojo `mid_strength` es 0: no cambia nada. Como hizo SL.4.
- `godot/addons/creador/body_material.gd`: `mid_gap` en `SOFT_DEFAULTS`, `SKIN` y `SKIN_START` (0,3).
- `godot/app/finish_panel.gd`: barra «Ancho del tono medio», justo debajo de «Tono medio».
- `preset.gd` y `preset_file.gd`: no cambian (solo listan colores; la piel viaja con `BodyMaterial.SKIN_START`).
- Nueva `pruebas/godot/probar_tono_medio.gd`.
- `godot/datos/humana/presets/{anime,femenino,masculino}.json` (`"mid_gap": 0.3` en «piel», antes de `mid_strength`) y sus sha256 en `godot/datos/humana/manifiesto.json`, como F26: `probar_presets` exige que cargar y guardar dé el mismo texto (aprobado el 2026-12-07).
- No se toca: `toon.gdshader` (clásico), `piece_shader.gd` (copia el código de `toon_soft`), el exportador, el `.glb`, la malla, los huesos y los pesos.

## 4. Diseño

- Shader: `lit_high` usa `edge_from + mid_gap ± softness`. Con `mid_gap = 0.3`, lo mismo que la constante de hoy. `MID_LIGHT` sigue fijo.
- Rango 0–0,6: con 400 pasos de barra, 0,3 cae justo en un paso (paso 200). 0: sin tono medio (la luz alta empieza en el borde de la sombra); 0,6: tono medio muy ancho.
- Panel: barra normal de Piel (cada valor de `SKIN` tiene su barra, `probar_acabado` lo vigila), detrás de «Tono medio». La interfaz no desactiva barras dependientes (no hay ese patrón): la ayuda dice que solo se nota con «Tono medio» subido.
- Guardado: `mid_gap` va en «piel»; un archivo viejo sin él abre con 0,3 (`SKIN_START`). El código de personaje (F8) lo lleva solo.
- Exportación: `standalone()` copia todo `SOFT_DEFAULTS`: el `.tres` lo lleva. El `.glb` no lleva sombra: no cambia.

## 5. Pruebas y controles negativos

Sin ventana: claves y valores de serie; la barra está en Piel justo tras «Tono medio» y llega al material; Restablecer vuelve a 0,3; guardar y leer lo conserva; un preset viejo da 0,3; el `.tres` lo lleva. Con ventana (esfera, cámara ortogonal, luz de lado, sin ambiente ni borde): con 0,3 la imagen es la misma que con la constante de antes (shader copiado con `const float mid_gap = 0.3`); con `mid_strength = 1`, la distancia medida entre el borde de la sombra y el de la luz alta (en `dot(N, L)`) sigue a `mid_gap` (0,15, 0,3 y 0,5). Controles: el shader ignora `mid_gap` (vuelve a 0,3 fijo); `mid_gap` fuera de `SKIN_START` (no se guarda).

## 6. Trampas

- El bloque común entre `// ==== Común` y `// ==== Fin del común` debe ser idéntico en los tres shaders.
- La esfera sin color por vértice es prenda (COLOR = 1): hay que apagar `show_garment`.
