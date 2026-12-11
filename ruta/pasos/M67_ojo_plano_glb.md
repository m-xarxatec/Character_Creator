# M67 — Ojo plano también en el `.glb`

> Ficha del 2026-12-11 (nivel: medio). Escrita tras leer `blender/cara_anime.py` (`eye_data`, `lid_delta`),
> `eye_mesh.gd` (`_eye_mesh`, `_flat`), `probar_forma_ojo.py` y la ficha F35.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que el blanco del ojo (la membrana) no sea un cuenco, para que el iris pintado en el `.glb` no se curve
hacia dentro en ¾ (F35 lo quitó solo en el editor, con el shader).
**Hecho cuando:** la curva ¾ del `.glb` (la medida de F35 sin profundidad ni `iris_flat`) baja, la piel y el cuerpo no
cambian, y el blanco no asoma por delante de los párpados al parpadear ni en las expresiones.

## 2. Archivos

- Tocado: `blender/cara_anime.py` (`eye_data`: la `elevacion`).
- Datos: `godot/datos/humana/ojos.json` (regenerado; mismo formato) y su `sha256` en `manifiesto.json`.
- Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: `cuerpo.glb`, la malla, los huesos, las formas, `eye_mesh.gd`, los shaders.

## 3. Causa

La `elevacion` sube la bolsa a la membrana armónica del lazo (la media de vecinos con el lazo fijo). El lazo va más
adelantado arriba y abajo que en el centro (~1 mm): la membrana queda cóncava en vertical, y el iris (UV = X, Y) también.

## 4. Arreglo

Membrana **reglada**: en cada columna x, recta entre el arco de abajo y el de arriba (`z = z_abajo + h·(z_arriba − z_abajo)`,
con `h` la `altura` que ya calcula `eye_data`). Toca el lazo en todo su borde (sin escalón) y cada línea vertical del iris
es recta. Se calcula en el ojo izquierdo y se refleja (como antes). Fuera de los arcos, la armónica de antes.

## 5. Medidas y pruebas

- Curva ¾ del `.glb`: `probar_ojo_tres_cuartos.gd` con `DEPTH_VALUES` `iris_depth` = 0 e `iris_flat` = 0 (cambio temporal),
  antes y después.
- Cuánto se aplana: separación de la membrana a su plano por el lazo; `elevacion` mínima ≥ 0 (delante de la bolsa).
- Blanco delante de los párpados: rayo hacia atrás desde cada vértice del blanco contra la piel (sin la bolsa), en
  parpadeo y expresiones; antes y después (script de medida en el scratchpad).
- `probar_forma_ojo.py`, `probar_expresiones_m5.py`, `probar_base_ojo.gd`, `probar_ojo_tres_cuartos.gd`, `probar_linea_ojo.gd`,
  `probar_ojo_exportado.gd`. Control negativo: volver a la `elevacion` armónica → la curva ¾ del `.glb` vuelve.

## 6. Resultado

**Hecho** (2026-12-11; opción (a) aprobada por el usuario). `probar_iris` fallaba por 1 píxel: no por el borde, sino
porque dentro del brillo el color igualaba al blanco por 2/255. Aprobado: la prueba mide el iris sin brillos
(`shine_count` = 0); control: brillo fuera del iris → 2 FALLOS; 2 tiradas en verde. Primero se paró porque el blanco parecía asomar por el
párpado cerrado: era un error del script de medida (no sumaba la corrección `expr_blinkLeft*cuenca_plana`, F81). Medido
bien, el blanco no asoma en ningún caso, ni antes ni ahora: `LID_PUSH` no se cambia y `cuerpo.glb` tampoco.

| Medida | Antes | Ahora |
| --- | --- | --- |
| Curva ¾ como en el `.glb` (mirada al frente), neutro / peor (Ojos › Tamaño 0) | 18,47 / 28,34 % | 0,62 / 3,88 % |
| Curva ¾ en el editor, peor | 8,69 % | 3,39 % |
| Frente, peor | 3,92 % | 3,68 % |
| Centro del blanco frente al plano del lazo | −0,5 mm (cuenco) | +0,9 mm (plano; `elevacion` máx. 2,59 → 4,03 mm) |
| Blanco delante de la piel (parpadeo 0,25–1, con los 10 extremos de Ojos, 4 emociones) | 0 | 0 |
| Holgura mínima del blanco tapado por el párpado | 2,10 mm | 1,55 mm (parpadeo 0,5 + Alto bajado) |

Datos: solo `ojos.json` (y su `sha256` en el manifiesto); regenerado con `eye_data` sobre el `cuerpo.glb` de siempre.
`probar_forma_ojo.py`: referencia «claves de antes» actualizada (aprobado). `probar_ojo_tres_cuartos.gd`: comprobación
nueva como en el `.glb` (PROVISIONAL 0,7 / 3,9 %). Control negativo: `elevacion` armónica en `eye_data` y `ojos.json`
regenerado → 18,47 y 28,34 %, 2 FALLOS.
