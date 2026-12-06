# F13 — Cámara

> Ficha del 2026-12-06 (nivel: medio). Solo la vista de la app (`godot/app/`); no toca el núcleo, la malla, los huesos ni la exportación.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** vistas rápidas (Frente, ¾, Perfil, Espalda), zoom de la rueda hacia el punto bajo el ratón, espejo de la vista (solo la imagen) y doble clic para centrar la cámara.
**Hecho cuando:** `probar_camara.gd` da TODO BIEN, `probar_desplazar`, `probar_encuadre`, `probar_ventana`, `probar_comandos`, `probar_zona_rayo` y `probar_zonas` siguen bien sin tocar sus límites, y los controles negativos saltan.

## 2. Nivel de modelo

**Medio** (cuentas de cámara y entrada del ratón).

## 3. Archivos

- `godot/app/orbit_camera.gd`: `look_view`, `view_yaw`, `zoom_toward`, `center_on`, `mirrored`, teclas.
- `godot/app/view_bar.gd` (nuevo): chips Frente · ¾ · Perfil · Espalda y el interruptor Espejo, arriba a la izquierda de la vista.
- `godot/app/body_view.gd`: `point_at`, `set_mirror`, espejo con un shader sobre la imagen del contenedor, `zone_at` deshace el espejo.
- `godot/app/zone_ray.gd`: `hit_world` (punto del último rayo; sin otro cambio).
- `godot/app/commands_dialog.gd`: filas nuevas.
- Prueba nueva `pruebas/godot/probar_camara.gd`.

## 4. Diseño

- **Vistas:** yaw 0 = cámara en +Z (el personaje mira a +Z); ¾ = 45°, Perfil = 90° (otra vez: 270°, el otro lado), Espalda = 180°; cabeceo 5°. Quitan el desplazamiento. Giro suave (con «Reducir animaciones», de golpe).
- **Teclas** (no chocan con nada; Inicio y F1 ya existían): `1` Frente, `2` ¾, `3` Perfil, `4` Espalda (también el teclado numérico), `M` espejo.
- **Zoom hacia el ratón:** el punto bajo el cursor sale de un rayo contra el cuerpo (`ZoneRay`, pose de ahora) o, si no toca, contra el plano del centro de órbita. La cámara se acerca a ese punto en línea recta (por el desplazamiento), así que queda bajo el cursor. Respeta `MIN_DISTANCE`/`MAX_DISTANCE` y `MAX_PAN`.
- **Espejo:** voltea solo la imagen de la vista; no cambia valores, malla ni exportación. El ratón se lee al revés (arrastre, zona, zoom, doble clic) para que todo siga bajo el cursor. El gizmo de Colocar no se corrige (el espejo es para mirar).
- **Doble clic:** sobre el cuerpo, el centro de órbita pasa a ese punto (`pan`); en el vacío, vuelve a centrar en el personaje (como Inicio).

## 5. Pruebas y controles negativos

Ver cabecera de `probar_camara.gd`. Controles: frente y espalda cambiados (6 fallos); zoom que no mueve el desplazamiento (1); doble clic en el vacío sin recentrar (1).

## 6. Trampas y pendientes

- El primer paso de rueda sobre el cuerpo tarda ~280 ms (prepara `ZoneRay`); los siguientes ~7 ms.
- Fuera de ficha por decisión del usuario: **cámaras guardadas** (no se hacen).
