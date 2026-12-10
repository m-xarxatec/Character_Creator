# F95 — `probar_reservas_revisor` en rojo

Nivel: simple (investigación; sin cambiar código ni límites).

**Qué:** fallan «tamaño del .glb dentro del límite» y «penetración mano–muslo con límites <= límite».

**Archivos:** ninguno del código. Solo esta ficha, el listado y `PLAN.md`.

**Diseño:** medir los valores reales; repetir la prueba sobre el commit de F34 (`ad26a4a`, en una copia fuera del repositorio con sus datos LFS) para ver si da la medida de entonces; quitar deslizadores uno a uno del caso «todo a 1» para dar con la causa. Si la causa es un cambio aprobado, los límites no se tocan: decide el usuario.

**Resultado:** las dos subidas vienen de cambios aprobados; el código está bien.
- `.glb`: 1 730 896 bytes (límite 1 540 000; F34 = 1 534 064). +196 832 = 191 478 de las 11 expresiones VRM como formas (sparse, solo posición) + 5 348 de JSON. En F34 los datos no tenían `expr_*` (0 de 326 formas); entran con M5 (D69, commit `4d7ff22`). Lo demás del `.glb` es idéntico byte a byte en tamaño.
- Penetración: 72,0 mm con límites (límite 70,5); sin límites 102,0 (límite 102,7, pasa). Solo en «todo a 1», pose T. Quitando `thumb_size` (M30, pulgar ×1,2) vuelve a 70,5 / 102,7 exactos; quitando los de Pies (M30b) no cambia.

**Hecho (aprobado 2026-12-10):** `GLB_MAX_BYTES` 1730896 y `PEN_LIMITS_ON_MM` 72,0 (`# PROVISIONAL`); la prueba da TODO BIEN.
