# F114 — Quitar la ropa del Taller

> Ficha del 2026-12-13 (nivel: simple). Fila F114 del listado. Decisión del usuario D80: el Taller solo hace armas; la
> edición de ropa vendrá en la v3. Escrita tras un grep de «camiseta» en `godot/` y `pruebas/godot/`.

## 1. Objetivo y «Hecho cuando»

El Taller deja de enseñar el modo «Camiseta» (hoy un hueco sin hacer) y la receta deja de conocer `camiseta_basica`.
**Hecho cuando:** el Taller tiene solo «Espada» y «Desde imagen»; nada del código del Taller nombra la camiseta; las
pruebas del Taller pasan sin comprobar la camiseta. Las espadas y piezas desde imagen guardadas abren igual.

## 2. Archivos

- `godot/app/taller_assets/workshop_page.gd`: `MODES`, `PROPERTIES` y lo que solo sirve a la camiseta (muestra
  `BoxMesh`, «planned», botones apagados por ser camiseta…), si queda sin uso.
- `godot/addons/creador/taller_assets/asset_recipe.gd`: fuera `camiseta_basica` de `DEFAULTS`. Una receta con ese
  modo pasa a «modo de receta desconocido» (nunca se pudo guardar: «aún no»).
- `asset_store.gd` y `workshop_autosave.gd`: solo si tienen una rama propia de la camiseta.
- Pruebas: `probar_ventana.gd`, `probar_generador_espada.gd`, `probar_biblioteca_asset.gd`, `probar_receta_asset.gd`.
  Se quitan o cambian **solo** las comprobaciones de la camiseta (no son límites: comprueban algo que ya no existe);
  donde se usaba «camiseta» como modo inválido, se usa un modo inventado (`"no_existe"`).
- No se tocan: las prendas de los packs (MakeHuman, base…), las pruebas que hablan de camisetas de packs
  (`probar_packs`, `probar_piezas`, `probar_tela_oscura`, `probar_exportar_juego`), ni el botón «Equipar» del Taller.

## 3. Prueba

Pasan `probar_ventana`, `probar_generador_espada`, `probar_biblioteca_asset`, `probar_receta_asset`,
`probar_autoguardado_taller`, `probar_equipar_taller` y la autoprueba. `grep -rni camiseta godot/app/taller_assets
godot/addons/creador/taller_assets` no da nada. Control negativo: volver a poner «Camiseta» en `MODES` → la prueba de
`probar_ventana` que cuenta los modos da FALLO.
