# D29b — Pelo toon en el juego

> Ficha del 2026-12-16 (nivel: medio; un `.tres` más y dos variables en el script que viaja en la escena exportada).
> Un solo paso. Rama `trabajo-b`. Diseño del coordinador (el usuario puede cambiarlo).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** en un juego, con el personaje exportado (`heroe.tscn`, F40), el pelo se ve con su toon del editor
(color, banda de brillo, mechas M22, textura M63) y la banda sigue a la cabeza, como el cuerpo con D29.
**Hecho cuando:**
- Con peinado, junto a `heroe.tres` sale `heroe_pelo.tres`: el material del pelo del editor, con los shaders dentro
  (sin el addon) y sus mismos parámetros (salvo `hair_head` y `unlit`), con su contorno.
- `heroe.tscn` lo pone en la malla del pelo y su script (`SETUP`) le da `hair_head` cada fotograma desde el hueso `Head`.
- El `.glb` no cambia (material estándar, para otros motores). Sin peinado, salen los mismos archivos que antes.

## 2. Qué no entra

- Las demás piezas (ropa, accesorios) siguen con su material estándar en el juego.
- Pelo con zonas por color por vértice (`has_zones`; ningún peinado de los packs las tiene): al partirse por zonas en el
  `.glb` pierde los códigos; queda como trampa.
- Más de un peinado (PE.5: uno solo).

## 3. Archivos

`godot/addons/creador/export_scene.gd` (`SETUP`, `hair_of`, `read`, `save`, `_player`), `godot/app/body_view.gd`
(`start_export`, `finish_export_begin`), `pruebas/godot/probar_pelo_toon_juego.gd` (nueva).

## 4. Diseño

1. `ExportScene.hair_of(malla)` → `{"name", "material"}`: copia del material del pelo (shader copiado sin ruta, todos sus
   parámetros menos `hair_head`; sin `duplicate()`, que borra `hair_head` del original), `unlit` = false y su contorno
   (meta «outline») como `next_pass`. En el `.glb` el pelo no tiene UV2 y las mechas van pintadas en su color por vértice
   (`HairColors.paint`): en la copia, la mezcla `hair2_amount(UV2)` pasa a `COLOR.rgb × base_tex`.
2. `body_view.start_export` lo lee al empezar (como el resto del personaje) en `job["hair_toon"]`;
   `finish_export_begin` lo pasa a `ExportScene.read(…, hair)`, que lo guarda en `scene["hair"]`.
3. `ExportScene.save` escribe `<nombre>_pelo.tres` y en la `.tscn` un `ext_resource` `3_pelo` puesto en
   `hair_material` de «Animacion»; `_player` pone `hair` (el nombre de la malla).
4. `SETUP`: `@export var hair_material` y `hair`; `_ready` pone el material a la malla; `_process` calcula la cabeza
   una vez y la da al cuerpo (si `face_sdf` > 0, como D29) y al pelo (si hay `hair_material`).

## 5. Prueba

`probar_pelo_toon_juego.gd` (sin ventana): exporta con `BodyView.export_glb` (anime, `makehuman/long01` con mechas):
salen los 4 archivos; `heroe_pelo.tres` sin rutas, con banda y mechas por color por vértice y los parámetros del editor;
el `.glb` igual al exportado sin `hair_toon` (sha256, sin el número del nodo `_PhysicalBoneSimulator3D_<id>`, que
cambia en cada exportación desde antes); sin pelo, los 3 de antes. En un proyecto vacío: el pelo lleva el material,
tiene color por vértice y su `hair_head` gira 90° al girar `Head` 90° (`TURN_TOL_DEG` 1°, PROVISIONAL).
Además: `probar_cabeza_juego`, `probar_pelo_proyecto_vacio`, `probar_exportar`, `probar_luces_glb` y la autoprueba.

## 6. Trampas

- El script incrustado no puede usar nada del addon.
- Godot guarda `hair_material = null` en la escena: se quita, como `material = null`.
- Color por vértice: el `.glb` lo lleva lineal y la copia lo usa igual que el material estándar del `.glb` en Godot.
- Encontrado de paso (no es de D29b): `HairScene.measure` deja en el `.glb` un nodo `_PhysicalBoneSimulator3D_<id>`
  con un número que cambia en cada exportación (el `.glb` con pelo no sale idéntico dos veces).

## 7. Juicio visual

En `revision-visual.md` (D29b): abrir `heroe.tscn` en un proyecto vacío con un peinado con mechas, en Anime, y mirar
que el pelo se ve como en el editor y que su brillo se mueve con la cabeza.

## Estado

Hecha el 2026-12-16 (falta revisión visual).
