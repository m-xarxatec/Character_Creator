# F58 — La prueba de proyecto vacío ve los errores del hijo

> Ficha del 2026-12-07 (nivel: simple). Es un REFUERZO: el fallo descrito en el listado («TODO BIEN» con un script que no compila, visto en F52) **no se reproduce**.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que un error de compilación o de carga en el Godot hijo cuente como FALLO aunque los datos del hijo parezcan bien.
**Hecho cuando:** la prueba exige señal positiva del hijo y los tres controles negativos fallan.

## 2. Archivos

- Tocado: `pruebas/godot/probar_pelo_proyecto_vacio.gd` (única prueba que lanza un Godot hijo con `OS.execute`; comprobado con grep). Documentos: listado, `PLAN.md`.
- No se tocan: `godot/`, límites.

## 3. Qué se comprobó antes

Error de sintaxis a propósito en `MOUNT` (`hair_scene.gd`): ya salía «15 FALLOS» (el simulador no se monta). El hueco real era otro: un hijo que falla sin dejar «SCRIPT ERROR» al inicio de línea y con datos buenos pasaba.

## 4. Diseño

1. El hijo imprime «HIJO: TERMINADO» solo si llega al final y sale con `quit(0)`.
2. `_run_child` guarda el código de salida de `OS.execute`, si vio la línea final y cuántas líneas contienen «Parse Error», «Failed to load» o «SCRIPT ERROR» (en cualquier posición).
3. `_judge_child` (los seis hijos): terminó, salida 0 y 0 líneas de error.

## 5. Pruebas

Normal: TODO BIEN. Controles negativos: (1) sin el `print` final: 6 FALLOS; (2) `quit(3)`: 6 FALLOS; (3) error de sintaxis en MOUNT: FALLOS. Deshechos a mano y TODO BIEN.
