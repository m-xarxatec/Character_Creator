# F82 — Pruebas con capturas inestables por el parpadeo

Nivel: simple.

## Causa
El parpadeo automático de M34 (`body_view.life_on`, por defecto `true`) corre en `_process` y cambia la cara entre dos capturas.
Solo `probar_delineado_abajo` lo apagaba.

## Arreglo
Tras crear la vista, `view.life_on = false  # M34: sin parpadeo` en las pruebas que crean `body_view.gd` y comparan capturas de cara.
No cambia el parpadeo del editor ni ningún límite.

## Archivos
`pruebas/godot/`: `probar_pecas_maquillaje`, `probar_maquillaje_cara`, `probar_pintura_cara`, `probar_cara_x7`, `probar_linea`,
`probar_contorno_zona`, `probar_marcas`, `probar_toon_soft`, `probar_sombra`, `probar_pelo` (`.gd`).

## Prueba
`probar_pecas_maquillaje.gd` varias veces en verde; control negativo: reactivar el parpadeo en esa prueba.
