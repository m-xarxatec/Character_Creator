# F35 — Ojo hundido en tres cuartos

> Ficha del 2026-12-07 (nivel: fuerte). Pedido por el responsable el 2026-12-07: «arreglemos esos ojos». Escrita tras leer
> `eye_mesh.gd`, `eye_layers.gdshader`, `eye_gaze.gd`, `glb_exporter.gd` (`_bake_eye`) y `orbit_camera.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que en la vista ¾ el iris no se vea curvado hacia dentro de la cara.
**Hecho cuando:** la medida del §4 en ¾ baja y la de frente no empeora, con prueba nueva y control negativo.

## 2. Archivos

- Tocados: `godot/addons/creador/eye_mesh.gd`, `godot/addons/creador/eye_layers.gdshader` (fuera del bloque «Común»).
- Nuevo: `pruebas/godot/probar_ojo_tres_cuartos.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: `blender/`, `ojos.json`, el exportador, `eye_texture.gd`, `eye_line.gdshader`, `toon_soft.gdshader`.

## 3. Dónde se apuntó y causa

`ruta/pasos/AC.3b_ojo_en_programa.md` §5: «AC.4 aplicado (2026-11-24); para más adelante: en tres cuartos el ojo con una
leve curva hacia dentro de la cara, como si estuviera hundido».

Causa (medida): el blanco del ojo es la **membrana** del lazo (`elevacion`, `cara_anime.py`), y el lazo no es plano: arriba
y abajo va unos 1,3 mm por delante del centro. La membrana queda **cóncava en vertical** (un cuenco). El iris se pinta por
proyección frontal (UV = X, Y), así que su línea vertical sigue el cuenco: de frente no se nota (la Z no se ve), pero de
lado el centro se va hacia el fondo de la cara. Los «ojos nuevos» (OV.1: iris 1,5 mm detrás, mirada) no lo quitan: la
profundidad es la misma en todo el ojo y solo desplaza el iris entero.

## 4. Medida

**Curva ¾:** en la cámara ¾ de `orbit_camera.gd` (`VIEWS.tres_cuartos` 45°, `VIEW_PITCH` 5°, a 1 m de los ojos) se
proyecta la línea vertical del iris (por su centro, del borde de abajo a la línea de arriba, 21 puntos) tal como la dibuja
el shader (la búsqueda inversa de su `iris_layer`, con profundidad, mirada y la corrección del §5). La curva es la mayor
separación de esa línea a la cuerda entre sus extremos, con signo (+ hacia dentro de la cara), en % del ancho del iris en
la imagen (y en mm). Se toma el peor de los dos ojos. Igual de frente (yaw 0). Estados: neutro, Ojos › Tamaño 0 y 1,
Cabeza › Tamaño 0 y 1 (×0,8 y ×2,5); mirada al frente y a la cámara.

## 5. Arreglo (sin Blender)

El iris se dibuja como si estuviera en un **plano** (el de mínimos cuadrados de la membrana, por el centro del iris), por
paralaje con una profundidad por vértice:
- `EyeMesh._eye_mesh`: `UV2.y` = distancia (m, perpendicular) de cada vértice de la membrana a ese plano, 0 en el centro
  del iris (estado del cuerpo al construir, en el espacio de la malla, sin huesos); uniform `flat_normal` = normal del
  plano en el espacio del modelo. `DEPTH_VALUES` gana `iris_flat` = 1 (solo los ojos del editor, como la profundidad).
- `eye_layers.gdshader`: uniform `iris_flat` (0 de serie: el `.glb` y el horneado no cambian) y el desplazamiento
  `iris_flat · UV2.y · vista.xy / vista·flat_normal` (vista en el espacio del modelo) en la búsqueda del iris.

Límite conocido: el `.glb` no lleva paralaje (como la profundidad de OV.1): allí la curva sigue. Quitarla del todo, también
en el `.glb`, pide cambiar la membrana en `blender/cara_anime.py` y regenerar datos (con OK del responsable).

## 6. Prueba

`(ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_ojo_tres_cuartos.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')`
Límites `# PROVISIONAL` con la medida real. La prueba copia la búsqueda del shader y comprueba que el shader tiene esa
misma línea. Control negativo: `iris_flat` = 0 en `DEPTH_VALUES` → FALLO en ¾.
Además: `probar_base_ojo`, `probar_iris`, `probar_mirada`, `probar_estilo_ojo` (con ventana). `probar_glb` no se pasó: pide
una carpeta con `.glb` exportados (el `.glb` no cambia: `iris_flat` es 0 de serie y el horneado no lee `UV2.y`).

## 7. Resultado

**SEGUÍA.** Curva del peor ojo (el de atrás), mirada al frente / a la cámara:

| Estado | ¾ antes | ¾ después | Frente antes | Frente después |
| --- | --- | --- | --- | --- |
| Neutro | 13,63 / 14,46 % (0,49 mm) | 0,01 / 0,01 % | 0,26 / 0,28 % | 0,01 / 0,01 % |
| Ojos › Tamaño 0 | 20,05 / 22,70 % | 8,69 / 6,48 % | 3,83 / 4,09 % | 3,46 / 3,92 % |
| Ojos › Tamaño 1 | 10,96 / 11,01 % | 0,91 / 0,94 % | −1,23 / −1,29 % | −1,43 / −1,60 % |
| Cabeza ×0,8 y ×2,5 (peor) | 13,43–16,30 % | 0,01 % | 0,20–0,72 % | 0,01 % |

Queda curva con Ojos › Tamaño 0: no es por construir los ojos en el neutro (construidos en ese estado, 8,81 %), sino
porque la forma encoge el ojo en X, Y y el UV no (pasa igual con la profundidad de OV.1). De frente también hay 3,5 %
por eso; ya estaba antes. Límites PROVISIONAL: ¾ neutro 0,1 %, ¾ peor 8,7 %, frente peor 4,1 %. Control negativo
(`iris_flat` = 0): 14,46 y 22,70 %, 2 FALLOS.
Fallo que ya había, sin relación: `probar_iris` «los brillos caen del mismo lado» falla con y sin el arreglo
(lados −1 y +1, por `shine_follow` de OV.1).
