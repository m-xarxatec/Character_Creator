# M59 — El proyecto lleva dentro las piezas importadas

> Ficha del 2026-12-12 (nivel: medio). Sin cambio del formato del texto (`ProjectFile.VERSION` sigue en 1): cambia el
> envoltorio del archivo cuando hay piezas importadas.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que un `.gmolde` compartido abra completo en otro ordenador, también con piezas importadas (13.3).
**Hecho cuando:** guardar un personaje con una pieza importada, borrar su pack de `user://packs` y abrir el archivo
vuelve a poner la pieza; y un proyecto sin piezas importadas sigue siendo el mismo texto de siempre.

## 2. Decisión del usuario (2026-12-12)

Mismo `.gmolde`, sin `.gmoldez` aparte: sin piezas propias es el texto de hoy; con ellas, el archivo es un ZIP con
`proyecto.gmolde` (el texto) y `packs/propia_<12 hex>/` (sus archivos). Se reconoce por la firma `PK\x03\x04`.
Sustituye a lo que decía `ruta/ARQUITECTURA.md` §«Piezas propias» (`.gmoldez`).

## 3. Contexto mínimo

`project_io.gd` (`write`, `read`, `thumbnail`); `piece_import.gd` (`save`, `_id`: el id es un hash del contenido);
`pack_library.gd` (`USER_ROOT`, `OWN_PREFIX`, `_add`); `body_view.gd` `rescan_packs`; `body_actions.gd`
`save_preset`/`open_preset`; `studio_cast.gd` 36 (usa `ProjectIO.read`).

## 4. Archivos

- Nuevo `godot/addons/creador/project_bundle.gd` (núcleo, sin interfaz, sin `class_name`):
  `is_bundle(path)`, `write(path, text, folders)`, `read(path)` (en memoria, con todas las comprobaciones),
  `extract(packs, root)` (a disco) y `read_text(path)` (solo el texto, para la miniatura).
- `godot/app/project_io.gd`: `write` hace ZIP si alguna pieza de algún personaje es de un pack propio que existe en
  `user://packs`; `read` abre los dos tipos, copia los packs que falten (no en Android: aviso) y llama a
  `view.rescan_packs()`; `thumbnail` lee el texto con `read_text`.
- Prueba nueva `pruebas/godot/probar_proyecto_con_piezas.gd`.
- `pruebas/godot/probar_importar_pieza.gd` (13.3e «sin la carpeta»): con la pieza dentro el archivo la trae; pasa a
  usar un `.gmolde` de texto sin la malla (como los de antes de M59), que es lo que esa comprobación quería.
- **No se tocan:** `project_file.gd` (formato), el código corto GM2, el autoguardado (texto), `body_actions.gd`,
  `studio_cast.gd`, `pack_library.gd`, `piece_import.gd`.

## 5. Diseño

1. Rutas del ZIP permitidas: `proyecto.gmolde` y `packs/propia_<12 hex>/<nombre>` (minúsculas, cifras, `_ - .`, sin
   empezar por punto). Las carpetas `packs/` y `packs/propia_…/` se ignoran. Cualquier otra rechaza el archivo entero.
2. Límites `# PROVISIONAL`: `MAX_FILES` = 256 entradas; `MAX_BYTES` = 512 MiB leídos en total. El texto, el límite de
   siempre (`ProjectFile.MAX_TEXT`).
3. Cada pack del ZIP trae `pack.json` con `"id"` igual a su carpeta y licencia `propia`; si no, se rechaza.
4. Se lee todo en memoria y se valida el texto (`ProjectFile.from_text` + `prepare`) **antes** de escribir nada en disco.
5. `extract`: un pack que ya está en `user://packs` se deja (mismo id = mismo contenido); si falla al escribir uno, se
   borra lo escrito de ese pack y sale un aviso. Después valida `PackLibrary` (como cualquier pack) y el `sha256` del
   proyecto vigila que la pieza sea la misma.

## 6. Prueba

`probar_proyecto_con_piezas.gd` (sin ventana, con `main.gd`; escribe en `user://prueba_m59/` y un `propia_*` en
`user://packs`, y lo borra todo):
- Proyecto sin piezas propias: empieza por `{` (texto de siempre).
- Con una pieza importada puesta: el archivo es ZIP con `proyecto.gmolde` y `packs/<id>/pieza.glb` y `pack.json`.
- Se borra el pack, se abre: el pack vuelve, la pieza se pone y no hay avisos de pieza que falta.
- `thumbnail` y `read_text` leen el texto del ZIP.
- Rechazos: ZIP cortado, ruta `../`, otro pack (`packs/base/…`), pack con id distinto de su carpeta, sin
  `proyecto.gmolde`; en todos, nada escrito en `user://packs`.
- Control negativo: que `read` acepte cualquier ruta -> falla «rechaza la ruta ../».
- También: `probar_proyecto`, `probar_importar_pieza`, `probar_escena_estudio`, la autoprueba.

## 7. Trampas

- `ZIPReader` no dice lo que ocupa una entrada antes de leerla (NO VERIFICADO que haya forma): un ZIP trampa podría
  gastar memoria antes de que salte `MAX_BYTES`.
- Un GameMolde anterior no abre un `.gmolde` con piezas (dice que no es JSON).
- Compartir el archivo comparte la malla importada: su licencia es cosa de quien la importó (D59).
- Android: `ZIPReader` allí, NO VERIFICADO; y no hay packs del usuario (M50): se lee el texto y se avisa.

## 8. Juicio visual

No.

## Estado

Hecho el 2026-12-12 con el OK del usuario. `ZIPPacker` añade solo las entradas de carpeta (`packs/`, `packs/<id>/`,
y `../` si se escribe `../x`): por eso se ignoran las carpetas permitidas y cualquier otra rechaza. Control negativo
(aceptar cualquier ruta): 2 FALLOS, con errores de otro sitio (JSON, formato): la prueba mira el motivo del rechazo.
Límites PROVISIONAL sin medir con un archivo real grande.
