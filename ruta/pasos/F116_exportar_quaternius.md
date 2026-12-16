# F116 — Exportación completa de `exportar_quaternius.py`

> Ficha del 2026-12-16 (nivel: medio). Fila F116 del listado. Hace falta para sacar peinados nuevos (M65) con el
> mismo método. Diseño del coordinador.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que `exportar_quaternius.py` (sin `--texturas`) y `exportar_mhclo.py` vuelvan a funcionar con el
`cuerpo.glb` de hoy, con cada forma con su desplazamiento de piel de verdad.
**Hecho cuando:**
1. El exportador termina con `RESULTADO: TODO BIEN` hacia una carpeta temporal, con sus medidas en sus límites.
2. Todas las formas, en la piel, son las de `cuerpo.glb`; cada `.glb` lleva las formas que lo mueven, en su orden.
3. `godot/packs/quaternius/` no se regenera (decisión aparte del usuario).

## 2. Nivel de modelo

**Medio.**

## 3. Archivos

- Tocados: `blender/exportar_helpers.py` (`skin_shapes`), `blender/exportar_quaternius.py` y
  `blender/exportar_mhclo.py` (llamada y cabecera).
- Prueba nueva: `pruebas/fase_re/probar_exportar_quaternius_completo.py`. Documentos: listado y `PLAN.md`.
- No se tocan: `cara_anime.py`, `expresiones.py`, `exportar_datos.py`, los packs ni límites de pruebas viejas.

## 4. Diseño (una frase cada decisión)

1. **Causa:** `full_deltas` busca cada forma de `cuerpo.glb` en las medidas de MakeHuman o en `skin_shapes` (cara y
   propias); las que `export_species` añade después (`cuenca_plana*<forma>`, F62; `expr_*` y sus correcciones, M5/F81)
   no estaban en ninguno → `KeyError`.
2. **Arreglo:** `skin_shapes(rows, bodies, measured)` hace lo mismo que `export_species` sobre la piel: `EyeFit`,
   `fix_eye_shapes`, cara, propias, `socket_fixes` y `expresiones.expression_shapes`, llamando a sus funciones.
3. **Formas de ojo:** `fix_eye_shapes` se escribe también en la piel de `measured` (antes el pelo usaba las de MPFB sin
   corregir); los helpers no cambian.
4. **Sin ceros:** ninguna forma se rellena con ceros; todas salen de donde salen en el cuerpo.
5. `exportar_helpers.py` usa la misma función: por lectura, también fallaba (`ValueError`); no se ha ejecutado.

## 5. Prueba

`probar_exportar_quaternius_completo.py` (unos 8 min): exporta a una carpeta temporal; compara todas las formas, en
la piel, con las de `cuerpo.glb` (vértices por posición, hasta 0,01 mm, `# PROVISIONAL`); con el ligado de cada
peinado y las formas leídas de `cuerpo.glb`, cada `.glb` lleva las que lo mueven (margen ×2 sobre `MIN_DELTA`).
Resultado: `RESULTADO: TODO BIEN`; mayor diferencia con `cuerpo.glb` 0,0001 mm. Formas: buns 37 → 72, long 50 → 119,
rapados 34 → 45, raya 28 → 39; mismos vértices.
Rotura (comprobada): `skin_shapes` de antes → `KeyError`; sin corregir las de ojo → 5,2 mm de diferencia y faltan
`eye_tall_incr`… en 2 peinados.

## 6. Trampas

- Los peinados nuevos ganan formas que el pack de hoy no tiene (orejas, ojos, `expr_*`, `cuenca_plana*`): los
  vértices de pelo ligados a la oreja o al párpado se mueven con ellos (hasta 20 mm con `ear_height`).
- `cuenca_plana` cambió desde RE.1b (hasta 7,8 mm en `hair_long`): regenerar el pack lo pone al día.

## 7. Juicio visual

No (no se regenera ningún pack).

## Estado

Hecho el 2026-12-16.
