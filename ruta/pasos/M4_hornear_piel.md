# M4 — PO.5 Hornear la piel

> Ficha del 2026-12-07 (nivel: medio-fuerte). Fila M4 del listado; fase PO (`po_piel_y_ojos.md` §A.6). Escrita tras leer
> `skin_paint.gd`, `glb_exporter.gd` (start/compute), `eye_texture.gd` (bake_line), `body_material.gd` (SKIN, standalone)
> y `toon_soft.gdshader` (fragment, freckle_cover).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que todo lo que la piel pinta de **color** en el editor salga en el `.glb` y en el `.tres`.
**Hecho cuando:**
1. El `.glb` lleva, además del rubor, los labios y las pecas (SH.8c, PO.1): las **pecas por zona** y la **sombra de ojos**
   (PO.2), y el **grosor del delineado** en la textura de la línea del ojo.
2. El `.tres` lleva los mapas de regiones, maquillaje y grosor **solo si se usan** (si no, sale igual que antes).
3. Con todo de serie, la textura del `.glb` y el `.tres` salen **idénticos** a los de antes.

## 2. Qué ya está y qué no entra

- **Ya se guarda en el proyecto:** toda la piel (claves de `BodyMaterial.SKIN`, colores `shadow_color`/`liner_color`) va
  en el preset y en el `.gmolde` desde PO.1, PO.2 y SL.3. No hace falta cambiar el formato.
- **No entra:**
  - Tatuajes y piercings: aún no existen (PO.3, PO.4). Su horneado irá con ellos, sobre esta misma textura.
  - Brillo de labios, brillos de cara y translucidez: son **luz**, no color. En glTF no hay sitio sin extensiones;
    viajan solo en el `.tres`.
  - El estilo de los ojos (OV.2) en el `.gmolde`: cambia el formato del preset (campos estrictos). Lo decide el
    responsable.
  - VRM: aún no existe (fase 17); usará la misma textura.

## 3. Archivos

- Tocados: `godot/addons/creador/skin_paint.gd`, `glb_exporter.gd`, `eye_texture.gd`, `body_material.gd`;
  prueba nueva `pruebas/godot/probar_hornear_piel.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`,
  `ruta/DECISIONES.md`.
- No se tocan: shaders, presets de serie, formato del preset y del `.gmolde`, `datos/`, Blender, malla, huesos.

## 4. Diseño

1. `SkinPaint.skin_image(size, skin, zones, params, regions: Image = null, makeup: Image = null)`:
   - **Pecas por zona** (`freckle_region` de toon_soft): por cada celda, la región del centro (R de `regiones.png`
     × 255 / 25, sin filtro; 1 fuera de las 9). Se salta si `(nivel < 0,5 y región ≤ 1)` o región ≤ 0; nivel
     = máx(nivel, 1); `zone = región ≤ 1 ? zone × región : mix(zone, 1, región − 1)`. Se pintan si nivel ≥ 0,5 o
     alguna región > 1.
   - **Sombra de ojos** (después de las pecas, como el shader): por cada píxel de `maquillaje.png` con RGB > 0,
     `cut = smoothstep(0,5 − 0,5·soft, 0,5 + 0,5·soft + 0,001, máscara)`, `s = máx(cut.r·amount, cut.g·under,
     cut.b·wing)`, color → `mix(color, shadow_color, s)` en lineal. Bloques de píxeles como el rubor.
   - Motivo: mismas fórmulas que el shader, en CPU y en un hilo, como SH.8c.
2. `GlbExporter.start`: lee `skin_regions` y `skin_makeup` del material y `shadow_color`; `compute` los pasa.
3. `EyeTexture.LINE_DEFAULTS` gana `liner_thickness` (1,0, el de `eye_line`); la banda alta de la línea de arriba
   × `liner_thickness`, como en el shader.
4. `BodyMaterial.standalone`: con estilo anime, `skin_regions` si alguna región ≠ 1 (reducido sin mezclar, 256²),
   `skin_makeup` si hay sombra de ojos o brillos de cara (256², como `skin_zones`), `skin_thickness` si hay
   translucidez. Motivo: sin uso no pesan (cada mapa ≈ 0,9 MB en el `.tres` de texto).

## 5. Prueba (`probar_hornear_piel.gd`, sin ventana)

- De serie (SKIN_START): imagen idéntica con y sin mapas.
- Pecas por zona: nivel 0 y mejillas a 2 → pecas, casi todas en la región 2; nivel 5 con todas las regiones a 0 → nada;
  piernas a 0 → nada en la región 9.
- Sombra de ojos: con difuminado 0, en el pico de R de `maquillaje.png`, el color elegido (±2/255); a 0, nada.
- Delineado: con grosor 3, más píxeles con alfa que con 1; con 1, idéntico a sin la clave.
- Exportar en anime: la textura del `.glb` lleva la sombra y las pecas de mejilla; el `.tres` lleva `skin_makeup` y
  `skin_regions` solo cuando se usan.
- Control negativo: quitar `* cut.r` o la región de `_paint_freckles` → FALLO.

## 6. Trampas

- `regiones.png` va sin filtro: reducirla con mezcla inventa regiones (se reduce con `INTERPOLATE_NEAREST`).
- `liner_thickness` vive en el material de cada línea (la vista lo copia): `line_values` lo lee de ahí.
- `probar_glb` compara `LINE_DEFAULTS` con el shader: el 1,0 debe coincidir.

## 7. Juicio visual

Exportar con sombra de ojos, pecas por zona y delineado grueso, y abrir el `.glb` en otro visor (o Godot) junto al
editor: ¿se ve igual? Lo juzga el responsable.

## 8. Si te atascas

Si la sombra en bloques se ve escalonada con difuminado 0, muestrear `maquillaje.png` a 2048 con `Image.resize`
(bilineal, en C++) solo en el recuadro de los ojos.
