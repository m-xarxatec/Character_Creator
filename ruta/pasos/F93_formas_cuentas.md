# F93 — `probar_formas` y `probar_formas_rasgos` en rojo

Nivel: simple.

**Qué:** las dos pruebas fallan por cuentas: 460 formas en el `.glb`, 303 correcciones (esperaba 255), 76 valores (esperaba 68), 23 filas de cara (esperaba 20) y 46 formas de cara (esperaba 40).

**Archivos:** ninguno del código. Pendiente de OK: `pruebas/godot/probar_formas.gd`, `pruebas/godot/probar_formas_rasgos.gd` y regenerar `pruebas/fase_2/salida/referencia_reajuste.json`.

**Diseño:** el programa está bien; las pruebas se quedaron atrás.
- M30 y M30b (commit `7fcefab`, aprobados): +8 filas en `deslizadores.csv` (68 → 76 valores); 3 son de Orejas, zona de cara (20 → 23 filas, 40 → 46 formas).
- F81 (commit `0aa279b`, aprobado): +48 correcciones del parpadeo `expr_blink*<forma>` (255 → 303; 412 → 460 formas).
- `referencia_reajuste.json` es del 2026-12-08 (396 formas): hay que regenerarlo con Blender (`pruebas/fase_2/referencia_reajuste.py`).

**Hecho (aprobado 2026-12-10):** cuentas puestas a 303, 76, 23 y 46 en las dos pruebas; referencia regenerada con Blender; ambas TODO BIEN.
