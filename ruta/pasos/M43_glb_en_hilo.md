# M43 — Guardar el .glb en un hilo

> Ficha del 2026-12-09 (nivel: medio). Fila M43 del listado. Escrita tras leer `glb_exporter.gd` (`write`),
> `body_view.gd` (`finish_export`), `body_actions.gd` (`_in_thread`, `_exit_tree`) y las filas OPT.3c de `PLAN.md`.
> No existía nada parecido (OPT.3c se quitó).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que lo lento de escribir el `.glb` vaya en un hilo sin bloquear la ventana, y que cerrar a mitad no deje
un archivo roto ni cuelgue el programa.
**Hecho cuando:** el `.glb` sale igual byte a byte; la ventana sigue dibujando mientras se escribe; cerrar a mitad
espera a que acabe y no queda ni `.glb` a medias ni el temporal.

## 2. Archivos

- Tocados: `godot/addons/creador/glb_exporter.gd` (`write` partida en `write_prepare`, `write_part`, `write_end`),
  `godot/app/body_view.gd` (`finish_export` partida en `finish_export_begin` / `finish_export_end`),
  `godot/app/body_actions.gd` (`_finish_in_thread`, `quit` aplazado).
- Prueba: nueva `pruebas/godot/probar_glb_hilo.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: presets, manifiesto, formato, malla, huesos, límites existentes.

## 3. Diseño (una frase cada decisión)

1. **Qué va al hilo:** solo `write_to_filesystem` (serializar y escribir: unos 245 ms con ventana); montar el documento
   (`append_from_scene`, 30 ms) se queda en el principal. El hilo no puede ir con el principal parado en `wait_to_finish()`
   (se cuelga: es lo que pasó en OPT.3c); se espera con fotogramas, como `_in_thread`.
2. **Archivo temporal:** el hilo escribe `<nombre>.parcial.glb` (acaba en `.glb`: GLTFDocument elige formato por la
   extensión) y el principal lo renombra al final; si algo falla se borra el temporal y el destino no se toca.
3. **Cerrar a mitad:** `BodyActions.quit()` con una exportación en marcha no cierra: marca `quit_after_export` y cierra
   al acabar de guardar (el archivo sale entero). `_exit_tree` sigue esperando al hilo solo como último recurso.
4. **Lote (F11):** `export_in_thread` usa la misma ruta.

## 4. Prueba

`(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_glb_hilo.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')`

Medido con ventana: la fase final bloqueaba 335 ms en el principal; con hilo, el segundo peor fotograma es de 58-59 ms
(el peor, ~500 ms, es la subida de las mallas nuevas a la tarjeta y pasa igual sin hilo). Ganado: unos 245 ms.
Headless: 188 ms → 29 ms. Límite nuevo `MAX_GAP_MS` = 120 ms (`# PROVISIONAL`).
`probar_zonas_dano.gd` ya fallaba antes («apagada, igual byte a byte…»): no es de este paso.
