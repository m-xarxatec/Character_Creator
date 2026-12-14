# M63 — Texturas de los peinados Quaternius

> Ficha del 2026-12-14 (nivel: medio). Fila M63 del listado; sigue a RE.1b (`ruta/pasos/RE.1b_quaternius.md`, §4
> «Materiales y texturas» y §9). Escrita tras leer `exportar_quaternius.py`, `pack_library.gd` (`mapa_zonas`, `oculta`),
> `piece_shader.gd`, `toon.gdshader`/`toon_soft.gdshader` (`base_tex`), `body_view.set_piece`, `glb_exporter.gd`
> (13.3h-c, M22) y `hair_colors.gd`. Paquete original vuelto a bajar (mismo sha256 que en `CREDITOS.md`).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** los 5 peinados de Quaternius muestran sus mechones (su textura de color) teñidos por el color de pelo
elegido, en los dos estilos y en el `.glb` exportado.
**Hecho cuando:**
1. El pack `quaternius` trae 2 texturas (`t_hair_1.png`, `t_hair_2.png`) y cada peinado las declara en `pack.json`.
2. Al ponerlo, el peinado lleva su textura (`base_tex`) y el color elegido la tiñe; en anime y en clásico; sigue al
   cambiar de estilo y con el pelo de dos colores (M22), la banda y la física.
3. El `.glb` del personaje con un peinado Quaternius lleva la textura en el material del peinado (y sus UV).
4. Los 5 `.glb` de los peinados salen iguales (mismo `sha256`): solo cambia `pack.json` y se añaden las PNG.

## 2. Qué no entra (PARADA)

- Mapa de normales: el estilo toon no lo usa (la luz se calcula en 2-3 tonos, sin relieve fino); no se copia.
- Metálico y rugosidad de Quaternius: no cuentan en el toon.
- Shader: no se toca; `base_tex` ya existe en los dos estilos, en la pieza con zonas y en el contorno (13.3h, M60).
- Otras piezas, peinados de MakeHuman, formato del proyecto (`.gmolde`) y del `.glb`: no cambian.

## 3. Archivos

- `blender/exportar_quaternius.py`: escribe las 2 PNG preparadas y la entrada `textura` de cada peinado.
- `godot/packs/quaternius/`: `pack.json` (rehecho por el script) y `t_hair_1.png`, `t_hair_2.png` (nuevas).
- `godot/addons/creador/pack_library.gd`: «textura» opcional en la ficha de la pieza (validar y `texture()`).
- `godot/app/body_view.gd` (`set_piece`): una línea, la textura del pack en la malla.
- Pruebas: `pruebas/godot/probar_packs.gd` (las texturas del pack y la entrada mal escrita) y una nueva,
  `pruebas/godot/probar_textura_pelo.gd` (los 5 puestos, teñidos, con estilo, dos colores y exportados).
- No se tocan: `CREDITOS.md` y `godot/CREDITOS.txt` (el coordinador pone la fila), los shaders, los `.glb`.

## 4. Diseño (una frase cada decisión)

- **UV:** los `.glb` del pack ya traen la capa UV (`TEXCOORD_0`) y es la del original (mismos valores, comprobado
  contra los `.gltf` de Quaternius): no hace falta rehacerlos.
- **Dónde va la textura:** en `pack.json`, `"textura": {"archivo", "sha256"}` como `mapa_zonas`; así las dos texturas
  se comparten (3 peinados usan la 1 y 2 la 2) y los `.glb` no cambian.
- **Gris y aclarada:** la textura se pasa a gris y se aclara para que el percentil 99 sea blanco (el color elegido) y se
  queda con la mitad de su contraste (`CONTRAST` = 0,5): sin eso, el color × la textura sale 4 veces más oscuro (media
  lineal 0,27). Se hace en el script, en lineal, para que la vista y el `.glb` (glTF multiplica igual) den lo mismo.
- **Tamaño:** 1024² (de 2048²); medido: se pierde ≤ 1 % de la variación de la textura (a 512², 1-2 %).
- **Formato:** PNG en gris de 8 bits (un tercio que en RGB); `PackLibrary.texture` la pasa a RGB8 al leerla (sRGB
  como las demás texturas de pieza).
- **En la vista:** `set_piece` pone `BodyMaterial.set_base_texture(malla, PieceImport.texture_of(imagen))`, el mismo
  camino que las piezas importadas (M60a); los shaders ya hacen color × `base_tex`, también el segundo color (M22).
- **En el `.glb`:** sin cambios: el exportador ya pone `base_tex` como `albedo_texture` de la pieza (13.3h-c) y M22
  pinta el color por vértice que glTF multiplica con la textura.
- Una pieza con «textura» necesita su propio `.glb` (no vale con `corte`, `derivada` ni `generador`); si falta el PNG o
  cambia su sha256, la pieza se pone sin textura (como `oculta`).

## 5. Prueba

- `probar_packs.gd`: el pack quaternius con 2 PNG en gris de 1024², cada peinado con su textura (sha256 bien), y su
  peso (límite de siempre, `QU_MAX_BYTES`). Una ficha con «textura» sin archivo → aviso.
- `probar_textura_pelo.gd` (con el programa, sin ventana): cada peinado puesto tiene `base_tex` de 1024² y UV;
  con otro color, `skin_color` cambia y la textura sigue; tras cambiar a clásico y volver, sigue; exportado con pelo de
  dos colores, el material del peinado lleva la textura y la malla UV. Medida: media de la textura (lineal).
- Control negativo: quitar la línea de `set_piece` → fallan las de «lleva su textura» y la del `.glb`.
- Se repasan las que ya ponen peinados Quaternius: `probar_pelo`, `probar_pelo_colores`, `probar_pelo_exportado`,
  `probar_exportar_juego`, `probar_piezas` (parte de pelo).

## 6. Juicio visual

Lo juzga el responsable en el programa (pestaña Pelo, los 5 peinados con varios colores, anime y clásico). Si los
mechones se ven poco o demasiado, se cambia `CONTRAST` en el script y se vuelve a lanzar.
