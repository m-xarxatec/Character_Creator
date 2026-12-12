# F113 — Las UV no se descolocan al rehacer la malla

Nivel: simple. Archivos: prueba nueva `pruebas/godot/probar_uv_recorte.gd` (sin cambiar código del programa).

- Por qué: el mapa de zonas (M61b3) se lee por las UV de la pieza. Los largos (`GarmentLength`: recortar, M15, y
  alargar, M71b) y las cadenas del pelo (`HairChains`) rehacen la malla; si movieran las UV, las zonas se descolocarían.
  Hoy ninguna prenda con largos lleva mapa: se prueba con las UV.
- **Recortar** (`base/tights` manga y pernera a 0,5; `vestido_mangas` manga 0,5): cada vértice de la malla recortada
  está sobre un triángulo de la malla entera y su UV es la de ese punto del triángulo (≤ `UV_TOL`, 1e-5, PROVISIONAL);
  su color por vértice (zona de 8) es el de un vértice de ese triángulo.
- **Alargar** (`vestido_mangas_2` falda y `cargo_futurista` pernera a 2): toda UV de la malla alargada es una UV de la
  malla recortada en el corte o del final que baja (la parte nueva lleva la UV del corte, M71b §4.7): no aparece una UV
  que la prenda no tenía en esa franja. Se mira: cada UV cae dentro de un triángulo UV de la malla entera.
- **Cadenas del pelo:** un peinado con cadenas puesto en la vista conserva, vértice a vértice, las UV del `.glb`.
- Búsqueda con rejilla (no fuerza bruta). Control negativo: en `GarmentLength._add_new`, la UV del vértice nuevo sin
  interpolar (la de `a`) -> falla «recortar: UV sobre su triángulo».

## Estado

Hecho el 2026-12-12 (el usuario pidió F111, M71b y F113 seguidas). Sin fallos en el programa: recortar conserva las UV
(tights: 2058 vértices; vestido: 34 377) y el color; alargar (M71b) no saca UV de la prenda; el pelo con cadenas
(`base/hair`) conserva las 428. Un primer FALLO en `cargo_futurista` era de la prueba: en triángulos UV muy finos los
pesos baricéntricos pierden precisión; la UV era la interpolación exacta de su arista (comprobado). La prueba acepta
también un punto a menos de `UV_TOL` de un lado. Control negativo (`_add_new` sin interpolar la UV): 2 FALLOS (122 y 492
vértices); deshecho.
