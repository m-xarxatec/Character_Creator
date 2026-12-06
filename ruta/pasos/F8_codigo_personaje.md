# F8 — Código de personaje

> Ficha del 2026-12-06 (nivel: medio). Sigue a F7. Sustituye el diseño de campos fijos de la nota 10.12 de `10_proyecto_y_estudio.md` (decisión del usuario: que entre todo lo nuevo).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** un texto corto que se copia y se pega para compartir un personaje sin archivos, y que lleva TODO lo que define al personaje, también lo que se añada más adelante.
**Hecho cuando:** `probar_codigo_personaje.gd` da TODO BIEN, `probar_ventana.gd`, `probar_autoguardado.gd`, `probar_proyecto.gd`, `probar_guardar_abrir.gd` y `probar_presets.gd` siguen bien y los controles negativos saltan.

## 2. Nivel de modelo

**Medio.**

## 3. Archivos

- Nuevo `godot/addons/creador/character_code.gd` (núcleo): `encode(project)` y `decode(code)`.
- `godot/app/project_io.gd`: `read` se parte en `read` + `prepare(loaded, view)` (misma lógica, reutilizable).
- `godot/app/body_actions.gd`: `character_code()`, `copy_code()`, `paste_code()`, botones; `open_preset` reparte su final en `_apply`.
- `godot/app/main.gd`: los dos botones en la barra de arriba, tras Guardar.
- Prueba nueva `pruebas/godot/probar_codigo_personaje.gd`.
- No se toca: malla, huesos, shaders, exportación, formato `.gmolde`.

## 4. Diseño

- Sin lista de campos: parte del proyecto que da `ProjectIO.build` y solo QUITA lo que no es el personaje (miniatura, escena, programa, nombre; del personaje: pose, posición, giro). Cualquier campo nuevo del `.gmolde` viaja solo.
- Formato: `GM1:` + base64 seguro para URL (sin `=`) del texto del proyecto comprimido con DEFLATE. La versión del proyecto va dentro; `ProjectFile` la migra o la rechaza.
- Decodificar: prefijo y versión, tope de código (`MAX_CODE`) y de bytes descomprimidos (`MAX_RAW`), luego `ProjectFile.from_text` + `ProjectIO.prepare` (igual que abrir). Error: aviso claro y no cambia nada.
- Piezas de packs: solo su identificador; las que faltan se avisan y el resto se carga (`wear_pieces`).
- «Pegar código» valida primero (inválido: error, sin preguntar) y, si sirve, pregunta siempre «¿Sustituir el personaje actual por el del código?» (Sustituir / Cancelar). Cancelar no cambia nada. Lo pegado queda sin nombre y «con cambios».

## 5. Pruebas y controles negativos

Ida y vuelta con varios deslizadores y una pieza coloreada; campo nuevo viaja sin tocar el codificador; vacío, prefijo malo, sin versión, versión futura, cortado, caracteres raros, no-compresión, bomba y demasiado largo dan error sin cambiar nada; pieza que falta se avisa. Controles: quitar el preset al codificar (salta) y quitar el tope `MAX_RAW` (salta la bomba) y pegar sin preguntar (salta «pegar válido pregunta»).

## 6. Trampas

- Mientras `ProjectFile` no guarde materiales propios en el personaje, viajan en `materiales` (se incluyen).
- Varios personajes: solo viaja el primero (el estudio permitirá 1).
- Un `ERROR: Decompression failed` del motor al probar textos rotos es esperado.
- La nota 10.12 (campos fijos, CRC16) queda sustituida por esta.
