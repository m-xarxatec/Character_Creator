# D8 — Contorno en el borde de la ropa pegada

> Ficha del 2026-12-16 (nivel: fuerte). Rama `trabajo-b`. Listado: «Hoy sale dentado o se cuela el color de la piel».

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que la línea del borde de la ropa pegada a la piel salga entera y del color de la prenda, en anime y en
clásico, con la prenda base pintada y con las prendas ceñidas (piezas aparte).
**Hecho cuando:** `probar_contorno_ropa_pegada` da TODO BIEN y las pruebas del contorno y del material siguen en verde.

## 2. Diagnóstico (capturas solo de diagnóstico, fuera del repositorio)

1. **Prenda base, anime:** en la silueta, donde la prenda corta, la línea mezcla piel y prenda (morado parduzco junto a
   la prenda azul). Causa: `outline.gdshader` usa `min(COLOR.r, COLOR.a)` sin corte; el relleno usa `step(0,5, …)`, y el
   degradado del borde (FEATHER, B0.4) tiñe la línea varios píxeles. Medida: 507 píxeles → 4 con el corte.
2. **Prenda ceñida (leotardo, top sobre malla):** la línea del dobladillo sale a trozos, con la piel colándose entre los
   trozos. Causa: la pieza se adelanta `depth_pull` (AB.6), pero su contorno no; las caras interiores del borde quedan
   a la misma profundidad que la piel (o que la prenda de debajo) y pelean. Medida: «borde sin línea» 1531 → 298 px.
3. **Queda (no se arregla aquí):** algún píxel suelto de la línea del cuerpo, color piel, en la silueta del leotardo
   (17 px en 4 tomas, igual antes y después). Las caras de atrás que dibujan la línea junto a la silueta están 1–2 cm
   detrás de ella; taparlo pide adelantar la línea de la pieza 2 cm o más, y entonces pinta sobre brazos y manos que la
   tocan. Las prendas con máscara de piel (`oculta`, p. ej. la malla) no lo tienen: la máscara quita esa línea.

## 3. Archivos

- `godot/addons/creador/outline.gdshader`: `depth_pull` y el corte `step` de `garment`.
- `godot/addons/creador/body_material.gd`: `OUTLINE_DEFAULTS` y `OUTLINE_SYNC` con `depth_pull`; `set_depth_pull()`;
  `apply()` no pisa con null lo que no está en los valores del estilo.
- `godot/app/body_view.gd` (`set_piece`): la capa de la pieza con `BodyMaterial.set_depth_pull`.
- `pruebas/godot/probar_contorno_ropa_pegada.gd` (nueva); `pruebas/godot/probar_textura_pieza.gd` (lo que espera del
  contorno de una pieza: ahora lleva el `depth_pull` de la pieza).

## 4. Diseño

1. El contorno se adelanta lo mismo que su pieza: `view.xyz -= normalize(view.xyz) * depth_pull`, como `PULL_CODE`.
   El cuerpo lo deja a 0: igual que antes.
2. `depth_pull` está en `OUTLINE_SYNC`: `set_depth_pull` (y el cambio de estilo, que lo guarda) lo ponen en el material,
   sus pasadas y el contorno.
3. La prenda base corta con `step(0.5, …)` en la línea, como en el relleno de `toon.gdshader` y `toon_soft.gdshader`.
4. El `.tres` del juego copia todos los parámetros de cada pieza (`ExportScene._standalone`): ya lleva el adelanto. El
   del cuerpo (`BodyMaterial.standalone`) no lo necesita (0).

**Decisión para el usuario:** con el adelanto, el dobladillo de las prendas con borde grueso (leotardo, top) gana una
línea entera donde antes salía a trozos o no salía. Se eligió la línea entera (lo más simple: la línea va con su pieza);
la otra opción sería quitar la línea del dobladillo, que pide otro mecanismo.

## 5. Prueba (`pruebas/godot/probar_contorno_ropa_pegada.gd`, con ventana)

Vista del editor, 4 tomas (torso de lado, cadera, brazo, cuerpo), piel clara y prenda azul.
1. Prenda base, anime: «piel en la línea» ≤ 10 px (medido 1–4; sin el corte, 507). `# PROVISIONAL`
2. Leotardo, anime y clásico: el `depth_pull` del contorno = el de la pieza (al ponerla y tras cambiar de estilo).
3. Leotardo: «borde sin línea» ≤ 0,5 × el mismo con el contorno sin adelantar (medido 0,19 y 0,23). `# PROVISIONAL`
4. Leotardo, anime: «piel en la línea» solo MEDIDA (el resto del §2.3).
Que detecta el fallo: sin el `step` → falla 1; sin la línea del adelanto → falla 3; sin `set_depth_pull` en `set_piece`
→ falla 2.

## 6. Juicio visual

En el editor, estilo anime y clásico: prenda base de lado (la línea junto a la prenda, del color de la prenda); leotardo
(pack «Leotardos (pruebas)») y top sobre la malla: el borde de las perneras, la sisa y el escote, de cerca y de lejos.

## Estado

Hecho el 2026-12-16; pendiente del juicio visual y de confirmar la decisión del §4.
