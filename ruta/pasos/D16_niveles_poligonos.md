# D16 — Niveles de polígonos al exportar

> Ficha del 2026-12-17 (nivel: fuerte; toca la exportación). Fila D16 del listado. Escrita tras leer
> `glb_exporter.gd` (`finish`, `write_prepare`), `game_merge.gd` (cabecera), `body_view.gd` (`start_export`),
> `body_actions.gd` (casillas del diálogo de exportar) y `ruta/RENDIMIENTO.md` §2.2 y O8. Rama `trabajo-b`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** en el diálogo de exportar, una lista «Polígonos» con **Completo** (por defecto), **Medio**, **Ligero** y
**Low-poly**: el `.glb` sale con menos triángulos, sin perder huesos, pesos, colores ni expresiones.
**Hecho cuando:**
1. Con Medio, Ligero y Low-poly el `.glb` tiene unos 50 %, 25 % y 10 % de los triángulos (§4, decisión 3) de cada
   malla reducida, ±5 puntos; si el simplificador no llega, se exporta lo que logre y el aviso lo dice.
2. Sigue cumpliendo las reglas del personaje exportado: 56 huesos, 4 anclajes, pesos (máx. 4, suman 1), color
   `garment` y boca oscura, formas VRM presentes y a 0.
3. Con Completo, el `.glb` sale igual byte a byte que antes.
4. Funciona junto con «Optimizado para juego» (M40), «Borrar la piel tapada» (M14) y «Para Blender» (F41).
5. Se mide: triángulos y tamaño del `.glb` en cada nivel, y el tiempo extra de exportar.

## 2. Qué hay hoy (leído el 2026-12-17)

- El cuerpo tiene 26.756 triángulos: cumple el presupuesto de PC (40.000) y no el de móvil (15.000; RENDIMIENTO §2.2).
- RENDIMIENTO O8 dejó tres caminos: A) los LOD automáticos del importador de Godot (ya existen, no reducen el archivo
  ni valen en otros motores); B) reducir en el programa antes de exportar; C) una segunda malla base ligera de Blender.
- **Medido hoy:** `ImporterMesh.generate_lods()` funciona en el binario de Godot 4.7.2 fuera del editor (`-s`, sin
  ventana): una esfera de 16.640 triángulos da 11 niveles, cada uno la mitad del anterior. Solo cambia la lista de
  triángulos: los vértices (posición, normal, pesos, color, UV, formas) son los mismos. En las **plantillas de
  exportación** (el programa ya empaquetado) **NO VERIFICADO**: el simplificador viene del módulo `meshoptimizer`.
- Las casillas del diálogo están en `body_actions.gd` (`add_option`), y las opciones viajan en el `job` hasta
  `GlbExporter.finish` (así lo hace M40 con `job["game"]`).

## 3. Contexto mínimo

`godot/addons/creador/glb_exporter.gd` (`finish`, ~420); `godot/addons/creador/mesh_baker.gd` (`with_morphs`);
`godot/app/body_view.gd` (`start_export`, ~423); `godot/app/body_actions.gd` (opciones ~36 y ~583, `_on_file_selected`
~470); `pruebas/godot/probar_exportar_juego.gd` (modelo de prueba de exportación).

## 4. Decisiones del usuario

| # | Pregunta | Opciones | Recomendación |
| --- | --- | --- | --- |
| 1 | Cómo se reduce | a) En el programa, con el simplificador de Godot (camino B) · b) Mallas base ligeras hechas en Blender (camino C) | **a**: sale con cualquier personaje y cualquier pieza, sin Blender; b da más calidad pero pide otra base por nivel y juicio visual |
| 2 | Qué se reduce | a) Cuerpo, ropa y pelo; ojos, piercings y piezas rígidas no (ya son pequeños) · b) Solo el cuerpo · c) Todo | **a**: es donde están los triángulos; reducir un ojo o un aro los rompe sin ahorrar casi nada |
| 3 | Cuánto | a) Por porcentaje: Medio 50 %, Ligero 25 %, Low-poly 10 % · b) Por triángulos totales: 15.000, 8.000 y 3.000 | **a**: los niveles del simplificador van a mitades y es fácil de explicar; b se puede añadir luego |

## 5. Diseño (con 1a, 2a, 3a)

Archivos: nuevo `godot/addons/creador/poly_levels.gd` (núcleo, sin interfaz); tocados `glb_exporter.gd`,
`godot/app/body_view.gd`, `godot/app/body_actions.gd`; prueba nueva `pruebas/godot/probar_niveles_poligonos.gd`.
Documentos: listado, `PLAN.md`, `revision-visual.md`.

1. **`PolyLevels.reduce(character, ratio) -> Dictionary`**: para cada malla del esqueleto que se reduce (2a), cada
   superficie pasa por un `ImporterMesh` con `generate_lods`; se elige el nivel con el número de triángulos más cercano
   a `ratio`; se quitan los vértices que ya no usa ningún triángulo y se renumeran (también en cada forma). Los
   atributos de cada vértice no cambian: pesos, color `garment`, boca oscura, normales del estilo y UV siguen exactos.
   Devuelve triángulos antes y después, para el aviso.
2. **Cuándo:** al final de `GlbExporter.finish`, **antes** de `GameMerge.apply` (M40 junta mallas ya reducidas y su
   atlas no cambia). Con `ratio` 1 no corre nada (Completo igual byte a byte).
3. **Qué no se reduce:** los ojos (`job["eyes"]`), piercings, piezas rígidas y las mallas con menos de 500 triángulos.
4. **Interfaz:** `file_dialog.add_option("Polígonos", ["Completo", "Medio", "Ligero", "Low-poly"], 0)`;
   `start_export(…, ratio)` lo pone en `job["poly_ratio"]`. El aviso de fin de exportación añade «N triángulos».
5. El `.tres` y la `.tscn` no cambian (el material es el mismo).

## 6. Prueba

`probar_niveles_poligonos.gd` (sin ventana): exporta el personaje de serie con ropa y peinado en los 4 niveles.
Comprueba: triángulos dentro de ±5 puntos del objetivo por malla reducida; ojos y piezas rígidas intactos; 56 huesos y
4 anclajes; pesos (máx. 4, suman 1); color `garment` presente; formas VRM con el mismo nombre y a 0; Completo igual byte
a byte que el `.glb` sin la opción; Low-poly junto con «Optimizado para juego» da 1 malla. Imprime triángulos, tamaño y
tiempo de cada nivel (`# PROVISIONAL` el tiempo, hasta que lo apruebes). Control negativo: sin renumerar las formas →
la comprobación de formas falla. Además: `probar_exportar`, `probar_exportar_juego` y `probar_glb_igual`.

## 7. Trampas

- El simplificador no conoce las formas: con Low-poly, las expresiones de la boca y los ojos pueden verse peor.
- Las costuras (UV, color de la prenda): el simplificador las respeta por posición; el borde de la prenda puede salir
  más dentado en Low-poly.
- Varias superficies (M61b, zonas): cada una por separado; su borde común podría abrirse: comprobar que no haya grietas.
- Si en las plantillas de exportación `generate_lods` no reduce nada, la opción se apaga y se dice (no se inventa
  otro simplificador sin ficha).

## 8. Juicio visual

En `revision-visual.md`: exportar en los 4 niveles y abrir los `.glb` (cara de cerca, borde de la prenda, expresiones).

## 9. Si te atascas

- Un nivel no llega a su porcentaje → exportar el más cercano y decirlo en el aviso y en `PLAN.md`.
- Grietas entre superficies → reducir la malla entera de una vez (una superficie temporal) y repartir después.

## Estado

Ficha aprobada el 2026-12-17 (1a, 2a, 3a). Hecha el 2026-12-17 (falta revisión visual). Low-poly sale al 12,5 % (dentro de ±5 puntos).
Añadido el 2026-12-17 (pedido del usuario, sin ficha aparte): vista previa de la calidad en el Estudio (Foto › «Polígonos»).
