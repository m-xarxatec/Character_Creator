# M14 — Borrar la piel tapada al exportar

> Ficha del 2026-12-08 (nivel: fuerte). Fila M14 del listado (es el «12.5» que citan AB.6 y 12.1b). Escrita tras leer
> `glb_exporter.gd`, `skin_hide.gd`, `body_material.gd` (`hide_mask`), `pack_library.gd` (campo `oculta`),
> `probar_ropa_extremos.gd` (sonda del hueco) y `body_actions.gd` (diálogo de exportar).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** un `.glb` más ligero y sin piel que asome bajo la ropa, borrando del cuerpo los triángulos tapados.
**Hecho cuando:**
1. El diálogo de exportar tiene la casilla «Borrar la piel tapada», apagada por defecto (D74, decidido por el usuario:
   para ropa fija que nunca cambie). Una pieza transparente o semitransparente nunca tapa piel.
2. Con una prenda con máscara (`base/tights`), el cuerpo tiene menos triángulos y el `.glb` pesa menos (MEDIDA).
3. Sin prenda con máscara o con la casilla apagada, el `.glb` sale **idéntico** (bytes) al de antes.
4. Cabeza y manos (cualquier peso de `KEEP_BONES`) y la piel a la vista, enteras; lo que queda (posiciones, normales,
   UV, color, huesos, pesos y expresiones) idéntico; el `.glb` sigue la tabla de `CLAUDE.md`.
5. En el rango de movimiento (`rom.json`, «desde» y «hasta») y en sentadilla/sentarse: 0 huecos (sonda de 12.1b) y la
   piel que queda no asoma más que sin M14.

## 2. Qué existe ya (reutilizar)

- Máscara de piel oculta por prenda (12.1b): PNG en `pack.json` (`oculta`), unida por `SkinHide.union` y puesta en el
  material del cuerpo (`BodyMaterial.set_hide_mask`). El shader la descarta en el editor; el `.glb` no la usaba.
- `SkinHide.hidden_vertices`: 1 por vértice cuya UV cae en A > 0,5.

## 3. Archivos

- Nuevo: `godot/addons/creador/skin_cull.gd` (núcleo, sin interfaz).
- Tocados: `skin_hide.gd` (`hidden_uvs`, sin cambiar `hidden_vertices`), `glb_exporter.gd` (parámetro `cull`),
  `godot/app/body_view.gd` (`start_export(…, cull)`), `godot/app/body_actions.gd` (casilla del diálogo).
- Prueba nueva: `pruebas/godot/probar_piel_tapada.gd` (escribe `pruebas/fase_3/salida/piel_tapada/`).
- Documentos: listado, `PLAN.md`, `revision-visual.md`, `ruta/DECISIONES.md`.
- No se tocan: máscaras ni `pack.json`, malla base, huesos, presets, formato del proyecto, shaders, `CLAUDE.md`
  (el texto nuevo se propone). El lote (F11) sigue sin borrar (`start_export` por defecto, `cull = false`).

## 4. Diseño

1. `GlbExporter.start(…, cull)`: si `cull` y el cuerpo tiene máscara, guarda su `Image` (`job["cull"]`). Sin máscara no
   hay nada que hacer: el archivo sale igual.
2. `after_bake`: `SkinCull.read(character, ojos)` lee en el hilo principal el hueso de cada bind del cuerpo, los huesos
   de `KEEP_BONES` y, de cada otra malla con piel (prendas, pelo; no los ojos), vértices, huesos y pesos.
3. `compute`, al final (después de normales del estilo, `garment` al alfa y la bolsa del ojo): `SkinCull.removable` y
   `SkinCull.apply`. Un vértice se puede borrar si (a) está bajo la máscara; (b) no tiene peso de cabeza ni manos;
   (c) toda la prenda a menos de `CLOTH_NEAR` tiene casi sus mismos pesos (Σ|Δpeso| ≤ `WEIGHT_TOL`; si no, al animar la
   tela se separa de la piel y se vería el hueco: medido en axilas, ingles y corvas); (d) no hay piel que se quede a menos
   de `MARGIN` (en reposo). Un triángulo se borra si sus 3 vértices se pueden borrar; los vértices sueltos se quitan y
   cada array por vértice (y cada expresión) se recorta igual, en el mismo orden.
4. Interfaz: opción de `FileDialog` apagada por defecto (índice 0; 1 = marcada, comprobado en Godot 4.7.2). Antes: el
   `.glb` sale como se ve en el editor; quien quiera quitar la ropa en su juego la apaga.

## 5. Prueba (`probar_piel_tapada.gd`, sin ventana)

- Sin prenda: con y sin la opción, mismos bytes. Con `base/tights`: triángulos y bytes antes/después (MEDIDA); lo que
  queda idéntico por índice; mismas expresiones (también releyendo `con.glb` con `GLTFDocument`); triángulos con
  cabeza, manos o piel a la vista: los mismos.
- Rango de movimiento sobre el personaje exportado (cuerpo entero + prenda) y poses dobladas del editor: «hueco» con la
  sonda de 12.1b (17 rayos a 30 cm, solo la tela tapa) sobre los vértices borrados; «asoma» = piel bajo la máscara que
  queda y sale por fuera de la tela, comparada con la de hoy.
- Con todo tapado y el propio cuerpo como «prenda», solo se salvan cabeza y manos (lista propia de la prueba).
- Control negativo: sin la condición (c) → «hueco»; sin `"Hand"` en `KEEP_BONES` → «con todo tapado…»; recortar
  todos los arrays con 1 por vértice → «lo que queda no cambia».
- Además: `probar_exportar`, `probar_exportar_hilo`, `probar_glb_en_blender.py` (también `-- …/cuerpo_con.glb`, solo el cuerpo: pide una malla),
  `probar_hornear_piel`, `probar_ojo_exportado`, `probar_packs` (usa `hidden_vertices`) y la autoprueba.

## 6. Medido (2026-12-08, `base/tights`, cuerpo neutro)

| `CLOTH_NEAR` / `WEIGHT_TOL` / `MARGIN` | triángulos borrados | bytes | huecos ROM | huecos sentarse |
| --- | --- | --- | --- | --- |
| sin filtro de pesos, 30 mm | 7182 | −15,9 % | 14 | 25 |
| 30 mm / 0,5 / 0 | 6143 | −12,5 % | 14 | 19 |
| 30 mm / 0,4 / 0 | 5169 | −9,8 % | 0 | 2 |
| **30 mm / 0,3 / 15 mm (elegido)** | **3761** (26 756 → 22 995) | **−6,9 %** (2 394 868 → 2 228 792) | **0** | **0** |
| 30 mm / 0,2 / 0 | 3081 | −5,7 % | 0 | 0 |

Los huecos salían en axilas, ingles y corvas: la tela de las mallas tiene otros pesos y allí se separa 7–20 cm de la
piel. «Asoma» (piel bajo la máscara que queda por fuera de la tela): peor 172 vértices en el ROM (hoy 241),
148/129 en sentadilla/sentarse (hoy 186/166). El filtro tarda ~50 ms.

## 7. Riesgos

- Con la casilla encendida, quitar la ropa en el juego deja agujeros: por eso es opcional y viene apagada.
- Transparencia: `SkinCull.see_through` (en `start` sobre las piezas del editor, por su pasada transparente, y en
  `read` sobre los materiales exportados) las saca de las prendas que tapan. Prueba: tights con transparencia 0,5 →
  no se borra nada (control negativo: `see_through` siempre false → FALLO).
- Una prenda cuyos pesos no siguen a la piel apenas borra nada (es lo seguro). Las 18 de `REMAKE` (12.1b) tienen
  huecos con cuerpos extremos en el editor; aquí solo se borra donde la tela se mueve igual que la piel.
