# M19 — Visor transparente

> Ficha del 2026-12-08 (nivel: fuerte). Fila M19 del listado. Escrita tras leer `piece_shader.gd` (MZ.2: `sync_glass`,
> `link`), `outline.gdshader`, `zone_export.gd` (MZ.5), `skin_cull.gd` (`see_through`, M14), `materiales.json`,
> `godot/packs/claude_cascos*/pack.json` y las pruebas `probar_materiales.gd`, `probar_exportar_zonas.gd` y
> `probar_piel_tapada.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** el cristal de un casco (y de cualquier pieza con una zona transparente) se ve como cristal: transparente,
tintado y con brillo, en el editor y en el `.glb`.
**Hecho cuando:**
1. Una zona con el material «Cristal» (o cualquiera con transparencia) se dibuja en la pasada transparente.
2. El contorno toon **no** se dibuja en las zonas transparentes (ni su silueta ni sus caras de atrás, que se verían
   oscuras a través del cristal); en las zonas opacas de la misma pieza, igual que antes.
3. En el `.glb`, la zona sale con `alphaMode: BLEND` y `baseColorFactor[3] = 1 − transparencia`, y `GLTFDocument` la relee
   transparente.
4. Con «Borrar la piel tapada», una pieza con cristal no tapa piel.
5. Formato del proyecto y del `pack.json`, presets, malla base, huesos y renderizador sin cambios.

## 2. Qué existe ya (reutilizar)

- **MZ.1–MZ.2:** el material «Cristal» de serie (`materiales.json`: transparencia 0,85, brillo pequeño y fuerte, borde
  0,6) y la pasada transparente `glass` (`blend_mix`, `depth_draw_opaque`): la opaca descarta las zonas transparentes.
- **MZ.5:** `ZoneExport.material` ya pone `TRANSPARENCY_ALPHA` y el alfa: Godot lo escribe como `BLEND`.
- **M14 / D74:** `SkinCull.see_through` ya excluye las piezas con pasada transparente (`cull_skip`).
- **Cascos con visor:** `claude_cascos/casco_astronauta_visor` (una zona, «Cristal») y `claude_cascos_felinos_v2`
  (zona 1, «Cristal»). No hace falta modelar nada.
- **Lo que falta:** el contorno (`outline.gdshader`, el mismo del cuerpo) no sabe de zonas y dibuja el cristal entero.

## 3. Archivos

- Tocados: `godot/addons/creador/outline.gdshader` (máscara de zonas de cristal), `godot/addons/creador/piece_shader.gd`
  (`sync_glass` la pone en el contorno).
- Prueba nueva: `pruebas/godot/probar_visor_transparente.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: `app/`, `zone_export.gd`, `skin_cull.gd`, `materiales.json`, packs, formato, presets, malla, huesos,
  renderizador, límites.

## 4. Diseño (una frase cada decisión)

1. **Contorno sin cristal:** `outline.gdshader` gana `has_zones` y `glass_zones` (máscara de bits, 0 por defecto) y
   descarta el fragmento si su zona (la del color por vértice, como `PieceShader`) está en la máscara; el cuerpo deja
   la máscara a 0 y no cambia.
2. **Quién la pone:** `PieceShader.sync_glass`, que ya se llama cada vez que cambian las zonas o el estilo, copia
   `has_zones` y la máscara de las zonas con transparencia > 0 al contorno.
3. **Brillo y tinte:** los del material «Cristal» de serie (color, brillo, borde), sin valores nuevos.
4. **Orden de dibujado:** el de MZ.2 (opaco → transparente sin escribir profundidad → contorno); sin `render_priority`.

## 5. Prueba (`probar_visor_transparente.gd`, sin ventana, con `main.gd`)

- Visor del astronauta: pasada transparente con `blend_mix`; cadena material → cristal → contorno; contorno con
  `glass_zones = 1`; con «Tela», 0 y sin pasada transparente; el shader del contorno descarta por la máscara.
- Casco felino: solo la zona 1 en la máscara (`glass_zones = 2`).
- `.glb`: la zona del visor escrita con `BLEND` y alfa 0,15; `GLTFDocument` la relee con `TRANSPARENCY_ALPHA` y ese alfa.
- Con `base/tights` y la opción de borrar: el visor está en `cull_skip` y las medias no.
- Control negativo: sin la copia en `sync_glass` falla «contorno»; sin `TRANSPARENCY_ALPHA` en `ZoneExport` falla `BLEND`.

## 6. Riesgos

- Una pieza mixta (marco opaco y cristal) tampoco tapa piel (D74, conservador).
- En el editor, una prenda transparente con máscara `oculta` sigue ocultando la piel de debajo (12.1b); ningún casco la
  trae. Si hace falta, otra tarea.
