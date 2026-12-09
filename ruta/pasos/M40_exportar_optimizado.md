# M40 — Exportar optimizado para juego

> Ficha del 2026-12-09 (nivel: fuerte). Fila M40 del listado. Escrita tras leer `glb_exporter.gd`, `character_baker.gd`,
> `sockets.gd`, `rigid_piece.gd` (`to_skinned`), `zone_export.gd` (`split`), `mesh_baker.gd` (`with_morphs`),
> `export_scene.gd`, `damage_zones.gd`, `body_view.gd` y `body_actions.gd` (diálogo de exportar). No había nada de atlas
> ni de fusión de mallas.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** casilla nueva «Optimizado para juego» en el diálogo de exportar (apagada): el `.glb` sale con **una malla,
un material y una textura** (atlas). Menos mallas y materiales = menos llamadas de dibujo en el juego.
**Hecho cuando:**
1. Con la casilla: 1 malla, 1 superficie, 1 material, 1 textura; mismos 56+ huesos y los 4 anclajes; formas VRM presentes
   y a 0; pesos válidos (máx. 4, suman 1); el color de cada vértice en el atlas es el de su parte por separado.
2. Sin la casilla, el `.glb` sale igual byte a byte que antes (comprobado contra uno exportado antes del cambio).
3. Se mide el `.glb` antes/después y mallas, materiales y superficies (llamadas de dibujo).

## 2. Archivos

- Nuevo: `godot/addons/creador/game_merge.gd` (núcleo, sin interfaz).
- Tocados (4 de código, previsto): `glb_exporter.gd` (en `finish`, si `job["game"]`, `GameMerge.apply`), `godot/app/body_view.gd`
  (`start_export(…, game)` pone `job["game"]`; con él, `finish_export` solo escribe el `.glb`), `godot/app/body_actions.gd`
  (la casilla).
- Prueba nueva: `pruebas/godot/probar_exportar_juego.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: presets, manifiesto, formato, malla base, huesos, reposo, `character_baker.gd`, `sockets.gd`, límites.

## 3. Diseño (una frase cada decisión)

1. **Cuándo:** al final de `GlbExporter.finish` (tras las zonas de daño): se junta el personaje ya hecho; apagado no corre nada nuevo.
2. **Qué se junta:** todas las mallas hijas del esqueleto: cuerpo, prendas, pelo, ojos y líneas, y **también las piezas
   rígidas**, porque el horneado ya las deja pesadas al 100 % a su hueso (AB.11): no hace falta ningún caso aparte.
3. **Huesos:** una sola piel con un bind por hueso usado (el primero que aparece; todas usan la inversa del reposo global);
   los índices de cada parte se renumeran. Pesos tal cual (ya eran máx. 4 y suman 1).
4. **Formas:** la lista de nombres de todas las partes (orden de aparición); cada parte aporta su desplazamiento o cero
   (`MeshBaker.with_morphs`, como el cuerpo). Quedan a 0.
5. **Atlas:** una baldosa por imagen distinta (imagen igual, mismo color y misma transparencia = la misma, p. ej. las líneas
   de los dos lados), recortada a las UV que usan sus superficies (con repetición si salen de 0–1); el color del material
   se multiplica dentro (en lineal). Sin textura o sin UV: una baldosa de 4 px de su color y las UV a su centro.
6. **Tamaño:** atlas de 2048 × 2048; todas las baldosas con textura con la misma escala, la mayor que quepa
   (empaquetado en guillotina), con 4 px de borde copiado para que no sangre.
7. **Transparencia:** las partes transparentes (líneas del ojo) usan recorte (glTF `MASK`, 0,5); las opacas, alfa 1.
   Si alguna era de dos caras, sus triángulos se duplican del revés (el material único es de una cara).
8. **Color por vértice:** se conserva el RGB (boca oscura, colores del pelo); el alfa pasa a 1 (la prenda ya va pintada
   en el atlas). Sin color: blanco.
9. **Lo que se pierde (sabido):** UV2, metal/rugosidad/emisión por zona y de la piel (M26), bordes suaves de las líneas, y
   el `.tres`/`.tscn` (el toon del cuerpo no sirve para la malla junta): solo sale el `.glb`, como el perfil Blender.

## 4. Partición

Cabe en una vez (estimado ~200 líneas; salieron 334 en `game_merge.gd` con comentarios, y 274 en la prueba). Queda como idea **M40b**: un segundo atlas de metal/rugosidad/emisión
y un `.tres` toon para la malla junta.

## 5. Prueba

`probar_exportar_juego.gd` (programa entero, sin ventana): pelo, camiseta, cuernos (rígidos), body con zonas y hacha
(rígida con 3 zonas). Comprueba por número 1 malla / 1 superficie / 1 material / 1 textura, huesos y anclajes iguales al
apagado, formas VRM presentes y a 0 (y que el desplazamiento de una forma del cuerpo es el mismo), pesos, color de los
vértices muestreados (atlas frente a parte por separado), `MASK`, sin `.tres`, y que la ruta apagada no cambia.
Mide `.glb`, mallas, materiales y superficies antes/después.

**Medido (2026-12-09, con esas piezas):** `.glb` 3 367 160 → 3 892 452 bytes (+16 %: el atlas en PNG pesa más que las
texturas sueltas y el color liso no ocupaba nada); mallas 16 → 1; superficies (llamadas de dibujo) 20 → 1; materiales
20 → 1; texturas 11 → 1; atlas 2048², el cuerpo a 0,78 de su textura; 35 093 vértices (las líneas de dos caras,
duplicadas); exportar 2,2 s (la fusión, ~0,3 s en el hilo principal). Formas del cuerpo: diferencia 0,0000000 m; pesos:
suma a 0,000046 de 1; colores lisos 2161/2161; con textura 0,995 (límites PROVISIONALES: 0,06 y 0,85).
**Apagada:** el `.glb` sale idéntico byte a byte al exportado antes del cambio (mismo personaje, `cmp`); el `.tres` solo
cambia en los id al azar, como entre dos exportaciones de antes. Dentro de una misma sesión Godot numera el nodo
`_PhysicalBoneSimulator3D_N`: la prueba quita ese número al comparar (pasaba igual antes de M40).
Controles negativos: ver la cabecera de la prueba (4, todos saltan).
