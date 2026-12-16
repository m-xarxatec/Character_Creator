# M39b — Las luces de las piezas en el `.glb`

> Ficha del 2026-12-16 (nivel: medio). Fila M39b del listado. Escrita tras leer `M39_luces_como_pieza.md`, `piece_light.gd`,
> `character_baker.gd`, `glb_exporter.gd`, `sockets.gd`, `rigid_piece.gd` y `studio_view.gd`. Diseño del coordinador
> (el usuario puede cambiarlo).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** cada pieza puesta que da luz en el editor (M39: antorcha, linterna, orbe) sale en el `.glb` con su luz.
**Hecho cuando:**
1. El `.glb` lleva `KHR_lights_punctual` (en `extensionsUsed`), una luz por pieza: tipo (punto o foco), color, intensidad,
   alcance y cono del foco.
2. La luz es hija del nodo del anclaje (`socket_hand_r`…) o del hueso de su pieza, en el sitio de la luz del editor; el foco
   mira a su dirección.
3. También con «Optimizado para juego» (M40). Volver a importar el `.glb` en Godot da un Light3D por pieza.
4. Sin piezas de luz, el `.glb` sale igual byte a byte que antes.

## 2. Qué no entra

- El parpadeo de la antorcha (solo en el editor; el `.glb` lleva la energía fija de la tabla).
- Sombras de luz (M39 no las tiene).
- El `.tres` del cuerpo no cambia.

## 3. Archivos

- Tocados: `godot/addons/creador/piece_light.gd` (`read`, `make`, `hang`; se quita `copy_to_socket`, que ya no usa nadie),
  `character_baker.gd` (lee las luces de las piezas rígidas y calcula su sitio), `glb_exporter.gd` (las cuelga en
  `after_bake`), `godot/app/studio_view.gd` (quita su copia: el horneado ya trae la luz).
- Prueba nueva: `pruebas/godot/probar_luces_glb.gd`.
- No se tocan: `body_view.gd`, `agarres.json`, `pack.json`, presets, manifiesto, formato, malla, huesos.

## 4. Diseño (una frase cada decisión)

1. **Datos, no nodos:** `CharacterBaker.prepare_bake` guarda de cada luz hija de una malla rígida sus datos
   (`PieceLight.read`: tipo, color, energía base, alcance, ángulo, parpadeo) y su sitio respecto al hueso; si el trabajo se
   descarta no queda ningún nodo suelto.
2. **Mismo sitio que la malla:** `compute_bake` la coloca como `RigidPiece.to_skinned` coloca la pieza (pose × sitio + suelo,
   sin escala) y guarda «local» = respecto al hueso horneado (o anclaje).
3. **Dónde se cuelga:** `PieceLight.hang`, tras `Sockets.to_nodes`: de un anclaje, en su nodo `<socket>_attachment/<socket>`;
   de otro hueso, en un `BoneAttachment3D` `<hueso>_luces`. El exportador de Godot la escribe como hija de ese nodo o hueso.
4. **Nombre:** `<malla de la pieza>_luz` (p. ej. `antorcha_m0_luz`).
5. **Estudio:** usa el mismo horneado, así que ya trae la luz (con su grupo y su parpadeo); se quita la copia de M39.

## 5. Unidades (comprobado con un script en Godot 4.7.2)

- `intensity` = `light_energy` tal cual (sin conversión); `range` = alcance en metros.
- `color` se escribe en lineal (`srgb_to_linear`); al importar vuelve el mismo color del editor.
- Foco: `outerConeAngle` = `spot_angle` en radianes; `innerConeAngle` lo calcula Godot.
- Al importar el `.glb` en Godot salen la misma energía, color, alcance y ángulo. En otros programas (Blender) la
  intensidad glTF se lee como candelas: la fuerza que se vea allí puede no coincidir con el editor (no comprobado).

## 6. Prueba

`probar_luces_glb.gd` (sin ventana): sin piezas, igual byte a byte tras poner y quitar la antorcha; antorcha (mano derecha),
linterna (mano izquierda) y orbe (cabeza): extensión, tres luces, padre, tipo, color, intensidad (con la antorcha a media
oscilación), alcance, cono, sitio (0,1 mm PROVISIONAL) y dirección del foco (0,1° PROVISIONAL); lo mismo con «Optimizado
para juego»; al importar, tres Light3D. Controles negativos: sin `hang` → 16 fallos; energía del parpadeo en vez de la
base → 3 fallos.

## 7. Trampas

- El hueso de la cabeza sale con los ejes del perfil humanoide: ahí la prueba mira la distancia al hueso, no el vector.
- `probar_luz_pieza.gd` (M39) dice que con antorcha el `.glb` no lleva luces, pero su comprobación no mira de verdad
  (`get_string_from_ascii` corta en el primer byte 0 del `.glb`): sigue en verde. Hay que corregirla (pendiente de OK).

## 8. Juicio visual

Abrir el `.glb` exportado con antorcha, linterna y orbe en un proyecto de Godot (o en Blender) y ver que iluminan desde la
pieza. Casillas en `revision-visual.md` § M39b.

## Estado

Listo, falta revisión visual (2026-12-16).
