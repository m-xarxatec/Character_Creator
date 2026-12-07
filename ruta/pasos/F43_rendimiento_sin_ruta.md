# F43 — Prueba de rendimiento sin ruta a mano

> Ficha del 2026-12-07 (nivel: simple). Solo toca `pruebas/godot/probar_rendimiento.gd`. No cambia ningún límite.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** `probar_rendimiento.gd` pide hoy la ruta del `.glb` y falla si falta. Que use por defecto `godot/datos/humana/cuerpo.glb`.
**Hecho cuando:** sin argumento encuentra el `.glb`; con argumento, igual que antes; con un defecto equivocado da un error claro.

## 2. Archivos

- `pruebas/godot/probar_rendimiento.gd`.

## 3. Diseño

- `glb_path()`: sin argumentos usa `DEFAULT_GLB` (relativo a la raíz del repositorio, resuelto como ya hace B0.3); con argumento, igual.
- Cabecera: línea «Uso:» con el argumento opcional y «Paso F43».

## 4. Pruebas

Sin argumento y con el de siempre (`--headless`: lo que salga sin ventana se anota tal cual). Control negativo: defecto equivocado -> «ERROR: no se pudo abrir el .glb», sin fallo de índice; se deshace a mano.
