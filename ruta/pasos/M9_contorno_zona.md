# M9 — Contorno por zona

> Ficha del 2026-12-08 (nivel: fuerte). Fila M9 del listado; es el 14.2 de `14_aspecto_y_estilos.md`. Escrita tras
> leer `outline.gdshader`, `body_material.gd` (`OUTLINE_DEFAULTS`, `set_style`, `standalone`), `style_library.gd`,
> `estilos/*.json`, `app/body_view.gd` (`_copy_band`, `sync_lines`), `probar_linea.gd`, `probar_estilos.gd` y
> `probar_material.gd` (`_compare_uniforms`: solo lee `float`, `bool` y `vec3`).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** grosor y color del contorno por zona (cuerpo, cara, manos con dedos, pelo y piezas), configurables en el
archivo del estilo: cara más fina y dedos sin grumos en los dos estilos de serie; el resto, igual que hoy.
**Hecho cuando:** la esfera de prueba da el grosor exacto por zona y el color de cada zona; con máximo en mm la línea
adelgaza al alejarse; en el cuerpo real, menos píxeles de línea en cara y mano y los mismos en el torso; el `.tres`
lleva las zonas; las pruebas de estilos, línea, toon, material y acabado y la autoprueba siguen en verde.

## 2. Diseño

1. **Zonas** (por vértice, en `vertex()`): **cara** = canal A de `skin_zones` a 0 (la misma máscara que `face_line`);
   **manos** = región 8 de `regiones.png` (`skin_regions`, R = región × 25; incluye dedos); **base** = el resto de esa
   malla (el cuerpo, o la pieza entera: pelo o pieza). Por vértice: el grosor pasa suave de una zona a otra en la
   arista de la muñeca o del cuello, sin escalón.
2. **Grosor de una zona** = `width_px` × su factor (× `face_line` en la cara, como hoy), recortado a un **máximo en mm
   del mundo** (0 = sin máximo) pasado a píxeles con la proyección (`P[1][1] × alto / 2 / w`; vale en ortográfica).
   El máximo hace que la línea adelgace al alejarse: los dedos, que de lejos miden pocos píxeles, no se tapan con su
   propia línea (los grumos). Es el «worldCoordinates» de MToon, solo donde se pide.
3. **Color de una zona:** el suyo (`face_color`, `hand_color`; base = `outline_color`), mezclado por vértice. Con la
   línea teñida (`outline_tint`) se mezcla igual que hoy.
4. **Uniform nuevos** en `outline.gdshader` (todos `float` o `vec3`, por `probar_material`): `base_scale`,
   `base_max_mm`, `face_scale`, `face_max_mm`, `hand_scale`, `hand_max_mm` (factores en [0, 4], mm en [0, 20]),
   `face_color`, `hand_color`, y el mapa `skin_regions` (sin filtro). Por defecto, neutros: el shader dibuja lo de antes.
5. **Archivo del estilo:** `contorno` admite `"zonas"` (opcional): `{zona: {"grosor": factor, "max_mm": mm,
   "color": [r, g, b]}}` con zona en `cuerpo`, `cara`, `manos`, `pelo`, `piezas`; cada clave es opcional (lo que falta:
   1, 0 y el `color` del contorno). Zona o clave desconocida, tipo o rango mal: error con el nombre del archivo. **No
   cambia el formato** (`version` 1): un estilo sin `zonas` sigue valiendo y sale neutro.
6. **Núcleo:** `BodyMaterial.LINE_ZONES` (los 5 nombres), `SOFT_LINE_ZONES` y `CLASSIC_LINE_ZONES` (los de serie: los
   mismos que los `.json`, como `SOFT_OUTLINE_PX`), `line_zones(parcial, color)` (las 5 completas) y
   `set_line_zone(malla, zona)` (base = otra zona del estilo de la malla; la vista lo usa para el pelo).
   `set_style` pone las zonas (cuerpo: base = `cuerpo`; pieza: base = `piezas`) y las guarda en el material.
   `skin_regions` pasa a `OUTLINE_SYNC` (llega también al contorno).
7. **`.tres` (`standalone`):** copia los 8 valores de zona; con cara no neutra lleva el mapa de zonas reducido (ya va
   en anime; en clásico se añade) y con manos no neutras `regiones.png` reducido (R8, 256², sin filtro, la caché de M4).
8. **Valores de serie** (provisionales, los juzga el usuario): anime cara × 0,8 y manos × 0,6 con máximo 1 mm;
   clásico cara × 0,5 y manos × 0,6 con máximo 1 mm; cuerpo, pelo y piezas × 1 sin máximo; colores, el del contorno.
9. **Futuro (no se hace):** VRM (17.5) puede hornear factor × zona en `outlineWidthMultiplyTexture`; guantes (pieza
   sin regiones) siguen con el grosor de `piezas`; color de línea elegido por el usuario en Acabado (cambiaría el preset).

## 3. Archivos

- Nuevos: `pruebas/godot/probar_contorno_zona.gd`.
- Cambian: `godot/addons/creador/outline.gdshader`, `body_material.gd`, `style_library.gd`, `estilos/anime.json`,
  `estilos/clasico.json`, `godot/app/body_view.gd` (una línea en `_copy_band`: el pelo usa la zona `pelo`).
- No se tocan: malla, huesos, datos (`piel.png`, `regiones.png`), presets, formato del preset y del `.gmolde`, `.glb`,
  `toon*.gdshader`, `SKIN`/`SKIN_START` (la barra «Línea en la cara» sigue igual), pruebas existentes.

## 4. Prueba (`probar_contorno_zona.gd`, con ventana)

- Esfera (como `probar_linea`) con línea de 6 px: grosor medido en píxeles neutro, en cara y en manos con su factor,
  sin mapa (sigue 6), con máximo en mm (≈ el calculado) y al doble de distancia (la mitad); color de cara y de manos.
- Cuerpo real en la vista, anime y clásico: píxeles de línea (con y sin contorno) en la mano de lejos y de cerca, en la
  cara y en el torso, con zonas neutras (antes) y con las del estilo (después). `MEDIDA` de todo.
- Estilos: los `.json` = las constantes; sin `zonas`, neutro; rotos (zona, clave, rango, color): error claro; pelo con
  `set_line_zone`; `.tres` con zonas y mapas, y su tamaño (`MEDIDA`).
- Control negativo: quitar el máximo en mm del shader y quitar la máscara de manos → falla.
- Además: `probar_estilos`, `probar_linea`, `probar_toon_soft`, `probar_material`, `probar_acabado`, autoprueba.

## 5. Juicio visual

Cara más fina y dedos sin grumos (de lejos y de cerca) en anime y clásico; muñeca y cuello sin escalón; el resto igual.
Los factores y máximos de §2.8 se cambian en los `.json` si no gustan.
