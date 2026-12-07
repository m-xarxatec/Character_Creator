# F46 — Estudio de poses en un hilo

> Ficha del 2026-12-07 (nivel: medio). Sale de la ficha 10.3 §5 («si se mide > 1 s, se pasa al hilo con el patrón de
> `body_actions.gd`»). Medido antes: entrar bloquea la ventana 902 ms (`probar_estudio`, MEDIDA 10.3b).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** entrar en el estudio no congela la ventana: lo pesado del horneado va en un hilo, como al exportar (P.1).
**Hecho cuando:** `enter_async` vuelve enseguida, la ventana sigue dibujando mientras hornea y el personaje sale igual
que con `enter`; salir, volver a entrar o cerrar a mitad no deja hilos vivos, ni errores, ni nodos huérfanos.

## 2. Archivos

- `godot/app/studio_view.gd` (`enter_async`, `busy`, `stop`, señal `entered`; `enter` sigue síncrono).
- `pruebas/godot/probar_estudio_hilo.gd` (nueva).
- **No se tocan:** `glb_exporter.gd`, `character_baker.gd`, `body_view.gd`, `body_actions.gd`, `probar_estudio.gd` y sus
  límites. Hoy no hay pestaña ni panel del estudio (`studio_panel.gd` no existe): sin interfaz nueva; quien la haga
  usará `busy()` y `entered` para «Preparando el estudio…» (como «Exportando…» en P.1).

## 3. Diseño

Decisiones (una frase cada una):

- **En el hilo, lo mismo que en P.1:** `GlbExporter.compute_bake` y `GlbExporter.compute`, que solo tocan arrays e
  `Image` del trabajo (`job`). `start_export`, `after_bake`, `finish` y poner el personaje en la vista, en el hilo
  principal.
- **Un solo hilo a la vez:** si se pide entrar mientras trabaja, no se lanza otro; la petición queda apuntada.
- **Número de turno:** `leave()` y `stop()` suben `_turn`; al acabar cada parte, si el turno cambió, el horneado viejo
  se descarta (se libera su personaje) y, si hay una entrada apuntada, se hornea otra vez con el cuerpo de ahora. Así
  «salir, cambiar el cuerpo y volver a entrar» nunca pone el cuerpo viejo.
- **Siempre `wait_to_finish()`:** al acabar cada parte (sin bloquear: se espera fotograma a fotograma a que acabe); al
  salir a mitad, el hilo termina solo y se recoge igual, sin congelar la salida; al cerrar la vista (`tree_exiting`) y
  antes de un `enter` síncrono, `stop()` lo espera ya (bloquea como mucho lo que le quede). El dueño guarda el estudio mientras trabaje
  (si lo suelta a mitad, Godot avisa del hilo sin recoger; `stop()` antes). Sin árbol (sin fotogramas), `enter_async` hace `enter`.
- **El hilo propio, no el de otro:** cada espera compara con su `Thread` local (no con `_thread`), para que un hilo
  nuevo no se tome por el viejo.
- **`enter` síncrono se queda** (lo usan `probar_estudio` y `probar_textura_pieza`); los dos comparten `_start_job` y
  `_place`.

## 4. Riesgos y cómo se cubren

| Riesgo | Cómo se evita | Qué prueba lo ve |
| --- | --- | --- |
| Tocar nodos o materiales desde el hilo | Solo funciones que P.1 ya corre en hilo, sobre el `job` | Salida sin «thread»/ERROR; resultado igual al síncrono |
| Ventana congelada | Espera con `await process_frame` | Fotogramas durante el horneado y hueco mayor (control: trabajo en el hilo principal) |
| Dos hilos a la vez | `_thread` ocupado → solo se apunta | «entrar dos veces» lanza 2 hilos (dos partes), no 4 |
| Resultado viejo encima | `_turn` | Salir, cambiar la altura y entrar: sale el cuerpo nuevo (control: sin comprobar el turno) |
| Hilo vivo al salir o cerrar | Recogida al acabar; `stop()` en `tree_exiting` | `busy()` falso al poco; cerrar la vista a mitad; salir del programa a mitad sin avisos |
| Fugas | Liberar el personaje descartado | Nodos huérfanos iguales tras 20 entradas y salidas |

## 5. Pruebas

`(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_estudio_hilo.gd)`; además
`probar_estudio`, `probar_limites`, `probar_exportar_hilo` y `probar_textura_pieza`. Límites nuevos `# PROVISIONAL`.
Controles negativos (se deshacen a mano): sin comprobar el turno; trabajo en el hilo principal; sin `stop()` al cerrar.
