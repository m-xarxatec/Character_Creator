# IB.5 — Prueba de inventario, cierre y limpieza (interface)

> Ficha del 2026-12-14 (nivel: medio). **Hecha el 2026-12-14** (falta revisión visual del usuario). Rama `interfaz-b`. Guía: `diseno/maqueta_v3.md` §5 Paso 5.

## 1. Objetivo y «Hecho cuando»

- `probar_inventario_b.gd` recorre cada herramienta, parte y sección del panel (abiertas), y los menús ☰, Azar, Simetría, Ver y «Medidas e informe». Apunta el texto de cada control a la vista (etiqueta o botón) y lo compara con `pruebas/godot/datos/inventario_b.json`:
  - (1) cada sección tiene sus controles, cada uno las veces apuntadas;
  - (2) lo que sale una sola vez en toda la interfaz (206 textos) sigue saliendo una sola vez.
- Control negativo: quitar «Tobillo» o duplicar «Prenda base» → 2 FALLOS cada uno.
- Capturas de la revisión (`capturar_interfaz_b.gd`): inicio, cada herramienta, cada menú y la rueda, en claro y oscuro, en 1280×720, 1440×900 y 1920×1080.
- Borrados propuestos al usuario; no se hacen sin su OK.

## 2. Archivos

Crear:
- `pruebas/godot/probar_inventario_b.gd`
- `pruebas/godot/datos/inventario_b.json`, generado con `-- --guardar` y revisado a mano: cada sección con sus textos.
- `pruebas/godot/capturar_interfaz_b.gd`

Modificar:
- `godot/app/main.gd`: la galería de Plantilla se ve siempre.

## 3. Desviaciones

- El inventario guarda `{sección: {texto: veces}}` y la lista de únicos, en vez de filas `[herramienta, parte, sección, texto]`. Así un mismo texto en dos sitios distintos (p. ej. «Puño» en mano izquierda y derecha) no se toma por un repetido.
- Las listas que dependen de los datos (piezas, materiales, poses y piezas guardadas) solo se comprueban como sección.
- `zone_picker.gd` y `zone_silhouette.gd` se usan todavía: sus controles van en el menú Azar. No se proponen para borrar.

## 4. Prueba

```sh
(ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_inventario_b.gd 2>&1 | grep -E 'FALLO|RESULTADO')
(ulimit -v 8000000; timeout 500 godot --path pruebas/godot -s capturar_interfaz_b.gd -- 1280 720)
```
