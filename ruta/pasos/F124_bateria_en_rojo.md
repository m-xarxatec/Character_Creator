# F124 — Batería: las pruebas en rojo de antes

> Ficha del 2026-12-16 (nivel: simple). Rama `trabajo-b`. Arreglos cortos, uno tras otro, sin romper otras pruebas.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que pasen las 12 pruebas que ya fallaban antes de F121, y que `probar_fisica_faldas` no se quede sin memoria.
**Hecho cuando:** cada una da TODO BIEN y las que tocan lo mismo siguen igual.

## 2. Causa y arreglo de cada una

| Prueba | Causa | Arreglo |
| --- | --- | --- |
| `probar_fisica_faldas` | Sin memoria con 4 GB virtuales (pico de 3 GB reales) | `bateria.sh`: lista `MUCHA_MEMORIA` (8 GB); su Uso, igual |
| `probar_codigo_personaje` | Daba por hecho que `GM2_JSON` trae todos los deslizadores (faltan los de D14) | La prueba toma el neutro del CSV de los que faltan. `GM2_JSON` no se toca (es la base del formato) |
| `probar_quitar_piezas` | Anterior a M59: releer el `.gmolde` vuelve a copiar la pieza propia borrada | Guarda desde el proyecto en memoria (como el programa); al reabrir, la propia vuelve del archivo; compara por JSON |
| `probar_ajuste_piezas` | Las piezas con cadenas rehacen la malla al deshacer (otro objeto, mismo contenido) | Compara vértices y formas |
| `probar_mapa_zonas_programa` | El hash del proyecto entero cambia con cada deslizador nuevo | Hash solo de la entrada del casco (7 zonas, sin mapa), referencia nueva |
| `probar_linea_ojo` | El bloque común de `toon_soft` creció (D17a, D23b) | `eye_line.gdshader`: bloque copiado, `smooth_light` a 0 y su `face_lit` que no cambia nada (como `eye_layers`) |
| `probar_fila` | 73 ayudas esperadas; hay 77 (las 4 de D14) | 77 |
| `probar_piercings_panel` | D19 puso «Dibujo» entre «Tatuajes» y «Piercings» | Espera ese orden |
| `probar_inventario_b` | Controles nuevos (D14, D17a, D20a, D23b, relieve) | Inventario guardado de nuevo (`-- --guardar`) |
| `probar_luces` | La referencia SH.2 no tiene `base_tex`: el pelo de Quaternius (M63) salía liso en A y con textura en B | Sin textura de pieza en las dos columnas |
| `probar_plataforma` | Faltaba la referencia (en `pruebas/capturas/`, fuera de git) | Guardada de nuevo (`-- --guardar-referencia`) |
| `probar_manifiesto_f78` | `manifest()` no listaba `relieve.png` ni `cara_sombra.png` | `exportar_datos.py`: en `EXTRA_SKIN_FILES` |
| `probar_glb_en_blender` | La batería la lanzaba antes que las de Godot que escriben sus `.glb` | `bateria.sh`: va después de las de Godot |

## 3. Prueba

Cada una por separado, y las que tocan lo mismo: `probar_base_ojo`, `probar_iris`, `probar_cejas`, `probar_delineado_abajo`,
`probar_glb`, `probar_pecas_maquillaje` (por `eye_line`). `probar_quitar_piezas` sigue detectando su fallo (sin
`is_hidden` en `ProjectIO.build`, falla «se conserva»).
