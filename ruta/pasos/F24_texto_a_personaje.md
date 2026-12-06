# F24 — Texto a personaje sin IA

> Ficha del 2026-12-06 (nivel: medio). Núcleo pequeño, un diccionario en datos y una prueba.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** escribir «mujer alta con pelo largo y cuernos» y que el personaje cambie: palabras sueltas o parejas eligen plantillas, deslizadores, piezas y colores. Sin IA ni red.

**Hecho cuando:** `probar_texto.gd` da TODO BIEN y los controles negativos saltan.

## 2. Nivel de modelo

**Medio.**

## 3. Archivos

- Nuevo `godot/addons/creador/text_to_character.gd` (núcleo, sin interfaz): normalizar, leer el diccionario, interpretar y aplicar.
- Nuevo `godot/addons/creador/palabras.json`: el diccionario, por especie (como `materiales.json`; no va en `datos/`, así el manifiesto y su `version` no cambian).
- `godot/export_presets.cfg`: el filtro de inclusión suma `addons/creador/palabras.json` (como `materiales.json`).
- `godot/app/zone_picker.gd` (campo de texto + «Aplicar» + aviso, bajo «Repetir tirada») y `godot/app/main.gd` (`apply_description`).
- Nueva `pruebas/godot/probar_texto.gd`.
- No se toca: malla, huesos, shaders, exportación.

## 4. Diseño

- Entrada del diccionario: `{"palabras": [...], "acciones": [...]}`. Las palabras se guardan normalizadas (minúsculas, sin tildes); pueden ser 1 a 3 palabras («pelo largo»).
- Acciones: `{"preset": id}` (plantilla de `datos/<especie>/presets/`), `{"fijar": {id: valor}}` (0–1), `{"sumar": {id: delta}}`, `{"pieza": "pack/id"}`, `{"color": "pelo"|"piel", "rgb": [r,g,b]}`.
- Intensificadores («muy», «algo», «poco»…): multiplican el efecto; en `fijar` alejan o acercan el valor del neutro del deslizador.
- Orden: primero las plantillas (sustituyen todo el cuerpo), luego el resto en el orden del texto. Un deslizador va a los dos lados si tiene dos.
- Candados de F6: tras calcular, las zonas con candado vuelven a su valor (se avisan). Las piezas y colores no dependen de zonas.
- Palabras de relleno («de», «con», «y»…) se saltan sin avisar; el resto desconocido se lista en el aviso y se ignora.
- Deshacer: los valores van con un solo `editor.load_values` (un cambio). Las piezas y colores no entran en Deshacer (como al ponerlas a mano).
- `validate` comprueba que cada entrada apunta a presets, deslizadores y piezas que existen.

## 5. Pruebas y controles negativos

«alto» sube la altura, «bajo» la baja, «muy alto» más que «alto»; «cuernos» pone la pieza; mayúsculas y tildes dan igual; palabra desconocida avisa y no cambia; candado respetado; Deshacer vuelve; el diccionario entero es válido. Controles: una entrada a una pieza inexistente; ignorar el candado.

## 6. Trampas

- Sin deslizador Edad (D42): niño/anciano se aproximan con Altura y los demás.
- «orco» y «elfo» no son piezas ni plantillas: son combinaciones de deslizadores y color que ya existen.
