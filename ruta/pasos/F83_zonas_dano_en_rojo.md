# F83 — `probar_zonas_dano` en rojo

Nivel: simple.

## Causa
`quitadas.glb` solo se escribía si no existía (`if not file_exists`), así que quedaba la de un día anterior (`salida/zonas_dano/`, ignorada por git). Cualquier cambio posterior en el exportador (M38b–M42, F81) la dejaba distinta de `sin.glb`. No es un fallo del código: apagada y encendida-sin-zonas son iguales.

## Arreglo
Al empezar la prueba se borra `quitadas.glb` para regenerarla cada vez. La comprobación «igual byte a byte» y los límites no cambian.

## Archivos
`pruebas/godot/probar_zonas_dano.gd`.

## Prueba
En verde; control negativo: que `_export` con damage=false añada un nodo (apagada ya no igual) y salte.
