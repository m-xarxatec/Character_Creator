# M11 — Pestaña Estudio: girar huesos, guardar la pose y sacar un PNG transparente

> Ficha del 2026-12-08 (nivel: fuerte). Fila M11 del listado; termina el 10.3 (`10.3_estudio_posar.md`: 10.3a, 10.3b y
> F22, F46 ya hechos). Escrita tras leer `app/studio_view.gd`, `world_pose.gd`, `joint_limits.gd`,
> `datos/animaciones/limites.json`, `app/main.gd` (pestañas, `_select_page`), `top_bar.gd`, `bone_labels.gd`,
> `platform.gd`, `body_view.gd` (`_gui_input`, `zone_at`, `set_touch_zones`), `probar_estudio*.gd` y `probar_ventana.gd`.
> Aprobado por el usuario (2026-12-08): pestaña nueva sin cambiar el sitio ni el comportamiento de las de antes.

## 1. Objetivo y «Hecho cuando»

Una pestaña **Estudio** (la última, tras «Taller de Assets») donde se elige un hueso (lista o toque en el personaje), se
gira con tres deslizadores dentro de su rango, se guarda y se abre la pose en `user://poses/` y se saca un PNG con fondo
transparente. Hecho cuando la prueba nueva pasa y siguen en verde `probar_estudio`, `probar_estudio_hilo`,
`probar_ventana`, `probar_limites` y la autoprueba.

## 2. Diseño (una frase cada decisión)

1. **Sitio:** «Estudio» va al final de la barra (índice 7): las 7 de antes no cambian de sitio. Su panel derecho es la
   página 7 del `TabContainer` (`STUDIO_PAGE`); la vista, las zonas y la barra de abajo son las de Cuerpo. Icono
   `vistas` (aprobado en 10.3). Solo si `Platform.can("estudio")` (PC y Android).
2. **Entrar y salir:** al elegir Estudio, `StudioView.enter_async` (F46, sin congelar; el panel dice «Preparando el
   estudio…»); al ir a otra pestaña, `leave()` (la pose se queda para la próxima vez). En el estudio se apaga «Tocar
   zonas» (si no, un toque saltaría a Cuerpo) y se ocultan «Probar huesos» y la lista de animaciones (mueven el vivo,
   que está oculto); al salir vuelven como estaban.
3. **Girar = tres deslizadores** (sirven con el dedo, sin gizmo): grados propios del hueso respecto a su padre, desde la
   pose T y en los ejes del personaje (X a su izquierda, Y arriba, Z al frente), con el método de giro y balanceo de
   `JointLimits` (el eje del hueso es «sobre sí mismo»). Con límites encendidos (`view.limits_on`), el rango de cada
   deslizador es el de `limites.json`; sin fila o con límites apagados, ±180°. Los hijos siguen al hueso (se escribe
   el giro local, como F22).
4. **Elegir hueso:** lista con `BoneLabels.BONES` (nombres en español) y toque sin arrastrar en la vista: el hueso cuyo
   segmento en pantalla (cabeza → cabeza del primer hijo) queda más cerca, a ≤ `PICK_PX` (24 px, cómodo con el dedo).
   Con el espejo de la vista, la x se voltea como en `zone_at`.
5. **Núcleo (`JointLimits`):** `compose(grados, fila)` (lo contrario de `degrees`; `clamp_turn` lo usa, sin cambiar lo
   que hace), `own_degrees`, `set_own_degrees` y `dial_limit(tabla, hueso, con_límites)`. No conoce la interfaz.
6. **Formato de la pose (D73):** `pose_file.gd` en el núcleo. JSON con claves ordenadas:
   `{"formato": "gamemolde-pose", "version": 1, "especie": "humana", "huesos": {hueso: [x, y, z, w]}, "cadera": [0, 0, 0]}`;
   `huesos` es `WorldPose.to_data(capture)` (giros en el mundo respecto a la pose T: vale para cualquier cuerpo) y
   `huesos` + `cadera` son los del `.gmolde` (M12 los podrá reutilizar). Versión mayor que la del programa o datos
   rotos → error (como D18). Nombre de archivo en minúsculas, `[a-z0-9_-]`. No cambia el preset ni el `.gmolde`.
7. **PNG:** `StudioView.save_png(ruta)`: espera dos `frame_post_draw` y guarda la textura del `SubViewport`
   (`transparent_bg`, sin sombra de suelo en el estudio). Sin ventana → `ERR_UNAVAILABLE`. Sale en
   `user://imagenes/estudio_<fecha>.png`; el panel dice la ruta. Tamaño = el de la vista (alta resolución es M13).
8. **Abrir pose:** lista de `user://poses/*.json` y «Abrir»: `WorldPose.apply` + límites + `follow_head`.
   «Restablecer hueso» y «Pose de reposo» (pose T). Sin Deshacer (aplazado en 10.3).
9. **Preparado para M12** (no se hace): biblioteca = carpeta + `PoseFile.list`; espejo = `WorldPose.mirror` sobre
   `huesos`; mezcla y bloqueos sobre los deltas; gestos = poses parciales (solo dedos) con el mismo formato.

## 3. Archivos

- Nuevos: `godot/addons/creador/pose_file.gd`, `godot/app/studio_panel.gd`, `pruebas/godot/probar_estudio_pestana.gd`.
- Cambian: `godot/addons/creador/joint_limits.gd` (§2.5), `godot/app/studio_view.gd` (`segments`, `pick_bone`,
  `save_png`, `load_pose`), `godot/app/main.gd` (la pestaña), `pruebas/godot/probar_ventana.gd` (la lista esperada
  añade «Estudio» al final y la barra pasa de 7 a 8 accesos; lo demás igual).
- No se tocan: malla, huesos, `datos/` (también `limites.json`), presets, formato del preset y del `.gmolde`, `.glb`,
  `world_pose.gd`, `body_view.gd`, `top_bar.gd`, las otras pestañas y sus paneles, límites de pruebas existentes.

## 4. Prueba (`probar_estudio_pestana.gd`, con ventana: el PNG necesita dibujar)

- Pestañas: las 6 páginas y los 7 accesos de antes, con sus nombres y en su sitio; «Estudio» al final; elegirlo entra
  (horneado en la vista) y deja «Tocar zonas» apagado; volver a Cuerpo sale (vivo visible) y lo devuelve.
- Girar: un deslizador del codo cambia la pose (la mano se mueve) y el antebrazo sigue; pasar del rango queda en el
  borde (`degrees` ≤ límite + `LIMIT_TOL_DEG`); `compose` ↔ `degrees` ida y vuelta.
- Elegir: tocar la cabeza proyectada del codo izquierdo → `LeftLowerArm`; lejos de todo → −1.
- Pose en archivo: guardar → reposo → abrir = misma pose (articulaciones ≤ `JOINT_MAX`); versión 2 y datos rotos →
  error; nombre saneado.
- PNG: existe, esquinas con alfa 0, el pecho proyectado con alfa 1.
- Control negativo: en `set_own_degrees`, no recortar al rango → falla «respeta el límite»; en `PoseFile.build`, no
  capturar → falla «misma pose»; en `save_png`, `transparent_bg = false` → falla «esquinas transparentes».
- Además: `probar_estudio`, `probar_estudio_hilo`, `probar_ventana`, `probar_limites`, autoprueba.

## 5. Juicio visual (del usuario)

Editor abierto, pestaña Estudio: elegir brazo, antebrazo, cabeza y pierna (lista y toque), girarlos, guardar y abrir
la pose, «Pose de reposo», guardar imagen y abrir el PNG. ¿Los deslizadores giran como se espera? ¿El toque elige el
hueso que se quería? ¿El PNG sale limpio, sin fondo?
