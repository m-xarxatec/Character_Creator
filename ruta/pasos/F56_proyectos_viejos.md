# F56 — Proyectos viejos con `mid_shade`

> Ficha del 2026-12-07 (nivel: simple). Pedido: que `pruebas/godot/datos/proyecto_v1.gmolde` vuelva a abrirse (visto en F39).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que un proyecto antiguo con `mid_shade` y `shadow_shade` en el acabado abra.
**Hecho cuando:** el preset de `proyecto_v1.gmolde` abre con valores sanos; una clave inventada en «acabado» sigue dando error; lo actual no cambia.

## 2. Archivos

- Tocados: `godot/addons/creador/preset.gd`, `pruebas/godot/probar_proyecto.gd`. Documentos: listado, `PLAN.md`.
- No se tocan: formato guardado, versiones, shaders, exportador, malla, huesos, presets de serie, `probar_ejemplos` (sigue guardando un proyecto actual: no hace falta cambiarlo).

## 3. Causa

El paso 3.10c (commit fe21796) calculó la sombra del color base y quitó `mid_shade`/`shadow_shade` de `BodyMaterial.FINISH`, pero el preset siguió en versión 2 y `_load_finish` los rechaza como desconocidos. `project_file.gd` no valida el preset (solo exige objeto con `version` y `especie`): por eso `probar_proyecto` no lo veía; falla al abrir con `Preset.from_dict`. Revisadas «piel», «colores» y valores del archivo v1: solo fallaba el acabado.

## 4. Arreglo

Mecanismo de versiones: `Preset._migrate` solo migra de versión 1 y 2 a 3 y exige `acabado` sin tocar sus claves; subir la versión no haría falta y rompería lo guardado. Se añade `RETIRED_FINISH_KEYS` (con su motivo) que `_load_finish` ignora; el resto de claves desconocidas se rechaza igual.

## 5. Pruebas

`probar_proyecto` (nuevo `_check_fixed_preset`): v1 abre, acabado sin claves retiradas con sus valores, «foo» da error. Control negativo: lista vacía → FALLO «acabado desconocido 'mid_shade'». También `probar_ejemplos`, `probar_autoguardado`, `probar_presets`.
