# M38 — La mano agarra sola

> Ficha del 2026-12-09 (nivel: medio). Fila M38 del listado. Escrita tras leer `F72_giro_agarre.md`, `M20a`, `M20c`,
> `M17_assets_deslizadores.md`, `rigid_piece.gd`, `eye_life.gd`, `static_pose.gd`, `body_view.gd` y `studio_view.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** con una pieza en `socket_hand_r` o `socket_hand_l`, los dedos de esa mano se cierran con la postura de
su tipo (puño para hacha, maza, bastón y espada; asa para escudo). Sale de datos: un asset nuevo solo necesita su
`"categoria"` en `pack.json` (o una línea en la tabla).
**Hecho cuando:**
1. En la vista y en el estudio los dedos giran al poner la pieza y vuelven al quitarla; cada mano va por su lado.
2. Con un clip o una pose, la mano que agarra sigue con su postura.
3. El `.glb` sale igual byte a byte con la mano cerrada que abierta (pose T de reposo). Reposo, malla, huesos, presets,
   manifiesto y formato del proyecto, sin cambios.

## 2. Archivos

- Nuevo: `godot/addons/creador/hand_grip.gd` (núcleo, sin interfaz).
- Tocados: `godot/addons/creador/agarres.json` (tabla `manos`), `godot/app/body_view.gd` (`grip_hands` en `_process`),
  `godot/app/studio_view.gd` (al entrar, cargar pose y volver a la T; `leave`).
- Datos de muestra: `assets_3d_codex/herramientas/categorias_piezas.py` (bastón, hacha, maza y los 3 escudos) y, al
  regenerar, `godot/packs/claude_objetos/pack.json` y `claude_escudos/pack.json` (solo «categoria»; los `.glb`, iguales).
- Prueba nueva: `pruebas/godot/probar_mano_agarra.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: `socket_*`, exportador, reposo, malla, huesos, presets, manifiesto, formato, límites existentes.

## 3. Diseño (una frase cada decisión)

1. **Datos:** `agarres.json` → `manos`: `categorias` (categoría → postura), `defecto` (pieza sin categoría en la tabla:
   puño) y `posturas` (grados hacia la palma de cada falange; dedos y pulgar). Valores PROVISIONALES.
2. **Curva:** cada falange gira desde su reposo sobre el eje (dedo × normal de la palma), sacado del reposo: vale con
   el reposo A de la vista, el T del horneado y cualquier pose del brazo.
3. **Con animaciones, lo más simple:** la postura **manda** sobre los dedos de la mano que agarra (no se suma); el resto
   del cuerpo sigue el clip o la pose. Se aplica cada fotograma después del clip (como la mirada).
4. **Soltar:** los dedos vuelven a su reposo; ninguna pose fija de serie mueve los dedos, así que es lo que tenían.
5. **Estudio:** cierra la mano al entrar, al cargar una pose y al volver a la T; al salir, esos dedos no se guardan.
6. **Exportar:** no cambia (el exportador fija la pose T). Exportar la postura (clip o dato) sería otra tarea.

## 4. Prueba

`probar_mano_agarra.gd`: hacha → derecha cerrada (85°, límite `CLOSED_DEG` 30 PROVISIONAL), nudillos hacia la palma,
izquierda abierta (`OPEN_DEG` 0,1 PROVISIONAL, medido 0,04°); escudo → izquierda «asa», holgura a la barra 3,5 mm
(`SHIELD_GAP_MM` 0 PROVISIONAL); quitar el hacha abre solo la derecha; caminando, la postura se mantiene; `.glb` igual
byte a byte; estudio cerrado y pose sin esos dedos. Controles negativos: sin `_curl` de dedos, 7 fallos; sin
`HandGrip.open`, 1 fallo.

## 5. M38b — El mango dentro del puño (elegido por el usuario)

En M38 el mango (+Y, como todas las muestras) cruzaba el puño a 66° de su eje: los dedos llegaban a 8,9 mm del eje
de un puño de cuero de 19,5 mm de radio. Ahora:
1. **Datos:** `agarres.json` → `manos` → `giros` → postura → `socket_hand_r`/`socket_hand_l` → `{giro, posicion}`; con
   «puno», el mango va a lo largo del puño (eje medio de flexión de los dedos, inclinado 10° en la palma), 22 mm hacia la
   palma y 34 mm hacia la muñeca desde los nudillos; la cara +Z mira hacia los nudillos; la izquierda, en espejo.
2. **Código:** `HandGrip.hand_place(card, hueso)`; `RigidPiece.grip_place(hueso, escala, card)` lo usa al poner la pieza
   (`default_place`) y al «Colocar» en una mano (`place_row.gd`). Un sitio guardado en el proyecto se respeta.
3. **Puño:** de [75, 85, 55] a [40, 80, 60] para que quepa el mango; buscado midiendo (posturas y sitios en rejilla).
4. **Prueba:** nudillos y puntas a 24,4 mm del eje (límite `GRIP_RADIUS` 19,5 mm, PROVISIONAL). Control: sin el giro de
   `socket_hand_r`, 4,4 mm y falla. Antorcha y linterna (puño) giran igual; orbe y escudo, no.
