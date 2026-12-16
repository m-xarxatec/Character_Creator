# D4b — El `.gmolde` lleva dentro las piezas del Taller

> Ficha del 2026-12-16 (nivel: medio). Amplía M59 (`ruta/pasos/M59_proyecto_con_piezas.md`) a las carpetas
> `taller_*` de D4. Sin cambio del formato del texto (`ProjectFile.VERSION` sigue igual) ni del texto del proyecto.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que un `.gmolde` con una pieza del Taller puesta abra completo en otro equipo.
**Hecho cuando:** guardar un personaje con una pieza del Taller puesta, borrar su carpeta de `user://packs` y abrir el
archivo la devuelve, se pone y el Taller la lista sin avisos; y si ya hay una `taller_<id>` distinta, no se pisa.

## 2. Qué no entra

- Fusionar o renombrar piezas en conflicto (la del usuario manda; solo aviso).
- Validar en memoria toda la pieza como `AssetStore._read_piece` (lo hacen después `PackLibrary` y `AssetStore`).
- Android: sigue sin packs del usuario (aviso, como M59).

## 3. Decisiones (las tomó el coordinador con lo más sencillo y seguro; el usuario puede cambiarlas)

1. Al guardar, las carpetas `taller_*` de las piezas puestas que existan en `user://packs` entran en el ZIP igual que
   las `propia_*`, con su subcarpeta (`packs/taller_<id>/fuentes/<imagen>.png`). Sin piezas propias ni del Taller,
   el `.gmolde` sigue siendo el texto de siempre.
2. Al abrir, una `taller_<id>` que no existe se copia (todo validado en memoria antes de escribir). Si ya existe, nunca
   se pisa; si su `pieza.glb` no es igual que la del ZIP, aviso «ya tienes una pieza del Taller «<nombre>» distinta:
   se usa la tuya».

## 4. Archivos

- `godot/addons/creador/project_bundle.gd`: `write` copia también subcarpetas; `_read_entries` admite las rutas de
  `taller_*`; `_check_packs` comprueba su `pack.json`; `extract` avisa del conflicto y escribe subcarpetas.
- `godot/app/project_io.gd`: `own_pack_folders` incluye `taller_*`; texto del aviso de Android.
- Prueba nueva `pruebas/godot/probar_taller_en_gmolde.gd`.
- **No se tocan:** `project_file.gd`, `asset_store.gd`, `pack_library.gd`, `body_actions.gd`.

## 5. Diseño

1. Rutas permitidas, además de las de M59: `packs/taller_<id>/<nombre>` y `packs/taller_<id>/fuentes/<nombre>`; `<id>`
   con el alfabeto de `AssetStore` (a–z, 0–9, `_`); `<nombre>` sin `/`, `\`, caracteres de control ni punto inicial
   (así no cabe `..`), y válido como nombre de archivo (la imagen de origen puede llevar espacios o acentos:
   `ImageSource._source_name`). Las carpetas `packs/taller_<id>/` y `…/fuentes/` se ignoran. Cualquier otra ruta
   rechaza el archivo entero.
2. `pack.json` de un `taller_*`: `id` igual a la carpeta y una sola pieza con `id` «pieza» y `edicion_sha256` (lo que
   `AssetStore._is_own` reconoce). La licencia es la de la receta (no se exige «propia»).
3. `extract`: con la carpeta ya en `user://packs`, se deja; si es `taller_*` y el sha256 de su `pieza.glb` no es el del
   ZIP, sale el aviso. Si falla al escribir, se borra lo escrito de ese pack (con sus subcarpetas).

## 6. Prueba

`probar_taller_en_gmolde.gd` (sin ventana, con `main.gd`; escribe en `user://prueba_d4b/` y un `taller_*` en
`user://packs`, y lo borra todo):
- Con una espada del Taller puesta: el archivo es ZIP con `packs/taller_<id>/pack.json`, `pieza.glb`, `edicion.json`.
- Se borra la carpeta y se abre: vuelve, se pone sin avisos y `AssetStore.list()` la da sin avisos.
- Conflicto (mismo id, otra espada): no se pisa (su `pieza.glb` sigue igual) y sale el aviso.
- Rechazos: `packs/taller_x/../y`, `packs/taller_x/otra/y`, `packs/taller_x/.oculto`, `pack.json` sin pieza.
- Control negativo: `own_pack_folders` sin `taller_*` -> falla «es un ZIP con la pieza del Taller».
- También: `probar_proyecto_con_piezas`, `probar_proyecto`, `probar_equipar_taller`, la autoprueba.

## 7. Trampas

- Dos equipos pueden tener una `taller_espada` distinta (el id sale del nombre, no es un hash): por eso el aviso.
- Compartir el archivo comparte también la imagen de origen de la pieza.
- `ZIPPacker` añade solas las entradas de carpeta (`packs/taller_<id>/fuentes/`): se ignoran (M59 §Estado).

## 8. Juicio visual

No.

## Estado

Hecho el 2026-12-16. Control negativo (`own_pack_folders` sin `taller_*`): 6 FALLOS. `ZIPPacker` añade la entrada `packs/taller_x/../`: la ruta `..` se rechaza ya por ella.
