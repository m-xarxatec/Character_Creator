# D29 — Cabeza en el juego

> Ficha del 2026-12-15 (nivel: medio; script que viaja en la escena exportada). Un solo paso. Rama `trabajo-b`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** en un juego, con el personaje exportado (`heroe.tscn`, F40), la sombra de cara limpia (D23) sigue a la
cabeza al girarla o al animarla, como en el editor y en el Estudio.
**Hecho cuando:**
- En la escena exportada, `hair_head` del material del cuerpo se pone cada fotograma desde el hueso `Head` del esqueleto
  que haya (también con BoneMap, `GeneralSkeleton`), igual que la vista: mismo centro y mismos ejes.
- Sin el addon (la escena sigue funcionando en un proyecto vacío, F40).
- Un personaje sin sombra de cara limpia se ve igual que hoy.

## 2. Qué pasa hoy (leído el 2026-12-15)

- `hair_head` (mundo → cabeza, centro a `HEAD_CENTER_UP` 0,075 m a lo largo del hueso) lo pone `body_view._process`
  en el editor y `StudioView.follow` en el Estudio, con `BodyView.head_of(skeleton, axes)`. Fuera, **nadie**: en el
  juego queda la identidad y la sombra de cara limpia se calcula como si la cabeza estuviera en el origen y sin girar.
- Los ejes: el hueso `Head` del horneado no tiene los ejes del vivo (Proporciones, pose T); el Estudio los corrige con
  `StudioView.head_axes_of(vivo, horneado)` (una `Basis`, calculada una vez).
- `heroe.tscn` (F40, `export_scene.gd`) ya lleva un script incrustado (`SETUP`, `extends AnimationPlayer`) que en
  `_ready` pone el `.tres` al cuerpo y busca el esqueleto. Viaja sin el addon (MIT).
- El pelo del `.glb` lleva `StandardMaterial3D` (AB.7): en el juego no tiene banda de brillo que seguir.

## 3. Contexto mínimo

`godot/addons/creador/export_scene.gd` (entero; `SETUP`, `read`, `save`); `godot/app/body_view.gd` `head_of`
(~1348) y `HEAD_CENTER_UP` (~111); `godot/app/studio_view.gd` `head_axes_of` (~762) y `follow` (~750);
`pruebas/godot/probar_pelo_proyecto_vacio.gd` (prueba de la escena exportada en un proyecto vacío).

## 4. Decisiones del usuario

| # | Pregunta | Opciones | Recomendación |
| --- | --- | --- | --- |
| 1 | Dónde va | a) En el script que ya viaja en `heroe.tscn` (`SETUP`) · b) Un script aparte junto al `.glb`, para quien use solo `.glb` + `.tres` | **a**: ya viaja y ya conoce el cuerpo y el esqueleto; b se puede apuntar como idea |
| 2 | Cuándo | a) Cada fotograma, siempre (una matriz: casi nada) · b) Solo si el `.tres` tiene la sombra de cara limpia encendida (`face_sdf` > 0) | **b**: sin la sombra de cara limpia no hace falta y la escena queda como hoy |
| 3 | El pelo | a) Solo el cuerpo (el pelo del `.glb` no tiene banda) · b) Exportar también el material toon del pelo | **a**: b es otra tarea (se apunta en el listado) |

## 5. Diseño (con 1a, 2b, 3a)

Archivos: `godot/addons/creador/export_scene.gd`, `godot/app/body_view.gd` (le pasa los ejes al exportar, si hace
falta), prueba.

1. `SETUP` gana `@export var head_axes := Basis()` y `@export var head_up := 0.075`, y guarda en `_ready` el material,
   el esqueleto y el índice de `Head`. `_process`: si `face_sdf` > 0, `hair_head = (esqueleto.global_transform ×
   pose global de Head × Transform3D(head_axes)).translated_local(0, head_up, 0).affine_inverse()` — la misma cuenta
   que `BodyView.head_of`, copiada (el script no puede depender del addon). Sin esqueleto o sin `Head`, nada.
2. `ExportScene.read` recibe y guarda los ejes (`StudioView.head_axes_of(vivo, horneado)`; la vista es quien tiene el
   vivo) y `save` los escribe en la `.tscn`.
3. El `.glb` y el `.tres` no cambian.

## 6. Prueba

`probar_cabeza_juego.gd` (sin ventana): exporta (como `probar_pelo_proyecto_vacio.gd`), carga `heroe.tscn` en una
escena sin el addon con `face_sdf` 1, gira el hueso `Head` 90° y tras un fotograma comprueba que `hair_head` es el de
`BodyView.head_of` con los mismos ejes (diferencia < 1e-4) y que cambió al girar. Con `face_sdf` 0, `hair_head` sigue
en la identidad. Control negativo: sin `head_axes` en `SETUP` → la comprobación de los ejes falla.
Además: `probar_pelo_proyecto_vacio`, `probar_exportar` y la autoprueba.

## 7. Trampas

- El script incrustado no puede usar nada del addon (ni `BodyView` ni `BodyMaterial`): la cuenta va copiada.
- Con BoneMap, Godot renombra el esqueleto y puede cambiar los ejes de los huesos (D64): comprobar que el hueso
  `Head` sigue llamándose así y que los ejes guardados siguen valiendo; si no, decirlo.
- `_process` en un `AnimationPlayer`: corre aunque la animación esté parada. Ponerlo después de que la animación
  mueva los huesos (si sale un fotograma de retraso, se acepta y se dice).

## 8. Juicio visual

En `revision-visual.md`: el usuario abre `heroe.tscn` en un proyecto vacío, con la sombra de cara limpia encendida, y
mira que la sombra sigue a la cabeza al animarse.

## 9. Si te atascas

- Los ejes no cuadran con BoneMap → guardar los ejes solo sin BoneMap y apuntarlo.

## Estado

Ficha aprobada el 2026-12-15 (1a, 2b, 3a). Hecha el 2026-12-15 (falta revisión visual).
