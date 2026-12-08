# Investigación — Maquillaje completo y pintura facial (M24)

> 2026-12-08, subagente de M24. Solo se leyeron páginas; no se copió imagen, textura ni código. Las páginas de marcas de
> pintura facial son blogs de tiendas o escuelas: consejo práctico, no estudios.

## 1. Fuentes

1. VRoid, «Makeup is fun!» (VRoidSTYLE vol. 4): https://vroid.com/en/news/202102201700
2. STYLY, «[VRoid] Character Making (Face and Skin)»: https://styly.cc/tips/vroid-texture-kikiyu/
3. Reallusion CC4, capas de piel y maquillaje: https://manual.reallusion.com/character-creator-4/content/enu/4.0/15_skingen/Basic-Concepts/Skin-and-Makeup-Layers-Concepts.htm
4. Reallusion CC4, calcomanías de piel: https://manual.reallusion.com/Character-Creator-4/Content/ENU/4.0/15_SkinGen/Skin/Skin-Details/Settings-in-Appearance-Editor-Skin-Decal.htm
5. MetaHuman, herramientas de maquillaje: https://dev.epicgames.com/documentation/metahuman/makeup-material-tools
6. Roblox, maquillaje de avatar: https://create.roblox.com/docs/avatar/makeup
7. MPFB2, «Working with makeup» (capas de tinta): https://static.makehumancommunity.org/mpfb/docs/assets/makeup.html
8. Face Painting School, simetría y puntos focales: https://facepaintingschool.com/7-steps-for-symmetrical-face-painting-designs/
9. Face Painting School, líneas limpias: https://facepaintingschool.com/5-tips-for-crisp-lines-face-painting/
10. facepaint.com, lágrimas («teardrops»): https://facepaint.com/blogs/facepaint-blog/teardrops-101-brush-stokes-for-fast-face-painting
11. facepaint.com, consejos para empezar: https://www.facepaint.com/blogs/facepaint-blog/12-tips-and-tricks-for-beginner-face-painters
12. Wikipedia, «Kumadori» (maquillaje del kabuki): https://en.wikipedia.org/wiki/Kumadori
13. Godot, «Using decals»: https://docs.godotengine.org/en/stable/tutorials/3d/using_decals.html

## 2. Cómo lo hacen los editores

- **Capas encima de la piel, nunca dentro.** CC4 separa capas de piel (base, detalles, manchas…) de capas de maquillaje
  (base, ojos, pestañas, labios, cejas y «varios», donde van los tatuajes de cara); el maquillaje solo vale en la cara
  [3]. MPFB2 usa «capas de tinta»: una imagen transparente encima de la piel, sin tocarla [7]. VRoid tiene pestañas
  propias para sombra de ojos, delineado y «pintura facial» (Face paint), con capas de textura que se pintan o se
  importan [1][2]. Roblox reparte el maquillaje en capas por región (ojos, labios, cara) y las junta en una sola [6].
- **Controles:** casi siempre **color, intensidad (opacidad) y un surtido de estilos ya hechos** [5][4]; a veces brillo
  (rugosidad). MetaHuman ofrece colores «sacados del tono de piel» o uno fijo [5], como nuestro rubor y labios (PO.1).
- **Mezcla:** la opacidad sobre el color de piel (alfa) es lo común [3][7]; los modos de fusión son extra de CC4.
- **Colocación:** o una máscara pintada en las UV de la cara [2][6][7] o una calcomanía proyectada [4].

## 3. Qué hace que la pintura facial se vea bien

- **Puntos de referencia de la cara:** centro de la frente, puente de la nariz, centro de la barbilla, rabillos de los
  ojos, sienes, pómulos y mandíbula [8]. Los diseños se anclan a ellos, no a coordenadas sueltas.
- **Simetría con eje en nariz y barbilla;** lo asimétrico se compensa con un acento al otro lado [8].
- **Trazo que adelgaza:** «las líneas quedan mejor con un extremo afilado y el cuerpo grueso» [9]; la lágrima se hace
  apretando y levantando el pincel; en un ramillete, las puntas miran al mismo sitio [10].
- **Formas simples y legibles** antes que detalle; empezar por diseños sencillos [11].
- **Color:** que acompañe al tono de piel; los vivos lucen mucho en piel oscura; análogos con un complementario de
  acento [8][11]. El kabuki usa pocos colores con significado (rojo: héroe; azul: sobrenatural) y líneas que suben
  hacia el nacimiento del pelo [12]; la «máscara de zorro» se suele hacer con rojo, blanco y negro (fuentes flojas [12]).
- **Errores típicos:** líneas temblorosas o de grosor uniforme, borde borroso por exceso de agua, motivos que se
  desvían del eje y pintar encima de ojos y labios (la cara deja de leerse) [8][9][11].

## 4. Métodos posibles en GameMolde

| Método | A favor | En contra |
| --- | --- | --- |
| Textura pintada a mano por diseño | Lo que hacen VRoid y MPFB [2][7] | Hay que dibujar y licenciar cada imagen; no se regenera |
| Calcomanía (Decal de Godot) | Fácil de mover | Va aparte del material, no tiene shader propio y no sale en el `.glb` [13] |
| **Máscara procedural en el shader + la misma fórmula en CPU** | Sin imágenes; regenerable; mismo camino que rubor, pecas y sombra (SH.8c, M4) | Hay que mantener dos copias de la fórmula (shader y `SkinPaint`) |

## 5. Conclusiones

1. El maquillaje es **una capa más de color sobre la piel, solo en la cara**, con color, intensidad y estilos de
   serie. GameMolde ya tiene rubor, labios, pecas, sombra de ojos y delineado así: falta la **pintura facial**; base,
   contorno e iluminador quedan para otro paso (M24b).
2. Para que sea **armoniosa en anime**: trazos que adelgazan (grueso → punta), anclados a los puntos de la cara,
   simétricos de serie, con borde limpio (difuminado bajo), sin tapar ojos ni labios, y un color un poco
   transparente (intensidad < 1) para que tome algo del tono de la piel y siga recibiendo la sombra del toon.
3. **Método recomendado:** máscara procedural. Cada diseño es una lista corta de **trazos con grosor que cambia**
   (cápsula de punta a punta, del radio r0 al r1) en un **marco de la cara** sacado de `maquillaje.png`: origen entre
   los ojos, una unidad = media distancia entre ojos, eje hacia la barbilla. Los diseños viven en un solo archivo
   GDScript y llegan al shader como un arreglo de uniforms; `SkinPaint` evalúa los mismos trazos para el `.glb` (D66).
   Una «variante» con semilla fija mueve un poco los trazos: más variedad sin más código.
4. Licencias: todo propio y generado por código; nada de terceros.

## 6. Diseños propuestos (M24a)

Rayas de guerra, bigotes, zorro (kitsune), lágrima, punto en la frente, rombos de arlequín, estrella, corazón, antifaz,
tribal sencillo, puntos bajo el ojo y mejillas de payaso. Cada uno con color, intensidad, grosor, difuminado, variante
y lado (los dos, solo el izquierdo o solo el derecho).
