# M64 — Código de personaje más corto

> Ficha del 2026-12-11 (nivel: medio). **Parada antes de tocar código:** cambia el formato del código (GM1 → GM2);
> el responsable elige la opción (§4). Solo medidas; ningún archivo de código tocado.

## 1. Objetivo y «Hecho cuando»

Un código `GM2:` mucho más corto que el actual (~1700-2100 caracteres). Al leerlo devuelve el personaje idéntico (o con
un error medido). Los códigos `GM1:` siguen leyéndose. Sin dependencias nuevas. Después, revisar los límites
provisionales de F8 (`LENGTH_LIMIT` 4000 en `probar_codigo_personaje.gd`, `MAX_CODE`, `MAX_RAW`).

## 2. Cómo es hoy (`godot/addons/creador/character_code.gd`, `VERSION` 1)

`GM1:` + base64 URL de DEFLATE del texto de `ProjectFile.to_text` (JSON con tabuladores, claves ordenadas, 6 decimales) del
primer personaje, sin miniatura, escena, pose ni posición. Lo usan `godot/app/body_actions.gd` (`character_code`,
`paste_code`) y la prueba `pruebas/godot/probar_codigo_personaje.gd`. La mayor parte son **valores que no se
han cambiado**: ~4 KB de `preset` (colores, ojos izq./der., piel, acabado, 86 deslizadores a 0).

## 3. Medidas (caracteres del código; 4 personajes reales sacados con `body_actions.character_code`)

Los números de A son del motor (neutro 1719, ejemplo 1936, azar-medio 2138, azar-total 2127). B-D son estimados con
zlib nivel 9 (da ~15 % más que el motor en A), así que son cotas altas.

| Personaje | A actual | B JSON compacto | C = B + 3 decimales | D = C + solo lo cambiado | E = D + sha256 corto |
| --- | --- | --- | --- | --- | --- |
| Neutro, sin piezas | 1719 | ~1810 | ~1810 | **~6** | ~6 |
| 3 deslizadores + 1 pieza con color | 1936 | ~1990 | ~1990 | **~300** | ~240 |
| 49 de 86 deslizadores + 1 pieza | 2138 | ~2180 | ~2140 | **~750** | ~700 |
| 86 deslizadores al azar + 2 piezas | 2127 | ~2175 | ~2130 | **~980** | ~930 |

- Quitar tabuladores y 3 decimales (B, C) casi no ayuda: DEFLATE ya lo absorbía.
- Lo que gana de verdad es D: **omitir lo que vale igual que el personaje por defecto** (3 a 7 veces más corto).
- Un formato binario (cada deslizador = 2 bytes por tabla fija, piezas sin sha) daría ~400 caracteres en el peor caso,
  pero rompe la regla «no hay lista de campos» de F8: cada campo nuevo exige tocar el compresor. No lo recomiendo.
- Comprimir con «lo que ya trae Godot» es lo que ya se hace (DEFLATE; Godot no admite diccionario previo).

## 4. Recomendación (opción D, con matices)

1. **`GM2:` = diferencia contra un personaje por defecto fijo**, números a 3 decimales (error máx. 0,0005 en
   deslizadores y colores: invisible; el límite se medirá en la prueba), JSON compacto, DEFLATE, base64 URL.
2. El «por defecto» se congela dentro de GM2 (no se lee de `Preset` hoy): si mañana cambian los valores por defecto del
   programa, los códigos GM2 ya compartidos no cambian de significado. Al subir a GM3 se guarda la tabla antigua.
3. Genérico como hoy: la diferencia se calcula recorriendo el diccionario, sin lista de campos. `decode` recompone el
   proyecto completo y lo pasa por `ProjectFile.from_text`, así que las migraciones siguen funcionando.
4. `decode` acepta `GM1` (camino actual intacto) y `GM2`; `encode` saca `GM2`.
5. Opcional (E): acortar el `sha256` de las piezas a 12 hex (-60 caracteres por pieza); lo desaconsejo: la comprobación
   de la pieza se debilita y se gana poco.
6. Prueba nueva: ida y vuelta GM2 con 4 personajes (diferencia ≤ 0,0005), GM1 antiguo (guardar uno como dato, como
   `proyecto_v1.gmolde`) sigue leyéndose, y control negativo (cambiar el «por defecto» congelado debe hacer saltar).
7. Límites a revisar al cerrar (con propuesta y medida real): `LENGTH_LIMIT` 4000 → ~1500 (peor caso medido ~1000);
   `MAX_CODE` y `MAX_RAW` no hace falta tocarlos.

## 5. Riesgos

- Si el por defecto congelado se copia mal, el personaje sale distinto: la prueba compara contra GM1.
- Un código GM2 no se lee en versiones antiguas del programa (mensaje actual: «versión más nueva»).

## 6. Decisión del responsable (2026-12-11) y resultado de M64a (listo)

Elegido: `GM2:` = solo lo que cambia respecto al personaje por defecto (congelado en `character_default.gd`), números a
3 decimales (error máx. 0,0005), **sin** acortar el sha256 de las piezas, sin binario. `decode` sigue leyendo `GM1`.
El archivo para compartir es el `.gmolde` (no hay M64b). Medido en la prueba (peor caso 86 deslizadores + 2 piezas):
neutro 18, 3 deslizadores + pieza 315, 49 + pieza 771, todos + 2 piezas 1090 caracteres. Propuesta: `LENGTH_LIMIT` 4000 → 1500
(sin tocar; lo decide el responsable). `MAX_CODE` y `MAX_RAW` sin cambios.
