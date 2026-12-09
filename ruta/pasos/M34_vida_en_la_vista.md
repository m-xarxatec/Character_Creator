# M34 — Vida en la vista

> Ficha del 2026-12-09 (nivel: medio). Fila M34 del listado. Escrita tras leer `eye_gaze.gd`, `character_updater.gd`,
> `shape_weights.gd`, `body_view.gd` (`_process`, `_update_gaze`, `set_expression`) y `settings_dialog.gd`.
> Señal de alarma §3.1 prevista: toca 5 archivos de código (núcleo nuevo, `body_view`, `settings_dialog`, `settings_file`, `main`).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** el personaje de la vista parpadea solo y mueve un poco los ojos. Solo en la vista.
**Hecho cuando:**
1. Parpadea cada 2,5–6 s con azar (a veces doble); blinkLeft y blinkRight suben a 1 y vuelven a 0.
2. Los ojos se apartan como mucho 1,5° de su sitio (micro-sacadas).
3. Una casilla en Ajustes › Vista 3D lo apaga; encendida por defecto; se recuerda.
4. No pisa lo del usuario: con una expresión puesta a mano, con un clip o con una pose que lleva huesos de ojos, se calla.
5. El `.glb` sale con los parpadeos a 0 y los ojos en reposo; `.tres`, presets, manifiesto, formato, malla y huesos, intactos.

## 2. Ya existía

La mirada (OV.1: `EyeGaze.aim/rest`, modo cámara/ratón/frente) y las expresiones a mano (9.7.2). No había parpadeo
automático ni micro-movimientos. M2b (mirada en el `.glb`) sigue aplazada; F64 no se toca.

## 3. Diseño

1. `godot/addons/creador/eye_life.gd` (nuevo, sin interfaz): `step(delta)` da `blink` (0–1) y `eye` (grados);
   `apply_blink(mesh, v)` pone `expr_blinkLeft/Right` y sus correcciones `*` (producto de sus partes); `nudge(skeleton, grados)`
   suma un giro pequeño a los huesos de los ojos tras `EyeGaze.aim`/`rest`, que ya reescriben el giro cada fotograma (no se acumula).
2. `body_view.gd`: `life_on`, `life`, `life_step(delta)` (desde `_process`; aplica el parpadeo al cuerpo y a `updater.pieces`)
   y la llamada a `nudge` dentro de `_update_gaze` si `_life_moves_eyes()`.
3. `settings_dialog.gd` (casilla + señal `life_chosen`), `settings_file.gd` (`get_life/set_life`, sección `vista`), `main.gd` (cableado).
4. Los valores van directos a las formas de la vista (sin `updater.update`, que es caro); el exportador ya no hornea las
   `expr_*` de la vista, y `set_values` las repone solo.
5. **No se tocan:** presets, `manifiesto.json`, formato del proyecto, `.glb`/`.tres`, malla, huesos, F64, M2b.

## 4. Prueba

`pruebas/godot/probar_ojos_con_vida.gd` (nueva, sin ventana, tiempo simulado de 60 s): parpadeos, cierre, vuelta a 0, ojo
mínimo y máximo, apagado, expresión a mano, pose con ojos y `.glb` (parpadeos a 0; ojo igual que con la vida apagada).
Controles negativos: quitar `expression == ""` → 1 fallo; radio del azar ×4 → 1 fallo.

## 5. Hecho y medido

- 16 parpadeos en 60 s (semilla 7), cierre 0,99; ojo máximo 1,48° (límite 1,5°).
- `.glb`: ojo a 0,0396° de su reposo, igual con y sin vida (diferencia propia de la exportación); parpadeos a 0.
- Límites nuevos, todos `# PROVISIONAL`: tiempos, 1,5°, 120°/s, 15 % de doble parpadeo (`eye_life.gd`) y rangos de la prueba.
- Sabido: con un clip no hay micro-movimientos de ojos; el parpadeo sí sigue, salvo con expresión a mano.
