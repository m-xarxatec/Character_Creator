# F84 — `probar_toon_soft` en rojo

Nivel: simple.

## Causa
La comprobación «uniforms = SOFT_DEFAULTS» no sabía leer `vec4` (`paint_frame`, se tomaba como `float`) ni arrays (`vec4 paint_strokes[32]`, la expresión regular no los reconocía). Los valores del shader y de SOFT_DEFAULTS (`Vector4.ZERO`, `null` para los trazos que pone `set_skin`) son correctos y coinciden. Sin cambio de aspecto.

## Arreglo
En la prueba: la expresión regular admite `[N]` tras el nombre; los arrays se leen como `null` (sin valor); `vec4(0.0)` se lee como `Vector4`. Los `.tres`, el shader y SOFT_DEFAULTS no cambian.

## Archivos
`pruebas/godot/probar_toon_soft.gd`.

## Prueba
En verde; control negativo: cambiar `paint_frame` del shader a `vec4(1.0)` y que salte; deshacer.
