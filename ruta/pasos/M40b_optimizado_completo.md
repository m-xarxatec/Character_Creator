# M40b — Lo que pierde el optimizado

> Ficha del 2026-12-16 (nivel: medio). Fila M40b del listado. Escrita tras leer `M40_exportar_optimizado.md`,
> `game_merge.gd`, `glb_exporter.gd` (`finish`, `_material`: el ORM de la piel, M26), `zone_export.gd`,
> `zone_map_bake.gd` (ORM y emisión horneados, M61b2) y `export_scene.gd`. Diseño del coordinador (el usuario puede cambiarlo).

## 1. Objetivo y «Hecho cuando»

**Objetivo (M40b1):** la malla junta de «Optimizado para juego» deja de ser mate: lleva el metal, la rugosidad y la
emisión de cada parte en dos atlas más, con las mismas baldosas y UV que el de color.
**Hecho cuando:**
1. Con una pieza metálica y una que emite (orbe de `claude_luces`: zonas Metal y Neón), el material único del `.glb`
   tiene `metallicRoughnessTexture` y `emissiveTexture`; en el atlas ORM la zona metálica tiene el azul alto y la piel bajo.
2. Lo que da cada vértice en los atlas es lo de su parte por separado (metal, rugosidad, emisión × su fuerza).
3. Sin metal ni emisión, no se escribe la textura de emisión (y sin nada que no sea mate, tampoco la ORM).
4. Sigue habiendo 1 malla, 1 superficie y 1 material; el `.glb` sin «Optimizado» sale idéntico (sha256).

## 2. Qué no entra

- **Líneas del ojo con borde suave:** con mezcla (BLEND) harían falta 2 superficies (no hay «una malla, un material»
  con dos modos de alfa en glTF). Se quedan con recorte (MASK).
- **M40b2, `.tres` toon de la malla junta:** el toon del cuerpo lee mapas propios de la piel (zonas, maquillaje,
  relieve, prenda) que la malla junta no tiene; haría falta un shader nuevo que lea el atlas. No es sencillo: fila
  nueva **M40b2** en el listado.
- UV2, borde de luz y suavidad de sombra (no existen en glTF).

## 3. Archivos

- Tocado: `godot/addons/creador/game_merge.gd` (único archivo de código).
- Prueba nueva: `pruebas/godot/probar_optimizado_completo.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: `glb_exporter.gd`, `character_baker.gd`, `export_scene.gd`, `zone_export.gd`, `zone_map_bake.gd`,
  presets, manifiesto, formato, malla, huesos, límites de pruebas viejas.

## 4. Diseño (una frase cada decisión)

1. **De dónde salen los valores:** del `StandardMaterial3D` que cada superficie ya lleva en el `.glb` normal
   (`ZoneExport.material`, `ZoneMapBake`, el cuerpo de M26): metal = `metallic` × azul de su textura, rugosidad =
   `roughness` × verde (como glTF), emisión = lo que Godot escribe (`emission` pasada a sRGB, ver `zone_export.gd`)
   × `emission_energy_multiplier` × su textura de emisión.
2. **Baldosas:** las mismas que el color (sitio, tamaño, recorte de UV); dos superficies solo comparten baldosa si
   también tienen el mismo metal, rugosidad y emisión.
3. **Atlas ORM (RGB):** R = 1, G = rugosidad, B = metal (en lineal); las texturas ORM se recortan como la de color.
   Si todas las baldosas son mate (metal 0, rugosidad 1, sin textura), no se escribe.
4. **Atlas de emisión (RGB, sRGB):** el color de emisión de cada baldosa dividido por la emisión más fuerte, que va en
   `emission_energy_multiplier` (glTF: `KHR_materials_emissive_strength`), con `emission` blanco. Si nada emite, no se escribe.
5. **Material:** como el del cuerpo en M26: `metallic` 1 y `metallic_texture`/`roughness_texture` = el ORM (canales
   azul y verde); Godot lo escribe como `metallicRoughnessTexture` (comprobado en M26 y aquí, en la prueba).
6. **Coste:** sin multiplicar píxel a píxel cuando el factor es 1 (cuerpo y mapas de zonas ya lo traen horneado).

## 5. Partición

- **M40b1** (esta ficha): atlas ORM y de emisión. Cabe en una vez (~120 líneas en `game_merge.gd`).
- **M40b2** (fila nueva): `.tres` toon para la malla junta.

## 6. Prueba

`probar_optimizado_completo.gd` (programa entero, sin ventana): camiseta y orbe. Comprueba en el JSON del `.glb`
1 malla / 1 superficie / 1 material con `metallicRoughnessTexture` y `emissiveTexture`; en la malla junta, por
vértice (buscado por posición en las partes por separado), el metal, la rugosidad y la emisión del atlas frente a los
de su parte; azul alto en el metal y bajo en la piel. Solo con la camiseta: sin `emissiveTexture`. Sin la casilla:
el `.glb` de `export_glb` es el mismo que el de la ruta apagada.

## 7. Trampas

- La emisión: Godot 4.7 escribe `emissiveFactor` pasando `emission` de lineal a sRGB (medido en MZ.5).
- `probar_exportar_juego.gd` (M40) exige «1 textura» con un hacha metálica: ahora salen 2 (color y ORM). Es lo que
  pide esta tarea; cambiar esa comprobación necesita aprobación (regla 9).

## 8. Juicio visual

El usuario abre el `.glb` optimizado (con el orbe o el hacha) en un visor glTF o en Godot: el metal brilla como en el
`.glb` normal y el neón se ilumina.

## Estado

M40b1 listo, falta revisión visual (2026-12-16). `probar_optimizado_completo.gd`: TODO BIEN; medido con camiseta y
orbe: texturas 11 → 3, `.glb` 2 257 524 → 2 650 276 bytes; emisión, peor 0,0039; con la piel de Metal, 0,9969 de los
vértices con textura ORM coinciden. `probar_exportar_juego.gd` falla solo «1 textura» (salen 2: el hacha es metálica):
pendiente de aprobar el cambio (trampa §7). M40b2: fila nueva.

Aprobado por el usuario (2026-12-16): `probar_exportar_juego.gd` pide ahora 2 texturas y 2 imágenes (color y metal/rugosidad) y que el material lleve `metallicRoughnessTexture`; pasa en verde.
