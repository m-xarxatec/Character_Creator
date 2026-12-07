# F39 — Personajes de ejemplo

> Ficha del 2026-12-07 (nivel: simple). Aprobada por el responsable. Solo la carpeta y el modo de abrirlos: los `.gmolde` de ejemplo los crea y pone el responsable. No toca el núcleo, la malla, los huesos, los presets ni la exportación.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que el programa traiga una carpeta de ejemplos y un menú para abrirlos como personaje nuevo.
**Hecho cuando:** `probar_ejemplos.gd` da TODO BIEN, `probar_comandos`, `probar_proyecto` y la autoprueba siguen bien y el control negativo salta.

## 2. Nivel de modelo

**Simple.**

## 3. Archivos

- Nuevos: `godot/datos/ejemplos/README.md`, `godot/app/example_list.gd`, `pruebas/godot/probar_ejemplos.gd`.
- `godot/app/main.gd` (menú «Ejemplos» en la barra de arriba, junto a «Nuevo…») y `godot/app/body_actions.gd` (`open_example`).
- Documentos: listado, `PLAN.md`, `revision-visual.md`, `README.md`.

## 4. Diseño

- La carpeta es `res://datos/ejemplos/`; el filtro `datos/*` de `export_presets.cfg` ya la mete en el `.pck`, no se toca. La autoprueba no mira esa carpeta.
- No hay menú «Archivo» (la barra de arriba tiene botones): el menú es un `MenuButton` «Ejemplos». Se rellena al abrirlo; sin ejemplos, «No hay ejemplos» desactivado.
- Abrir un ejemplo = `open_preset` sin recordarlo en «Recientes» y después `current_path = ""` y `saved_text = ""`: queda sin ruta y «con cambios», así «Guardar…» pide dónde. «Abrir» no tiene aviso de cambios sin guardar (se deshace con Ctrl+Z), así que este tampoco.

## 5. Pruebas

Lista ordenada, solo `.gmolde`, carpeta vacía y carpeta inexistente sin fallo; menú vacío desactivado; abrir deja la ruta vacía, «Personaje nuevo» y cambios; ejemplo roto avisa. Control: quitar el filtro de extensión o `current_path = ""` debe hacer saltar la prueba.
