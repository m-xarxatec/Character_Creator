# F63 — Guardar el estilo de los ojos en el proyecto

> Ficha del 2026-12-08 (nivel: medio). Pedido: visto en M4; el estilo de ojos (OV.2) se pierde al reabrir. El usuario
> aprobó cambiar el formato (subir versión).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que el estilo de cada ojo (`EyeStyle.DEFAULTS`: colores, rayas, pupila, brillos, humedad) se guarde y se
cargue con el preset y, por tanto, con el `.gmolde` (que lleva el preset dentro) y el código de personaje.
**Hecho cuando:** guardar → cargar da el mismo estilo en los dos ojos (también distintos); un preset o proyecto viejo
abre con los ojos de serie, sin error; un ojo o una clave inventados dan error; lo demás no cambia.

## 2. Archivos

- Tocados: `godot/addons/creador/preset.gd` (versión 4, campo `ojos`), `godot/addons/creador/eye_style.gd` (`clean`
  pública, `style`/`apply_style`), `godot/app/preset_file.gd` (guarda y pone los ojos), `godot/app/eyes_panel.gd` y
  `godot/app/main.gd` (el panel se pone como el ojo cargado), `pruebas/godot/probar_presets.gd` (versión 3 → 4 y casos
  nuevos), `probar_guardar_abrir.gd` y `probar_proyecto.gd` (una comprobación cada una). Documentos: `godot/datos/FORMATO.md`, `ruta/ARQUITECTURA.md` no (ya dice «cada bloque lleva su versión»),
  `ruta/DECISIONES.md` (D70), listado, `PLAN.md`.
- No se tocan: presets de serie (`godot/datos/humana/presets/*.json`, siguen en versión 3 y se migran al leer),
  `project_file.gd` (su versión sigue en 1: guarda el preset tal cual y lo valida `Preset`), exportador, shaders, límites.

## 3. Diseño

- **Versión del preset 3 → 4** (no la del proyecto): `ARQUITECTURA.md` §1, «cada bloque lleva su versión»; el proyecto
  no valida el preset. Un programa viejo que abre un `.gmolde` nuevo da «versión 4; este código lee la 3» (claro).
- Campo nuevo `"ojos": {"l": {clave: valor…}, "r": {…}}`; se escriben siempre los dos ojos y las 12 claves (colores
  `[r, g, b]`, listas como número entero, números a 4 decimales).
- Carga: lado o clave que falta → el de serie; lado o clave desconocidos → error («ojo desconocido»); tipo malo → error;
  fuera de rango → se recorta (`EyeStyle.clean`, como el panel).
- `_migrate`: versiones 1, 2 y 3 (sin `ojos`) reciben `"ojos": {}` → ojos de serie. `RETIRED_FINISH_KEYS` igual.
- Deshacer: el panel de ojos no entra (no se añade). Autoguardado y «cambios sin guardar»: comparan el texto del
  proyecto, así que el estilo entra solo al ir en el preset (no hay código nuevo para eso).

## 4. Pruebas

`probar_presets.gd`: `_check_eyes` (ida y vuelta con ojos distintos; preset v3 sin `ojos` → de serie; error con lado y
clave inventados y con color mal escrito; recorte). Las comprobaciones de versión pasan de 3 a 4 (cambio del formato,
no de límite). Control negativo: no escribir `ojos` en `to_dict` → FALLO. También `probar_proyecto.gd`,
`probar_ojo_exportado.gd`, `probar_guardar_abrir.gd` y la autoprueba.

## 5. F63b — Ojos en Deshacer (pedido del usuario, 2026-12-08)

- **Objetivo:** los 12 ajustes de cada ojo y «Ojos iguales» entran en Deshacer/Rehacer; un arrastre o un color elegido
  en el selector = un paso.
- **Archivos:** `godot/app/body_editor.gd` (el historial guarda `{valores, extra}`; `set_extra`, señal `extra_changed`;
  `_replace` respeta un cambio en curso), `godot/app/eyes_panel.gd` (`state`/`apply_state`, avisa al editor; arrastre
  como `slider_row.gd`; color: `pressed` → `popup_closed`), `godot/app/main.gd` (le pasa el editor),
  `godot/app/body_actions.gd` (abrir = un solo cambio, también para los ojos), `pruebas/godot/probar_estilo_ojo.gd`.
- **Diseño:** el mismo historial de `BodyEditor` (no otro): `extra` es estado sin deslizador; lo pone el panel y, al
  deshacer, `extra_changed` lo vuelve a poner en el panel y los ojos.
- **Pruebas:** `probar_estilo_ojo` `_check_undo` (deshacer/rehacer, arrastre y color = 1 paso, «Ojos iguales»).
  Controles negativos: sin `_remember` en `set_value` → 8 FALLOS; sin `begin_change` → arrastre de 5 pasos. Pasan
  `probar_edicion`, `probar_fila`, `probar_plantillas`, `probar_simetria_relativa`, `probar_texto`, `probar_guardar_abrir`,
  `probar_presets` y la autoprueba.
