# Revisión visual pendiente

Lo que tengo que mirar yo en el editor. Cuando lo revise, marco la casilla.

Abrir el editor: `(ulimit -v 8000000; timeout 900 godot --path godot)`

Algunos apartados usan los nombres de la interfaz de antes. Ahora están aquí:

| Antes | Ahora |
| --- | --- |
| Acabado: estilo, luz, contorno y brillos | Estilo |
| Acabado › Piel | Cuerpo › Piel |
| Acabado: maquillaje, sombra de ojos, delineado y pintura facial | Cara › Maquillaje |
| Pestaña Accesorios | Extras |
| Pestaña Estudio | Pose |

Si algo falla, no marques la casilla: apunta el código del apartado (por ejemplo, M9) y qué viste.

## Bloque 1 — Piel y estilos

### SH.10 a SH.15 — Luz, sombra y semirrealista nuevo

Empieza por aquí: lo demás se mira con esta luz. Usa un personaje nuevo: los que guardaste en semirrealista conservan sus barras de antes y se ven más oscuros. Para comparar: `pruebas/capturas/sh10_muestras/`.

- [ ] Estilo › Sombreado: en la lista «Estilo» solo salen Anime y Semirrealista. Un personaje guardado en Clásico se abre en Anime: ¿te vale cómo queda?
- [ ] Semirrealista con la luz Héroe, con ropa y con armadura, de frente y de espaldas: ¿es el Overwatch que elegiste? Si no, ¿más o menos «Relleno» (0,7), «Brillo» (0,6), «Músculos» (0,45) o «Surcos» (0,4)?
- [ ] Decisión D86: con la luz «Estudio», paso a Semirrealista y la luz cambia sola a Héroe; al volver al Anime, vuelve Estudio. Si elegí otra, por ejemplo Noche, se queda. ¿Lo quieres así?
- [ ] Semirrealista en el PC: ¿la sombra suave de pliegues y contactos se nota lo justo, sin manchas? ¿Va fluido al girar?
- [ ] Una luz roja detrás (Pose › Luces): en los dos estilos, la cara se queda con su color.
- [ ] Sombra del cuello, de cerca: borde liso. Con la lente de 135 mm sigue habiendo sombra. En la hoja de giro es la misma que en el editor.
- [ ] Ropa con la luz de lado: sin tramas ni manchas.
- [ ] Ajustes › Luz de vista previa: la barra «A los dos lados» pone el contraluz también al otro lado.
- [ ] Anime con la luz «Estudio»: igual que siempre.

### F26 — Sombra elegida a mano

Qué es: en Acabado, con el estilo anime, al final de la sección «Piel» hay un botón «Avanzado ▸». Al abrirlo salen «Sombra elegida» y «Color de sombra».

- [ ] Abro «Avanzado ▸»: empieza cerrado y, al abrirlo, la barra «Sombra elegida» está en 0.
- [ ] Pongo la barra en 1 y elijo un color raro (por ejemplo azul): la piel en sombra se ve de ese color; el rubor y las pecas siguen viéndose.
- [ ] Vuelvo la barra a 0: la sombra vuelve a ser como antes, aunque el color raro siga elegido.
- [ ] Con la barra en 1, guardo el personaje, abro otro y reabro el guardado: la sombra elegida sigue igual.

### F27 — Tono medio de la cara

Qué es: en Acabado, con el estilo anime, en la sección «Piel», justo debajo de «Tono medio», hay una barra nueva «Ancho del tono medio».

- [ ] Busco la barra «Ancho del tono medio» debajo de «Tono medio»: al abrir un personaje nuevo está a la mitad (0,3).
- [ ] Subo «Tono medio» del todo y muevo «Ancho del tono medio»: la franja entre la luz y la sombra de la cara se ensancha o se estrecha.
- [ ] Con «Tono medio» a 0, muevo la barra: no se nota nada.
- [ ] Cambio la barra, guardo el personaje, abro otro y reabro el guardado: la barra y la cara siguen igual.

### F36 — Shader anime (SH.7)

Qué es: lo último que quedaba de SH.7 (el anime como estilo por defecto): mirar los colores, la ropa negra y darme el OK al coste de la sombra.

- [ ] Hoja de colores: abro `pruebas/capturas/shader_linea/hoja_colores.png` (se regenera con `godot --path pruebas/godot -s probar_linea.gd`, con ventana). Veo 8 colores de piel con el estilo anime: dos tonos suaves, contorno fino y teñido. Fallo: un color de piel con manchas, sombra sucia o contorno negro grueso.
- [ ] Ropa negra: en el editor (`(ulimit -v 8000000; timeout 900 godot --path godot)`), pongo una prenda negra (p. ej. el bikini) y giro el personaje. Se ven los pliegues y el volumen, no una mancha plana. Fallo: todo un negro sin forma o el contorno se pierde.
- [ ] Coste de la sombra: medido sin ventana (`probar_sombra.gd`, Forward+): sin sombra 8,94 ms por fotograma, con sombra 6,90 ms. Esa cifra NO vale (sin tarjeta gráfica). Con ventana (F55, Forward+): sin sombra 0,58 ms, con sombra 0,73 ms por fotograma, prueba TODO BIEN. Con ventana, el editor debe ir fluido con la sombra encendida; ¿te vale el coste? Fallo: tirones al girar o mover luces.

### F84 — `probar_toon_soft` en verde

- [ ] Nada visual cambia (solo se arregla una prueba); sin nada que mirar en el editor.

### M4 — Piel decorada en el .glb

- [ ] En Acabado › Piel (estilo anime) pongo sombra de ojos (párpado, bajo el ojo y rabillo) con un color llamativo, pecas por zona (nivel 0 y mejillas a 2, o nivel 5 con piernas a 0) y delineado grueso (3 o más). Exporto. Fallo: error al exportar.
- [ ] Abro el `.glb` en Godot (proyecto vacío) o en Blender (vista de material): la sombra de ojos, las pecas en sus zonas y el delineado grueso se ven como en el editor. Fallo: falta alguno, sale en otra zona o con otro color.
- [ ] Con difuminado 0, el borde de la sombra de ojos no se ve escalonado de cerca. Fallo: se ven escalones de píxel.
- [ ] Abro `heroe.tscn` y doy a play: la sombra de ojos y las pecas por zona se ven como en el editor (el `.tres` lleva sus mapas). Fallo: no salen o salen en todo el cuerpo.
- [ ] Ya sé que el brillo de labios, los brillos de cara y la translucidez no salen en el `.glb` (son luz; sí en el `.tres`): no es un fallo.

### M8 — Estilo como archivo

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, personaje nuevo. El aspecto no debe cambiar (mismos valores, medido); cambia el control de Acabado.

- [ ] Acabado: arriba sale la lista «Estilo» con «Anime» y «Semirrealista» (antes era el interruptor «Estilo anime»).
- [ ] Elegir «Semirrealista»: luz continua y sin contorno. Volver a «Anime»: como antes.
- [ ] Con una prenda puesta, cambiar de estilo: la prenda cambia con el cuerpo.
- [ ] Guardar un preset en Semirrealista, abrirlo de nuevo: sale en Semirrealista y la lista lo marca.

### M9 — Contorno por zona

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, personaje nuevo. Los números (grosor y máximo en mm de cada zona) están en `godot/addons/creador/estilos/anime.json`, bajo `"zonas"`: se cambian ahí si no gustan.

- [ ] Anime, cuerpo entero (de lejos): los dedos se ven separados, sin bolas de línea.
- [ ] Anime, mano de cerca: la línea de los dedos es fina pero se ve (no a trozos).
- [ ] Anime, cara de cerca: la línea de la cara es algo más fina que antes.
- [ ] Muñeca y cuello: la línea cambia de grosor sin escalón.
- [ ] Pelo y ropa: la línea, como antes.

### M24 — Maquillaje y pintura facial

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, Acabado con estilo anime, sección «Pintura facial»
(Diseño, Variante, Intensidad, Grosor, Difuminado, Lado y Color). Prueba con piel clara y con piel oscura.

- [ ] ¿Hay variedad? Recorre los 12 diseños y unas cuantas variantes de cada uno.
- [ ] ¿Se ve armoniosa con piel clara y oscura? (color de serie, un rojo; prueba también blanco, negro y azul).
- [ ] ¿Cae cada diseño en su sitio (mejillas, frente, rabillo, barbilla) y simétrico en los dos lados?
- [ ] ¿Quedan limpios los ojos y los labios? ¿Se corta raro donde se aparta del ojo (zorro, rombos, antifaz)?
- [ ] Grosor y Difuminado: ¿el trazo fino sigue limpio y el difuminado no ensucia?
- [ ] Lado izquierdo y derecho: ¿cae en el lado que dice?
- [ ] Guardar y abrir el proyecto: ¿vuelve igual? Restablecer acabado: ¿la quita?
- [ ] El `.glb` exportado, abierto en otro programa: ¿se ve igual que en el editor?

### M24b — Maquillaje de cara

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, estilo anime, Acabado → «Maquillaje de cara».

- [ ] Base con tono −1, 0 y 1, en piel clara y oscura: ¿unifica sin parecer máscara?, ¿sin corte en el cuello ni en la frente?
- [ ] Contorno, sus 4 formas: ¿marca la cara con suavidad, sin manchas sucias?
- [ ] Iluminador, sus 4 formas y con color elegido: ¿armonioso?, ¿limpio junto al ojo y al labio?
- [ ] Formas de rubor (Redondo, Hacia la sien, Bajo los ojos, Nariz y mejillas, Rayitas): ¿variedad?, ¿estilo anime?
- [ ] Formas de labios (Degradado, Centro, Marcados): ¿se distinguen y quedan bien?
- [ ] Exportar el `.glb` y abrirlo en otro visor: ¿igual que en el editor?

### M25 — Piel con sudor o mojada

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, Acabado con estilo anime, sección «Piel mojada»
(Mojado y Tipo: Sudor o Mojada). Prueba con piel clara y con piel oscura, de frente y de lado.

- [ ] Sudor: ¿brillan cara (frente, nariz, mejillas), cuello, hombros y pecho, y menos espalda y brazos? ¿Nada en manos ni piernas?
- [ ] Mojada: ¿brilla toda la piel y queda un poco más oscura, sin parecer sucia?
- [ ] ¿Los brillos son limpios y suaves, tipo anime, y no plástico? ¿El valor de serie del brillo (1,2) va bien?
- [ ] Mojado a 0: ¿la piel queda exactamente como antes?
- [ ] Guardar y abrir el proyecto: ¿vuelve igual? Restablecer acabado: ¿lo quita?
- [ ] El `.glb` exportado: ¿sale sin mojado (D66: solo va en el `.tres`)?

### M26 — Materiales para la piel

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, estilo anime, Acabado → «Material de piel».

- [ ] Metal, Plástico, Satinado, Látex, Cristal y Neón, con piel clara y oscura, de frente y de lado: ¿se lee el material y sigue siendo anime?
- [ ] Metal: ¿parece robot o estatua, sin perder la cara (ojos, labios, rubor)?
- [ ] Piel normal: ¿queda exactamente como antes? Tela: ¿igual que la normal?
- [ ] Guardar y abrir el proyecto: ¿vuelve el material? Restablecer acabado: ¿lo quita?
- [ ] El `.glb` con Metal, en otro visor: ¿la piel sale metálica y la prenda base no?

### PO.3 — Tatuajes

Aún sin interfaz (PO.3b). Cómo verlo: lanzar `DISPLAY=:1 (ulimit -v 8000000; timeout 300 godot --path pruebas/godot -s probar_tatuajes.gd)`, que escribe `tatuajes_muestra.json` (ruta en la línea «MEDIDA preset de muestra»); abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, estilo anime, y abrir ese preset. Lleva los 8 diseños en tinta y a color en antebrazo, brazo, pecho, espalda, muslo, pantorrilla, mano y cuello. Los diseños sueltos están en `godot/datos/tatuajes/serie/`.

- [ ] Los 8 diseños (estrella, corazón, ancla, rosa, tribal, letras, enredadera, ola): ¿se entienden y valen como biblioteca de serie?
- [ ] ¿Cada tatuaje cae donde dice su zona y derecho (la parte de arriba hacia el hombro, la cadera o la cabeza)?
- [ ] En brazos y piernas: ¿se apaga bien hacia los lados, sin estirarse?
- [ ] Con poses y con formas del cuerpo cambiadas: ¿sigue pegado a la piel?
- [ ] Bordes: ¿limpios, sin halo oscuro?
- [ ] Exportar el `.glb` y abrirlo en otro visor: ¿salen igual que en el editor? ¿Y el `.tres` en Godot (512²: más borroso)?

PO.3b (interfaz): abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña **Estilo**, estilo anime; la sección «Tatuajes» está en Piel, tras «Pintura facial». Tus diseños: una carpeta con PNG dentro de `~/.local/share/godot/app_userdata/GameMolde/tatuajes/` (en Linux).

- [ ] Añadir, elegir en la lista y Quitar: ¿se entiende qué tatuaje se edita?
- [ ] Barras Horizontal, Vertical, Giro, Tamaño y Opacidad: el tatuaje se mueve **al soltar** (no durante el arrastre). ¿Se hace pesado? (al soltar: ~0,05 s uno de 10 cm, ~0,7 s uno de 40 cm)
- [ ] Biblioteca, Diseño y Zona; Color (cambia al cerrar el selector), «A color» y «Espejo»: ¿hacen lo que dicen?
- [ ] Ctrl+Z / Ctrl+Y: ¿cada arrastre o cambio se deshace de una vez?
- [ ] Una carpeta tuya con PNG en `tatuajes/`: ¿sale como biblioteca y sus diseños se ponen bien?

### D1c — Colocar un tatuaje con un clic

Herramienta **Cuerpo › Piel › Tatuajes** (antes, pestaña Estilo): botón «Colocar con clic».
- [ ] Arreglado el 2026-12-17: con «Colocar con clic» encendido, cambio de herramienta y se apaga (un clic en el cuerpo ya no pone un tatuaje).

- [ ] Elijo un tatuaje, pulso «Colocar con clic» y hago clic en el brazo, la espalda o la pierna: el tatuaje salta ahí, centrado donde hice clic.
- [ ] Sin ningún tatuaje, el clic añade uno nuevo ahí.
- [ ] Con una pose o con el cuerpo cambiado, también cae donde hago clic.
- [ ] Clic lejos de una zona de tatuaje o fuera del cuerpo: no cambia nada y el panel dice «Ahí no hay zona de tatuaje».
- [ ] Mientras el botón está encendido, el clic no me cambia de pestaña.
- [ ] Deshacer quita la colocación de una vez.

### M23 — Cicatrices, lunares y marcas

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña **Estilo**, estilo anime; sección «Tatuajes» (en Piel, tras «Pintura facial»), Biblioteca **Cicatrices y marcas**. Cada diseño sale con su zona y tamaño de serie. El color sale de la piel (no del selector de color). Prueba con una piel clara y otra oscura (el color de piel se cambia en Colores).

- [ ] ¿Hay variedad suficiente? Los 17: corte recto, corte en cruz, arañazo de tres líneas, quemadura, puntos de sutura, cicatriz de ojo, lunar, grupo de lunares, lunar de belleza, marca de nacimiento, manchas claras, ojeras, arrugas de expresión, marca tribal, cicatriz en el puente, cicatriz larga y cicatriz radial. ¿Falta algo o sobra algo?
- [ ] ¿Se ven bien con piel clara y oscura? (sobre todo las manchas claras y las ojeras en piel clara)
- [ ] ¿Cada diseño cae en su sitio de serie? Ojeras bajo el ojo, lunar de belleza junto a la boca, arrugas del labio a la nariz, cicatriz de ojo cruzando la ceja. (Las zonas de la cara son nuevas: ojo, mejilla, puente y boca.)
- [ ] Estilo anime: ¿trazos limpios, sin verse sucios ni duros? ¿Las ojeras y arrugas, suaves?
- [ ] Al cambiar la piel con una marca puesta, ¿la marca cambia de tono sola y sin tardar?
- [ ] «Espejo» en ojeras, arrugas y marca tribal: ¿sale igual al otro lado?
- [ ] Exportar el `.glb` y abrirlo en otro visor: ¿las marcas salen con el mismo color que en el editor?
- [ ] Los controles Color y «A color» no hacen nada en estas marcas (a propósito): ¿te confunde? Si sí, se apunta ocultarlos para ellas.

### F75 — Deshacer en Acabado

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña **Estilo**, estilo anime.

- [ ] Mover una barra de Acabado o de Piel (arrastrando) y pulsar Ctrl+Z: ¿vuelve de una vez a donde estaba? ¿Ctrl+Y la repone?
- [ ] Elegir un color de piel, ceja, rubor o maquillaje en el selector y cerrarlo: ¿un solo Ctrl+Z lo deshace?
- [ ] Cambiar de estilo (anime/semirrealista) y deshacer: ¿vuelve el estilo y su aspecto?
- [ ] «Restablecer acabado» y Ctrl+Z: ¿vuelve todo lo de antes?
- [ ] Piel mojada y material de piel: ¿se deshacen igual?

### M74 — Porcelana y Piedra

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña **Estilo**, estilo anime, sección «Material de piel» (barras 11 y 12).

- [ ] Porcelana en piel clara y oscura, de frente y de lado: ¿se lee liso y brillante, y sigue siendo anime?
- [ ] Piedra: ¿se lee mate y áspera, distinta de «Piel normal»? (es un brillo muy suave y un borde claro; si no se nota, se sube)
- [ ] Como material de una pieza (Accesorios o prenda): ¿se ven bien los dos?
- [ ] Ctrl+Z tras elegir uno de los dos: ¿vuelve al anterior?

### M75 — Materiales propios en la piel

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, estilo anime. Crea un material tuyo en
Materiales (por ejemplo, desde «Metal», cambia algo y Guardar).

- [ ] Pestaña **Estilo**, «Material de piel»: después de «Piedra», ¿sale tu material con su nombre?
- [ ] Elegido: ¿la piel se ve con tu material? Cambia tu material en Materiales y Guardar: ¿la piel cambia también?
- [ ] Ctrl+Z tras elegirlo: ¿vuelve a la piel de antes?
- [ ] Guarda el personaje (`.gmolde`), borra tu material en Materiales (la piel vuelve a normal) y abre el personaje: ¿vuelve tu material a la lista y a la piel?
- [ ] Exporta el `.glb` y míralo en Blender o en un visor: ¿la piel brilla o es metálica como en el editor?

### M32 — Estilos semirrealista y pixel art

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`.

- [ ] Acabado › Estilo «Semirrealista»: ¿sombras suaves y continuas, sin bandas y sin contorno? ¿Cara y manos bien?
- [ ] Con semirrealista: rubor, labios, maquillaje y pintura facial, tatuajes, piel mojada y materiales de piel: ¿se ven bien?
- [ ] Semirrealista y exportar (Ctrl + E): ¿el `.glb` sale como con el anime (pintado igual)?
- [ ] Estudio › Foto › Dibujo «Pixel art»: ¿la vista se ve pixelada y con pocos colores? ¿Con el espejo (M), también?
- [ ] «Guardar imagen» a 1×, 2× y 4× y «Guardar hoja de giro» en pixel art: ¿los píxeles se ven del mismo tamaño?
- [ ] ¿El tamaño del píxel (4 px) y la paleta (216 colores) te gustan, o los quieres más gruesos o con menos colores?

### M41 — Exageración

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Cuerpo, panel de zonas (junto a «Atrevimiento»): barra «Exageración». Cargar una plantilla con carácter y arrastrarla.

- [ ] ¿Al arrastrar a ×2 el cuerpo y la cara se exageran a la vez, y a ×0 queda el cuerpo neutro (con la misma altura)?
- [ ] ¿Al soltar, la barra vuelve a ×1 y el personaje se queda como estaba al soltar? ¿Ctrl+Z lo devuelve de una vez?
- [ ] ¿Está bien que no mueva Altura ni Complexión, ni «Alisado»? ¿Y que respete las zonas con candado?
- [ ] ¿La barra está bien colocada (debajo de Atrevimiento) y se entiende sin leer?

### M70 — Color del contorno por zona

Abrir: `(ulimit -v 8000000; timeout 900 godot --path godot)`. Pestaña Estilo → Acabado → «Color del contorno ▸».
- [ ] Cambiar el color de «Cara», «Manos» y «Cuerpo»: la línea cambia solo en esa zona y se ve bien de cerca.
- [ ] «Pelo» y «Ropa y piezas» con un peinado y una prenda puestos: su línea cambia de color.
- [ ] Guardar el proyecto, cerrarlo y abrirlo: los colores siguen. Abrir uno antiguo: sale como siempre.
- [ ] «Restablecer acabado» o cambiar de estilo devuelve los colores del estilo; Deshacer/Rehacer los cambia.
- [ ] Exportar: el `.tres` lleva los colores elegidos (el `.glb` no tiene contorno).

### M70b — Color del contorno de cada personaje

- [ ] En Acabado › Color del contorno elijo un color (por ejemplo, la cara roja): sale en mi personaje como antes.
- [ ] En el Estudio traigo otro personaje de un proyecto guardado con otro color de contorno: cada uno lleva el suyo.
- [ ] Traigo un personaje con contorno propio mientras el mío no tiene ninguno elegido: el mío no cambia de color.
- [ ] Guardo y abro el proyecto: el color del contorno sigue; cambio de estilo: vuelve el del estilo.

### M69 — Músculos y surcos en la piel

Abrir el editor: `(ulimit -v 8000000; timeout 900 godot --path godot)`.
En **Cuerpo › Piel**: secciones **Relieve** (Músculos y Surcos; en Anime empiezan en 0; en Semirrealista, en 0,45 y 0,4), **Músculos por zona** y **Surcos por zona**.
Ya lo aprobé una vez (2026-12-14); esta es la segunda mirada.

- [ ] Con «Músculos» subido, ¿se marcan bien abdomen, pecho, espalda, hombros, brazos, glúteos, muslos y gemelos? ¿Fuerza justa o subirla?
- [ ] Con «Surcos» subido: bajo el pecho, nalgas, axilas, ingles, ombligo y clavículas, ¿en su sitio y con buen ancho?
- [ ] **Raja de las nalgas (M69e):** ¿ya se ve más oscura, como en un cuerpo real? ¿Más, menos o así?
- [ ] Con más Músculo en el cuerpo se marca más; con más Grasa, menos. ¿Va bien?
- [ ] Mujer: el relieve sale de un cuerpo de hombre musculado. ¿Queda bien en el pecho?
- [ ] Una zona a 0 (por ejemplo «Abdomen»): ¿desaparece del todo?
- [ ] ¿Se nota una raya en la columna o en la raja, donde cae la costura del mapa de la piel?
- [ ] En la prenda pintada no debe salir relieve.
- [ ] Exportar a `.glb` y abrirlo en otro programa: ¿se ve el relieve pintado en la piel (sin luz, más suave)?
- [ ] Estilo Semirrealista: ¿se nota bien, ahora que la luz lo levanta?

### D23 — Sombra de cara limpia

Abrir el editor: `(ulimit -v 8000000; timeout 900 godot --path godot)`.
En **Estilo › Sombreado › Luz**: **Cara limpia** (empieza en 0: la cara se ve como siempre) y **Borde cara**. En el
panel **Acabado**, en Piel: «Sombra de cara limpia» y «Borde de la sombra de cara». Solo en estilo anime.

- [ ] Con «Cara limpia» a 0, ¿la cara se ve exactamente igual que antes?
- [ ] Súbela a 1 y pon la luz de frente: ¿la cara entera queda con luz, sin manchas en nariz, labios ni mejillas?
- [ ] Gira la luz hacia un lado: ¿la sombra avanza poco a poco y, de lado, cubre media cara con un borde limpio?
- [ ] ¿Sale el triángulo de sombra junto a la nariz? ¿Tamaño y sitio bien?
- [ ] Luz por detrás: toda la cara en sombra. ¿Queda bien o se ve un salto brusco al pasar de lado a detrás?
- [ ] Gira la cabeza (una pose o una animación): ¿la sombra se mueve con la cabeza y no se queda quieta?
- [ ] También en el Estudio (y con un personaje traído): ¿la sombra sigue a la cabeza?
- [ ] Mujer y hombre: ¿bien en los dos?
- [ ] Nariz grande o cara ancha: el mapa es de la cara neutra. ¿La sombra aún cuadra?
- [ ] Boca abierta o una expresión: ¿se ve algo raro en los labios?
- [ ] «Borde cara»: ¿el borde de serie (0,02) está bien, o más suave / más nítido?
- [ ] ¿La pongo de serie en el estilo anime?
- [ ] Editor de materiales (vista previa de la esfera) y piezas puestas: ¿se ven bien?

Aceptado provisionalmente por el usuario el 2026-12-14, a falta de esta revisión.

### D17a — Luz continua del estilo Semirrealista

Abrir el editor: `(ulimit -v 8000000; timeout 900 godot --path godot)`.
Elige el estilo **Semirrealista** y ten a mano `diseno/referencia_estilo_quaternius.png`. Nuevo en **Estilo › Sombreado ›
Luz**: **Continua** (en el panel **Acabado**, en Piel: «Luz continua»). Vale para el cuerpo, la ropa, el pelo y los ojos.

- [ ] Gira la luz: ¿el cuerpo pasa de claro a oscuro poco a poco, sin ningún corte ni escalón?
- [ ] ¿Sin contorno, y sin ningún parpadeo o línea pegada a la piel donde antes estaba?
- [ ] ¿Sin la banda cálida ni los 3 tonos del anime?
- [ ] Piel: ¿cálida y con un brillo suave? Valores de serie desde SH.13: relleno 0,7, brillo de piel 0,6, translucidez 0,35,
  contraluz 0,3 y brillo del pelo 0,3. ¿Alguno sube o baja?
- [ ] La parte sin luz: ¿queda bien de oscura o demasiado clara o negra?
- [ ] «Continua» a 0 en el Semirrealista: ¿vuelve el corte de sombra de siempre?
- [ ] Vuelve al **Anime**: ¿se ve exactamente igual que antes?
- [ ] «Restablecer» en Acabado con el Semirrealista puesto: ¿vuelve a su luz continua y no a la del anime?
- [ ] Al cambiar al Semirrealista, ¿sale algún `SHADER ERROR` en la terminal? (No salió al arrancar.)
- [ ] Exporta un `.glb` y un `.tres` en Semirrealista: ¿el `.tres` se ve con luz continua y sin contorno?
- [ ] Ropa, pelo y ojos (y armas o accesorios): ¿también con luz suave y sin contorno? ¿Algo con el corte del anime?
- [ ] Pelo: ¿el brillo (0,3) queda bien con la luz continua?

#### D17b — Normales del Semirrealista

Ahora, en el Semirrealista, la luz sigue la forma real de la malla (antes, la cara era un óvalo liso y el torso salía
alisado). El Anime no cambia.

- [ ] Semirrealista, cara de frente y de ¾ con la luz girando: ¿se ven la nariz, los pómulos y los labios por la luz?
- [ ] ¿Alguna mancha rara en las comisuras, los párpados o la sien? (Si sale, el plan B es una cara medio lisa.)
- [ ] Torso y brazos: ¿se notan los músculos? ¿Alguna mancha o faceta?
- [ ] Al cambiar de estilo, ¿la ventana no se congela y la luz cambia en un momento?
- [ ] Vuelve al Anime: ¿la cara vuelve a ser lisa, como antes?
- [ ] El `.glb` exportado en Semirrealista (en Blender o en otro visor): ¿se ve la forma de la cara como en el editor?

#### D17c — Relieve de verdad en el Semirrealista

En el Semirrealista, los músculos y surcos (Acabado › Relieve: Definición muscular y Surcos) ya no solo oscurecen: la
luz los aclara por el lado que la mira y los sombrea por el otro. El Anime, como antes.

- [ ] Sube Definición muscular y gira la luz: ¿el abdomen y el pecho cambian de lado de sombra según la luz?
- [ ] ¿Se ve suave, o con dientes de sierra, ruido o brillos raros (sobre todo lejos o con la cámara alejada)?
- [ ] ¿La fuerza está bien? (Hondura de serie 4 mm por unidad; se puede subir o bajar.)
- [ ] Surcos (bajo el pecho, nalgas, axilas): ¿bien o demasiado marcados?
- [ ] El `.glb` exportado lleva el relieve pintado como antes (oscurecido fijo, sin luz): ¿te vale así?

### D29 — Cabeza en el juego

Exporta un personaje en estilo Anime con **Cara limpia** a 1 (Estilo › Sombreado › Luz) y abre `heroe.tscn` en un
proyecto de Godot vacío (o con el botón de probar en un juego, si lo usas).

- [ ] Con la animación sonando, ¿la sombra de la cara se mueve con la cabeza (no se queda fija)?
- [ ] Gira el personaje entero (su nodo raíz): ¿la sombra sigue bien?
- [ ] Con el BoneMap humanoide al importar: ¿igual?
- [ ] Con «Cara limpia» a 0: ¿el personaje se ve como antes?

### D29b — Pelo toon en el juego

Exporta un personaje en estilo Anime con un peinado (mejor con mechas o puntas de otro color) y abre `heroe.tscn` en un
proyecto de Godot vacío.

- [ ] ¿El pelo se ve como en el editor (color, mechas, contorno y la banda de brillo)?
- [ ] Con la animación sonando, ¿la banda de brillo se mueve con la cabeza (no se queda fija)?
- [ ] Abre solo `heroe.glb` (sin la escena): ¿el pelo se ve como antes?
- [ ] Sin peinado: ¿el personaje se ve como antes?

### D19a — Manchas, rayas y escamas

Aún sin botones (llegan en D19c): abre el editor y, con «Abrir preset», carga uno de los 7 de muestra que deja
`probar_dibujo_piel.gd` en `~/.local/share/godot/app_userdata/Prueba 0.4/dibujo_piel_<tipo>.json` (leopardo, jirafa,
vaca, tigre, cebra, serpiente y dragon). Para la piel oscura, cambia el color de piel después de abrirlo.

- [ ] Prueba los 7 en una piel clara y en una oscura: ¿se ven bien y del tamaño adecuado?
- [ ] Mira las costuras: hombros, ingles y cuello. ¿El dibujo sigue sin cortes ni saltos?
- [ ] Con «Solo por encima» (de serie): ¿la tripa, el pecho y la cara interna de brazos y piernas quedan claros como te gusta?
- [ ] Un tatuaje encima de un dibujo: ¿se ve el tatuaje por encima?
- [ ] Exporta uno: ¿el `.glb` lleva el dibujo igual que en el editor?

### D19b — Relieve de manchas, rayas y escamas

Abre uno de los presets de muestra de D19a (mejor `dibujo_piel_dragon.json` o `dibujo_piel_serpiente.json`) y pon el
estilo **Semirrealista** en Acabado. El relieve viene a la mitad de serie (la barra llega en D19c).

- [ ] Gira la luz: ¿las escamas se notan levantadas, con el borde hundido, sin verse falsas?
- [ ] Prueba también tigre y leopardo: ¿el relieve de rayas y manchas te gusta o sobra?
- [ ] Cambia a Anime: ¿el dibujo se ve plano, igual que antes?
- [ ] Exporta en Semirrealista: ¿el `.glb` lleva los bordes de las escamas un poco más oscuros?

### D19c — Botones de manchas, rayas y escamas

Abre el editor y ve a **Cuerpo › Piel › Manchas y rayas** (justo debajo de Tatuajes; se ve con los estilos Anime y
Semirrealista).

- [ ] Elige cada dibujo y mueve Tamaño, Irregularidad y Opacidad: ¿cambia al soltar la barra y no tarda demasiado?
- [ ] Quita «Desde la piel» y elige un color; vuelve a ponerlo y mueve Tono: ¿se entiende qué hace cada uno?
- [ ] Pulsa «Otro» varias veces: ¿cambia el reparto del dibujo?
- [ ] Apaga y enciende zonas y «Solo por encima»: ¿sale y se quita donde esperas?
- [ ] En Semirrealista, mueve Relieve: ¿se nota? (En Anime no debe cambiar nada.)
- [ ] Ctrl+Z tras cada cambio: ¿vuelve atrás de uno en uno?
- [ ] Guarda el personaje, ponlo en «Ninguno» y ábrelo: ¿vuelve el dibujo y los botones lo muestran?

### D20a — Piel transparente

Abre el editor y ve a **Cuerpo › Piel**: debajo de «Material» hay una barra nueva, **«Transparencia»** (a 0 de serie).
Ponte una prenda y un peinado largo para ver lo de detrás.

- [ ] Sube la barra poco a poco: ¿el cuerpo se va viendo a través (ropa, pelo y fondo de detrás) y a tope casi desaparece?
- [ ] Mira de frente y de espaldas, con los dos estilos: ¿se ve bien en ambos?
- [ ] Cruza un brazo delante del cuerpo (pose): ¿el brazo se ve igual de claro que el resto, sin zonas más oscuras?
- [ ] El contorno: ¿se desvanece con la piel y no salen rayas oscuras dentro del cuerpo? (Si lo prefieres siempre fuerte, dilo.)
- [ ] Los ojos, el iris, las cejas y las pestañas: ¿siguen opacos y bien? La prenda base pintada y el interior de la boca, ¿opacos?
- [ ] Con transparencia, el cuerpo no da sombra (ni en el suelo ni sobre la ropa): ¿te vale así?
- [ ] Elige «Cristal» en «Material»: ¿la barra salta a 0,85? Elige luego «Piedra»: ¿vuelve a 0?
- [ ] Ctrl+Z tras mover la barra: ¿vuelve atrás? «Restablecer acabado»: ¿vuelve a opaca?
- [ ] Guarda el personaje, abre otro y reabre el guardado: ¿sigue igual de transparente?
- [ ] Exporta el `.glb` y míralo en otro programa (Blender o un visor web): ¿la piel se ve transparente y la ropa opaca?

### D20b — Piel «Fantasma»

En **Cuerpo › Piel › Material**, el último es **«Fantasma»**.

- [ ] Elígelo: ¿la barra «Transparencia» salta a 0,6 y el cuerpo parece un fantasma (azulado, con el borde claro y un brillo suave)?
- [ ] Con piel clara y oscura, con ropa y pelo: ¿te gusta? (Color, borde y brillo se pueden ajustar.)
- [ ] Como material de una prenda o pieza: ¿se ve bien?
- [ ] Vuelve a «Piel normal»: ¿el cuerpo vuelve a ser opaco?

### D20c — Runas y venas que brillan

Abre el editor y ve a **Cuerpo › Piel › Runas y venas** (debajo de «Manchas y rayas»; con los estilos Anime y
Semirrealista). Para mirar el brillo, baja la luz de la escena.

- [ ] Elige **Venas** y luego **Runas**: ¿te gusta cómo se ven, en piel clara y oscura? ¿Las venas parecen venas y no un panal?
- [ ] Mueve Brillo, Tamaño e Irregularidad y cambia el color: ¿cambia al soltar y no tarda demasiado (las venas, ~1,8 s)?
- [ ] Pulsa «Otro»: ¿cambia el reparto? Apaga zonas y pon «Solo por encima»: ¿se quita donde esperas?
- [ ] Ponlas junto a rayas de tigre y un tatuaje: ¿se ven las tres cosas y el tatuaje no brilla?
- [ ] Con la prenda base puesta: ¿no brilla lo que tapa la prenda?
- [ ] Ctrl+Z tras cada cambio; guarda, pon «Ninguno» y abre: ¿vuelve?
- [ ] Exporta el `.glb` y míralo en otro visor: ¿brillan las venas o las runas?

### D2 — Piercings (PO.4a y PO.4b)

Pestaña **Acabado**, sección **Piercings** (justo debajo de «Tatuajes»).

- [ ] La sección se ve bien y cabe sin cortarse: lista, Añadir, Quitar, Tipo, Punto, Tamaño, Grosor, Giro, Color y «Espejo».
- [ ] Pongo un piercing de cada tipo (Aro, Bolita, Barra, Aro con bolita): ¿me gusta cómo se ven y que parezcan de metal?
- [ ] Pruebo los 11 puntos: lóbulo, hélix, ceja y aleta de la nariz (los dos lados), septum, labio y ombligo. ¿Está cada uno en su sitio? Mirar sobre todo la **aleta de la nariz** y el **septum** (la nariz anime es casi plana).
- [ ] El aro del lóbulo atraviesa la oreja y cuelga hacia abajo; la bolita queda pegada a la piel, sin hundirse ni flotar.
- [ ] Muevo Tamaño, Grosor y Giro y cambio el color: el piercing cambia al soltar la barra.
- [ ] «Espejo» pone otro igual en el otro lado.
- [ ] Cambio la cara (nariz al máximo, cabeza grande) y el cuerpo: los piercings siguen en su sitio.
- [ ] Pruebo una pose y las expresiones (sonrisa, boca abierta): el del labio se mueve con el labio.
- [ ] Deshacer quita el último cambio; un arrastre de una barra es un solo paso.
- [ ] Guardo el personaje, lo abro otra vez: los piercings vuelven igual.
- [ ] Exporto el `.glb` y lo abro en otro programa: los piercings salen y se mueven con el personaje.
- [ ] Todo lo anterior, en tema claro y en tema oscuro.

## Bloque 2 — Ojos, cara y boca

### F35 — Ojo en tres cuartos

Qué es: en la vista ¾ el iris se curvaba hacia dentro de la cara, como hundido. Ahora se dibuja recto.

- [ ] Pulso la vista ¾ (tecla 2) y acerco a la cara: el iris de los dos ojos se ve recto, sin curvarse ni hundirse.
- [ ] Lo mismo con Ojos › Tamaño al mínimo y al máximo (con el mínimo puede quedar una curva leve).
- [ ] De frente (tecla 1) los ojos se ven igual que antes.
- [ ] Giro despacio alrededor de la cabeza: el iris no salta ni se despega de los párpados.

### M2 — Ojos en el .glb (textura)

- [ ] En Cara y ojos pongo un iris azul con segundo color amarillo, pupila de gato y 3 brillos en el ojo izquierdo, y otro estilo en el derecho («Ojos iguales» apagado). Exporto. Fallo: error al exportar.
- [ ] Abro el `.glb` en Godot (proyecto vacío): cada ojo tiene su color, su anillo, su pupila y sus brillos, como en el editor. Fallo: un ojo sale con el iris rojo de serie, pupila redonda o sin brillos.
- [ ] Lo abro en Blender (vista de material): lo mismo. Fallo: ojo blanco, gris o con otra textura.
- [ ] La sombra del párpado de arriba y la humedad se ven parecidas al editor. Fallo: el ojo sale mucho más oscuro o claro que en el editor.
- [ ] Ya sé que en el `.glb` los brillos no siguen a la luz y el ojo mira siempre al frente (la mirada llega con el VRM, M2b): no es un fallo.

### M6 — Boca que se abre (hueso Jaw)

- [ ] Abro el editor y elijo la animación «Rango de movimiento»: el último movimiento, «Mandíbula: abrir», abre la boca hasta 30° y la cierra. Fallo: no se abre, se mueve el labio de arriba o la cabeza entera.
- [ ] Con la boca abierta, de frente y de lado: barbilla y labio de abajo bajan juntos; las mejillas y la papada se estiran sin pliegues raros. Fallo: picos, agujeros o piel que atraviesa el cuello.
- [ ] Lo mismo con un cuerpo mayor (60 años), uno bajo y uno muy alto. Fallo: se rompe en alguno.
- [ ] Con la boca cerrada, el personaje se ve igual que antes (cara, sombras, casquete). Fallo: cambia la luz de la barbilla o del cuello.
- [ ] Exporto el `.glb` y en Blender giro el hueso `Jaw` en modo pose: la boca se abre. Fallo: `Jaw` no mueve nada.
- [ ] Ya sé que dientes y lengua no están (pieza aparte, más adelante) y que el interior es oscuro (D58): no es un fallo.

### M7 — Ojos más extremos

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, personaje nuevo (cara anime), deslizadores de la zona Ojos (Tamaño, Alto, Inclinación, Separación).

- [ ] Tamaño al máximo: el ojo es mucho más grande (×1,35) y el iris crece con él. Fallo: el ojo atraviesa la ceja, la nariz o la sien, o la piel de alrededor hace picos.
- [ ] Alto al mínimo: ojo achinado, los párpados **tapan** el iris por arriba y por abajo; el centro del iris sigue redondo. Fallo: el iris sale achatado, o se ve blanco o iris fuera de los párpados.
- [ ] Inclinación a los dos extremos (±22°): ojo muy rasgado hacia arriba y hacia abajo. Fallo: la esquina de fuera se pliega o la línea del ojo se rompe.
- [ ] Separación al máximo: ojos claramente más separados. Fallo: la esquina de fuera hace un pico o se mete en la sien.
- [ ] Pestaña Cara y ojos › Iris › Tamaño al máximo (×1,6), con el ojo normal y con Tamaño al máximo. Fallo: el iris se corta raro o los brillos se salen.
- [ ] Varios a la vez (Tamaño máx. + Inclinación máx., Alto mín. + Separación máx.) y con Complexión, Músculo y Grasa en sus extremos. Fallo: piel que atraviesa o picos alrededor del ojo.
- [ ] Exporto el `.glb` con el ojo grande y achinado y lo abro en Godot o Blender: se ve como en el editor. Fallo: otra forma u otro iris.

### M5 — Expresiones y visemas

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, personaje nuevo (cara anime). En la barra de abajo, lista «Expresión» y, a su lado, el deslizador «Intensidad» (izquierda = normal, derecha = extremo). Las recetas se retocan en `blender/expresiones.json` (y se regeneran los datos).

- [ ] Alegría, Enfado, Tristeza y Sorpresa al 100 % y al 50 %: se reconoce cada una; cejas, comisuras y párpados se mueven. Fallo: piel que atraviesa, picos, o la ceja se queda quieta.
- [ ] Parpadeo y guiños: el ojo se cierra en una línea, el párpado **tapa** el iris (no se ve iris ni blanco por encima). Fallo: iris o blanco asomando, esquinas con picos o arrugas raras.
- [ ] Vocales A, I, U, E, O: la boca se abre con la mandíbula (A la que más), I/E más anchas, U/O redondas y algo adelantadas; el interior se ve oscuro. Fallo: el labio atraviesa el interior o la barbilla se deforma.
- [ ] Con Ojos en sus extremos (Tamaño, Alto al mínimo, Inclinación, Separación): el parpadeo sigue cerrando y las expresiones no rompen el ojo.
- [ ] Pelo, cejas y pestañas se mueven con la cara (con un peinado puesto, Sorpresa al 100 %). Fallo: la ceja o el flequillo se quedan atrás o atraviesan.
- [ ] Exporto el `.glb` y lo abro en Godot o Blender: lleva las 11 formas (happy, angry, sad, surprised, blinkLeft, blinkRight, aa, ih, ou, ee, oh) a 0, y a 1 se ven como en el editor (la boca se abre sin girar el hueso).

### F61 — Bolsa de la boca que no cruza el labio

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, personaje nuevo (cara anime). Solo cambia el interior de la boca (la piel que se ve, igual).

- [ ] Cuerpo bajo (Altura al mínimo), «Rango de movimiento» › «Mandíbula: abrir»: el interior se ve oscuro y liso. Fallo: piel clara o picos que asoman detrás de los labios.
- [ ] Lo mismo con 60 años, fuerte, alto y delgada, y con la Nariz anime puesta.
- [ ] Vocales A y O (lista «Expresión»): el interior de la boca, oscuro y sin manchas. Fallo: trozos de piel atravesando.

### F62 — Piel del ojo que no se cruza en otros cuerpos

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, personaje nuevo (cara anime). Cambia la bolsa del ojo y la piel de alrededor (hasta 0,7 mm) solo con Complexión, Músculo+Grasa bajos y Cabeza › Ancho / Alto.

- [ ] Complexión al máximo: el ojo limpio, sin pliegues ni piel que asome dentro del ojo. Fallo: picos o manchas oscuras en el blanco del ojo.
- [ ] Cabeza › Ancho al mínimo y al máximo, y Cabeza › Alto al mínimo: lo mismo. (Ancho al mínimo aún deja algún cruce pequeño medido: mirar la esquina de dentro.)
- [ ] Con Complexión al máximo, parpadeo y expresiones (lista «Expresión»): los párpados cierran como en el cuerpo neutro.
- [ ] Comparado con antes, la zona del ojo de un cuerpo masculino no ha perdido forma (cambio de hasta 0,7 mm).

### M42 — Delineado de abajo y rabillo

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, estilo anime, Acabado › Maquillaje de ojos: barras «Delineado de abajo», «Rabillo del delineado» y «Subida del rabillo».

- [ ] Sin tocarlas, ¿los ojos se ven igual que antes?
- [ ] ¿«Delineado de abajo» engorda la línea de abajo sin cortes ni escalones, también al máximo?
- [ ] ¿El rabillo sale de la esquina de fuera hacia la sien, con forma de punta anime, y se alarga con su barra?
- [ ] ¿«Subida del rabillo» lo sube y lo baja bien? ¿Con 0 queda bien el ángulo de serie?
- [ ] ¿Los dos ojos iguales, y sigue bien al parpadear y con expresiones?
- [ ] ¿En el `.glb` exportado se ven igual el delineado de abajo y el rabillo?

### F81 — El parpadeo cierra con otras cabezas

- [ ] Preset anime, barra › Expresión «Parpadeo»: el ojo cierra igual que antes.
- [ ] Con «Parpadeo» puesto, Cara › «Cuenca plana» a 0: el ojo sigue cerrado (antes quedaba abierto 7 mm).
- [ ] Igual con Cabeza › «Alto» a 0 y a 1, Cabeza › «Ancho» a 0 y a 1, y Global › «Complexión» a 0 y a 1.
- [ ] Mezcla difícil: «Cuenca plana» 0,3 + Ojos › «Inclinación» 0 + Cabeza › «Tamaño» 0,9: puede quedar una rendija (en cuerpos al azar, hasta 3,2 mm). ¿Se acepta?
- [ ] Guiños izquierdo y derecho, y el parpadeo automático (Ajustes › «Parpadeo y ojos con vida»), con esas cabezas.

### F82 — Capturas sin parpadeo

- [ ] Abrir el editor: el parpadeo automático sigue funcionando como antes (Ajustes › «Parpadeo y ojos con vida»).
- [ ] Ninguna prueba visual cambia de resultado salvo ser más estable (sin cambios de aspecto).

### F85 — Invertidos fuera de la raja del ojo

- [ ] Preset anime, barra › Expresión «Parpadeo», «Alegría», «Sorpresa» y «Tristeza»: igual que antes (la cara anime no cambia).
- [ ] «Parpadeo» con Global › «Complexión» a 1, Cabeza › «Alto» a 0 y Cabeza › «Ancho» a 0: la piel justo encima y debajo del ojo cerrado, en las esquinas, ya no se queda quieta ni hace pico (era donde más cambia, hasta 5,3 mm).
- [ ] Lo que queda (aceptado; casos medidos): «Parpadeo» con «Complexión» a 1 (esquinas del ojo cerrado, pliegue fino); con Cara › «Boca anime» a 0: «Alegría» y «Sorpresa» (comisuras) y las vocales (comisura); «Alegría» con Cabeza › «Alto» a 0; «Enfado» solo sale en mezclas al azar (ceja). ¿Se nota el pliegue o el pico?

### F87 — `probar_expresiones.py` en verde

- [ ] Nada visual: solo cambia la prueba de Blender (la raja del ojo cerrado no cuenta, como en la de Godot). Si quieres, mira «Parpadeo» en el preset anime: igual que antes.

### M67 — Ojo plano también en el `.glb`

Qué es: el blanco del ojo ya no es un cuenco (ahora es plano de arriba abajo, ~1 mm más adelante en el centro), así que
el iris del `.glb` no se curva hacia dentro en ¾. Cómo verlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`,
exportar el personaje a `.glb` y abrirlo en otro visor (Blender, o importarlo en un proyecto de Godot).

- [ ] En el `.glb`, vista ¾ y cerca de la cara: ¿el iris de los dos ojos se ve recto, sin hundirse?
- [ ] En el `.glb`, de frente: ¿los ojos se ven como antes (el blanco no parece hinchado ni con escalón en el borde)?
- [ ] Parpadeo cerrado (`blinkLeft`, `blinkRight`, o `blink` a 1): ¿no asoma nada blanco por el párpado?
- [ ] Parpadeo a medias (0,5 y 0,75) y con Ojos › Alto al mínimo: ¿el blanco queda detrás del párpado y las líneas
  (delineado, pestañas, pliegue) siguen pegadas al ojo?
- [ ] En el editor, vista ¾ (tecla 2): el ojo se ve igual o mejor que antes.
- [ ] Brillos del ojo (el grande y el punto), de frente y en ¾, en el editor y en el `.glb`: ¿siguen dentro del iris y
  no se confunden con el blanco? (Los brillos no se han movido; solo cambió cómo los mide `probar_iris`.)
- [ ] Límites provisionales de `probar_ojo_tres_cuartos` como en el `.glb`: 0,7 % neutro y 3,9 % el peor (medido 0,62 y 3,88).


### M68 — Dientes

Pestaña **Accesorios**, pieza «Dientes» (pack `claude_dientes`). Los colmillos no están (pendientes).

- [ ] Boca cerrada: los dientes no se ven.
- [ ] Abro la boca con las visemas (aa, oh…) y las expresiones: los de arriba siguen a la cabeza y los de abajo a la mandíbula.
- [ ] Estilo anime: arcada lisa; semirrealista: dientes separados. Al cambiar de estilo con la pieza puesta, no pierden su color.
- [ ] Con labios grandes, ningún diente atraviesa los labios.
- [ ] Guardo, reabro y exporto el `.glb`: los dientes siguen y se mueven con la boca.

## Bloque 3 — Cuerpo y medidas

### F5 — Medidas en cm

- [ ] En la barra de abajo, junto a la altura y las cabezas, aparece «envergadura … cm · pierna … cm · hombros … cm». ¿Se lee bien y cabe sin cortarse?
- [ ] Muevo el deslizador de Altura, el de brazos, el de piernas y el de hombros: los números cambian al soltarlos.
- [ ] Las cifras me parecen razonables para el personaje (la envergadura es parecida a la altura).
- [ ] Todo lo anterior, en tema claro y en tema oscuro.

### F6 — Aleatorio con candados

- [ ] En la pestaña **Zonas** (panel izquierdo), cada zona tiene una casilla «Fijar» a la derecha y, bajo la lista, un deslizador «Atrevimiento» y el botón «Repetir tirada». ¿Se ven bien y caben sin cortarse?
- [ ] Marco «Fijar» en Brazos y pulso Aleatorio (pestaña Género): los brazos se quedan como estaban y el resto cambia.
- [ ] Bajo el Atrevimiento a casi 0 y pulso Aleatorio: casi no cambia nada; con el deslizador a tope, el cambio es grande.
- [ ] Pulso Aleatorio, toco algo a mano y pulso «Repetir tirada»: vuelve la misma tirada de antes. Al principio el botón está apagado.
- [ ] Todo lo anterior, en tema claro y en tema oscuro.
- Decisiones mías para confirmar: puse los candados y el atrevimiento en la pestaña Zonas (no en Género, donde está el botón Aleatorio) y no hay candado en la cara ni en las zonas que el azar ya no toca.

### F8 — Código de personaje

- [ ] En la barra de arriba, justo después de «Guardar…», hay dos botones nuevos: «Copiar código» y «Pegar código». Se ven bien en tema claro y en oscuro.
- [ ] Cambio el personaje (altura, músculo, una pieza con color) y pulso «Copiar código»: sale un aviso con la cantidad de caracteres. Lo pego en un bloc de notas: es una línea corta que empieza por GM1:.
- [ ] Cambio muchas cosas del personaje y pulso «Pegar código»: sale «¿Sustituir el personaje actual por el del código?». Con Cancelar no cambia nada; con Sustituir vuelve el personaje de cuando copié (mismos deslizadores, misma pieza y color), sin nombre y con el punto de «cambios sin guardar».
- [ ] Copio algo cualquiera (una frase) y pulso «Pegar código»: sale un aviso claro de que no es un código, sin preguntar, y el personaje no cambia.

### F10 — Simetría relativa

Qué es: con la simetría normal, el otro lado **copia** el valor (izq. 60, der. 50, subo la izq. a 70 → der. 70). Con «Mantener la diferencia», el otro lado **sube lo mismo** (der. 60) y se conserva la asimetría que ya tenía el personaje (un brazo más musculado, un hombro más alto…).

- [ ] En la pestaña del cuerpo, justo debajo de «Simetría», hay una casilla nueva «Mantener la diferencia». Está apagada al empezar y se ve gris (no se puede marcar) si «Simetría» está desmarcada.
- [ ] Con «Simetría» marcada y la casilla nueva apagada, todo va como siempre: una sola fila por par (con ⇆) y el otro lado copia el valor.
- [ ] Marco «Mantener la diferencia»: ahora cada par muestra sus dos filas (izq. y der.). Pongo la mano izquierda en 60 y la derecha en 50 (con Simetría desmarcada), vuelvo a marcar Simetría y la casilla, y subo la izquierda a 70: la derecha pasa a 60 sola.
- [ ] Si subo un lado hasta el tope, el otro se queda en su tope (0 o 100) sin pasarse. Con Deshacer (una vez) vuelven los dos lados a como estaban.
- [ ] Desmarco «Mantener la diferencia» con los lados distintos: sale el aviso de siempre (Mantener como está / Igualar a la izquierda / a la derecha) y vuelve una sola fila por par.

### F18 — Más medidas

Qué es: la barra de abajo dice ahora también la cintura en cm y el volumen del cuerpo en litros.

- [ ] En la barra de abajo veo «cintura … cm · volumen … L» después de hombros, y el volumen es del orden de 50–60 L con el cuerpo de partida.
- [ ] Subo Cintura › Ancho y, al soltar el deslizador, el número de cintura sube.
- [ ] Subo Grasa o Altura y el volumen sube; los bajo y baja.
- [ ] Muevo un deslizador de continuo: la ventana no se traba al soltar.

### F24 — Texto a personaje

Qué es: en la pestaña «Zonas» (panel izquierdo), bajo «Repetir tirada», hay un campo «Describir» con el botón «Aplicar». Escribes una frase corta y el personaje cambia. Ctrl+Z deshace el cuerpo.

- [ ] Escribo «mujer muy alta y delgada» y pulso Aplicar: el cuerpo pasa a femenino, más alto y delgado.
- [ ] Escribo «hombre musculoso con cuernos y pelo largo»: aparece el cuerpo masculino fuerte, con cuernos y pelo largo.
- [ ] Escribo «orco» (y luego «elfo»): se ve un cuerpo grande y verde, y luego uno esbelto con orejas puntiagudas.
- [ ] Escribo «alto con zorpiflor»: el cuerpo cambia y debajo sale un aviso «No entiendo: zorpiflor».
- [ ] Marco «Fijar» en una zona (por ejemplo Global), escribo «alto» y pulso Aplicar: no cambia y avisa de que está fijada.

### M30 — Pulgar y dedos de los pies

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Cuerpo: zona **Dedos** (barra «Pulgar») y zona **Pies** (barra «Dedos»).

- [ ] Pulgar al mínimo y al máximo, mano abierta y en el estudio de poses: ¿se ve natural la base del pulgar (la palma)?
- [ ] Dedos de los pies al mínimo y al máximo, descalzo y con zapatos: ¿se ven bien? (al máximo bajan 1,5 mm del suelo; Tamaño del pie ya baja 13,8 mm)
- [ ] Sin Simetría, un lado distinto del otro: ¿se nota bien la diferencia?
- [ ] Ctrl+Z tras mover cada una: ¿vuelve al valor anterior?

### M30b — Orejas de elfo y forma del pie

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Cuerpo: zonas **Orejas** y **Pies**.

- [ ] Oreja de elfo larga y caída: Elfo a la derecha, con Forma puntiaguda, Tamaño y Despegadas: ¿parece de elfo de anime?
- [ ] Elfo a la izquierda (punta alzada): ¿se ve bien? ¿Se estira demasiado la piel de la punta?
- [ ] Orejas › Altura e Inclinación al mínimo y al máximo: ¿bien, y sin tapar el pelo raro?
- [ ] Pies › Ancho y Largo (sin Simetría, un lado distinto) y Tobillo, descalzo y con zapatos: ¿se ven naturales?
- [ ] Al azar y exportar a `.glb`: ¿las orejas y los pies salen como en el editor?

### M45 — Hombros de la mujer musculada

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`. Global › «Complexión» a 0 (mujer), «Músculo» a 1
y «Grasa» a 1; Hombros › «Altura» a 0 (hombros abajo del todo). Mirar el lado del hombro, junto a la axila.

- [ ] Ya no hay pico ni pliegue en el lado del hombro (cambian 4 vértices por lado, como mucho 2,6 mm).
- [ ] Con «Altura» a 1 y con el cuerpo de serie, los hombros igual que antes.

### M46 — Caché del mapa del cuerpo por especie

Sin cambio visual: solo velocidad al poner prendas con mapa. Abre el editor y pon una prenda con mapa (p. ej. la sudadera).

- [ ] La prenda sigue al cuerpo como antes al mover deslizadores.
- [ ] No hay avisos nuevos en la consola al ponerla.

### D14 — Hueso largo y hueso grueso

En **Cuerpo › Brazos** y **Cuerpo › Piernas** hay dos barras nuevas: **«Hueso largo»** y **«Hueso grueso»**, una por lado.

- [ ] «Hueso largo» a tope y a cero en brazos y piernas: ¿el brazo o la pierna se alarga o se acorta sin que la mano o el pie cambien de tamaño, y se ve bien?
- [ ] «Hueso grueso» a tope y a cero: ¿el brazo o la pierna engorda o adelgaza con buena forma (hombro, codo, rodilla, entrepierna)?
- [ ] Sin Simetría, un brazo largo y el otro corto (o una pierna): ¿se ve como esperas?
- [ ] Con ropa ceñida puesta: ¿la ropa sigue al brazo y a la pierna?
- [ ] Prueba una animación (caminar, atacar) con brazos y piernas extremos: ¿se mueve bien, sin deformarse?
- [ ] Exporta el `.glb` con valores extremos y ábrelo en otro programa: ¿sale igual que en el editor?
- [ ] ¿Los recorridos te parecen bien? (largo de ×0,7 a ×1,3; grosor de brazos de ×0,7 a ×1,6 y de piernas de ×0,75 a ×1,4)

### D14b — Pies en el suelo en el editor

- [ ] Piernas › «Largo» a tope y a cero, Altura a tope y a cero, y las barras nuevas: ¿los pies se quedan siempre en el suelo (ni hundidos ni en el aire)?
- [ ] Con una pierna más larga que la otra: ¿apoya la larga y la corta queda un poco en el aire?

## Bloque 4 — Pelo

### F12 — Física por peinado

Qué es: cada peinado puede moverse a su manera (cada uno con su arrastre) y el pelo largo se mete menos en la cabeza, el cuello, los hombros y la espalda.

- [ ] Con «Pelo largo», quieta y sin animación, el pelo no se mueve solo ni tiembla.
- [ ] Con «Pelo largo» y la animación de atacar o correr: los mechones de delante ya no se meten en la cabeza ni en la cara (o mucho menos que antes).
- [ ] Con el pelo largo y las poses del estudio (giro de tronco, sentadilla, brazos arriba): el pelo no atraviesa la espalda ni lo alto de los hombros.
- [ ] El pelo largo ya no se meten en el brazo al correr o mover los brazos.
- [ ] Exporto con «Pelo largo» puesto y abro el `.tscn` que sale al lado del `.glb` en un proyecto de Godot: el pelo se mueve igual de frenado que en el editor.
- [ ] Un peinado corto (media melena) se mueve igual que antes.

### F15 — Gorra ajustada

Qué es: la gorra plana «ajustada» está pensada para cabezas sin pelo o rapadas; queda casi pegada al cráneo.

- [ ] En la pestaña Accesorios elijo «Gorra plana ajustada». Con una cabeza sin peinado (o rapada) se ve pegada a la cabeza, sin dejar un hueco grande.
- [ ] Giro alrededor de la cabeza: la gorra no se mete en la cabeza ni deja ver la piel a través de la tela, y no flota por ningún lado.
- [ ] Miro las orejas y la frente: la gorra no las tapa de forma rara ni las atraviesa; la banda queda por encima de las orejas.
- [ ] Muevo «Cabeza: Tamaño» a más grande y a más pequeña: la gorra acompaña a la cabeza y sigue ajustada (con la más grande se separa un poco más, es normal).
- [ ] Con «Gorra plana ajustada: monograma GM» se ve la GM en relieve delante. Aviso: con un peinado puesto el pelo asoma a través de esta gorra (para eso está la holgada).

### F33 — Pelo exportado en un proyecto vacío

Qué es: personajes ya exportados (pelo largo) metidos en un Godot vacío, ya con el arreglo F33b. Abre la carpeta `/tmp/claude-1000/s/312808523137/scratchpad/f33/vacio` con Godot (`godot --path <esa carpeta>`) y abre `heroe.tscn` de cada subcarpeta; ponle una animación o mueve la cabeza/el tronco con el esqueleto y ejecuta la escena (en el editor sin ejecutar, el pelo no se mueve: es normal).

- [ ] Hago lo mismo con `long01/heroe.tscn` y `long01_bonemap/heroe.tscn`: el pelo largo se mueve como en el editor (al girar la cabeza, algo menos: ver F52) y no atraviesa el cuerpo de forma rara.

### F52 — Pelo exportado como en el editor

- [ ] En el editor pongo el peinado long01 y exporto (`heroe.glb`, `heroe.tres`, `heroe.tscn`). Fallo: falta la `.tscn` o sale un error.
- [ ] Copio la carpeta a un proyecto de Godot vacío, abro `heroe.tscn` y doy a play: abre sin errores y el pelo cae quieto por la espalda. Fallo: avisos, o el pelo se mueve solo o salta al empezar.
- [ ] Giro la cabeza (o el tronco) del personaje con un script o en la animación: el pelo se queda atrás y vuelve, como en el editor con el mismo giro. Fallo: se queda pegado a la cabeza, se queda mucho menos atrás que en el editor o atraviesa la espalda.

### M22 — Pelo de varios colores

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Pelo; pon un peinado y pulsa «Colores ▸».

- [ ] Puntas: ¿la raíz conserva el color del pelo y las puntas llevan el segundo? ¿«Dónde» mueve el cambio de la raíz a la punta?
- [ ] Degradado: ¿se ve un paso suave de un color a otro a lo largo del pelo? ¿«Suavidad» lo alarga?
- [ ] Mechas: ¿se ven mechas de otro color alrededor de la cabeza? ¿Queda bien la coronilla, donde se juntan?
- [ ] En un peinado corto, uno largo y uno de Quaternius: ¿la raíz y la punta caen donde se espera?
- [ ] Ctrl+Z deshace cada cambio (un arrastre, un paso); guardar y abrir lo conserva.
- [ ] El `.glb` exportado, abierto en otro programa: ¿se ve igual (el borde, algo más suave según la malla)?

### M44 — Pelo con la cabeza muy grande en el .glb

- [ ] Cabeza › Tamaño al máximo (×2,5) con bob02, long01 y hair_long (Quaternius): exportar y abrir el `.glb`; la nuca y las puntas ya no se meten en hombros y brazos más que en el editor (en pose T los hombros suben y el pelo que los toca sube con ellos).
- [ ] Con la cabeza a ×1 y long01 (pelo apoyado en los hombros): en el `.glb` el pelo sube con los hombros; ¿se ve bien o se dobla raro?
- [ ] «Probar huesos» con la cabeza a ×2,5: igual que el `.glb`.

### F49 — Mezcla de animaciones y pelo al atacar

- [ ] Pongo el peinado long01, Animación «Reposo» y luego «Atacar»: el cuerpo pasa a la pose del ataque en un cuarto de segundo, sin saltar. Fallo: salta de golpe o tarda mucho.
- [ ] Vuelvo a «Reposo»: pasa suave y el pelo no sale disparado. Fallo: el pelo da un latigazo o se queda hacia atrás al acabar.
- [ ] Durante el golpe el pelo largo aún puede entrar en la piel (medido: long01 27 mm). Anoto si se nota mucho: es lo que falta decidir.
- [ ] De un clip a una pose fija o a «Sin animación» cambia al momento, como antes. Fallo: algo raro al cambiar.

### M65 — Peinados de OverScore

Qué es: 16 peinados nuevos (pack «Peinados OverScore»), para que elijas con cuáles te quedas; los que no, se quitan.
Cómo abrirlo: `(ulimit -v 8000000; godot --path godot)`, pestaña Pelo. En cada uno mira: que gire la cabeza (y la
cámara alrededor) sin que la piel asome a través del pelo ni el pelo flote; que se vean mechones; que se mueva bien con
la animación de correr o atacar (los cortos casi quietos; coletas y trenza más sueltas), y con otro color.

- [ ] Flequillo sobre los ojos: ¿te lo quedas? (y al parpadear, ¿el flequillo se queda quieto?)
- [ ] Flequillo cortina: ¿te lo quedas?
- [ ] Flequillo tapando un ojo: ¿te lo quedas?
- [ ] Dos moños: ¿te lo quedas?
- [ ] Medio recogido con moño: ¿te lo quedas?
- [ ] Moño pulido: ¿te lo quedas?
- [ ] Coleta alta: ¿te lo quedas?
- [ ] Coleta larga: ¿te lo quedas?
- [ ] Coleta baja: ¿te lo quedas?
- [ ] Coletas: ¿te lo quedas?
- [ ] Corte pixie: ¿te lo quedas?
- [ ] Corto a capas: ¿te lo quedas?
- [ ] Melena bob recta: ¿te lo quedas?
- [ ] Largo liso a capas: ¿te lo quedas?
- [ ] Largo ondulado: ¿te lo quedas?
- [ ] Trenza: ¿te lo quedas?
- [ ] Mechones: ¿se ven poco, bien o demasiado? En la coronilla se juntan en un remolino: ¿queda bien?
- [ ] Orejas › Altura al máximo con un peinado que las tape: ¿el pelo se deforma raro?

### M63 — Texturas de los peinados Quaternius

Pestaña **Pelo**, los 5 peinados de Quaternius.

- [ ] Se ven los mechones (su textura), teñidos del color de pelo que elijo; pruebo varios colores.
- [ ] En anime y en semirrealista; también con el pelo de dos colores.
- [ ] ¿Los mechones se notan lo justo? (si se ven poco o demasiado, se cambia el contraste).
- [ ] Exporto el `.glb`: el peinado lleva su textura como en el editor.

## Bloque 5 — Ropa, piezas y física

### M14 — Borrar la piel tapada al exportar

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, ponerle la **Malla de cuerpo completo** (u otra prenda con máscara), «Exportar .glb» con la casilla «Borrar la piel tapada» marcada y otra vez sin marcar (otro nombre). Abrir los dos `.glb` en Blender o en un proyecto de Godot. Ya exportados por la prueba: `pruebas/fase_3/salida/piel_tapada/con.glb` y `sin.glb`.

- [ ] La casilla viene apagada. Al activarla: ¿el personaje se ve igual que en el editor, sin piel que asome por la ropa en reposo?
- [ ] Al activarla con una prenda semitransparente (Material → Transparencia): ¿la piel bajo esa prenda sigue entera?
- [ ] Ocultando la prenda en Blender: ¿falta piel solo bajo la ropa? ¿Cara, manos, cuello y bordes de la prenda siguen con piel?
- [ ] Animándolo (o en poses de rango de movimiento): ¿se ve algún agujero en axilas, ingles, codos o rodillas?
- [ ] Expresiones (formas `happy`, `aa`…) y la boca abierta con `Jaw`: ¿siguen igual?
- [ ] Sin la casilla: ¿el `.glb` es como antes (piel entera)?


### M15 — Largo de manga, pernera y falda

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Ropa, poner la **Malla de cuerpo completo**, el **Vestido negro con mangas campana** o el **Cargo futurista**, y «Largo ▸» (recorta al soltar el deslizador). Ya exportado por la prueba: `pruebas/fase_3/salida/largo_prendas/corta.glb` (malla de cuerpo con manga y pernera a 0,3).

- [ ] ¿El borde cortado se ve limpio y recto (sin dientes ni tela estirada), en manga, pernera y falda?
- [ ] Con la manga muy corta (deslizador a 0), ¿el borde junto al hombro se ve bien?
- [ ] ¿La piel que la prenda deja a la vista se ve entera (sin agujeros junto al borde)?
- [ ] Por dentro del borde se ve el brazo o la pierna (la tela tiene una cara): ¿vale así o quieres dobladillo?
- [ ] Con el deslizador a la derecha, ¿la prenda está igual que antes?
- [ ] Guardar el proyecto, abrirlo: ¿sale con el mismo largo? ¿Y el `.glb` exportado (con y sin «Borrar la piel tapada»)?
- [ ] ¿Tarda demasiado al soltar el deslizador con el vestido (~0,9 s)?
- [ ] ¿Falta el largo en alguna prenda que lo quieras (lista en la ficha §6)?

### M16 — Deshacer con piezas

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestañas Ropa, Pelo y Accesorios; Ctrl+Z deshace, Ctrl+Y rehace.

- [ ] Poner una prenda y Ctrl+Z: ¿se quita? Ctrl+Y: ¿vuelve?
- [ ] Quitar una prenda con color propio y Ctrl+Z: ¿vuelve con su color y sus zonas?
- [ ] Cambiar un largo (manga, pernera o falda) y Ctrl+Z: ¿vuelve al largo anterior?
- [ ] Mover un accesorio, quitarlo y Ctrl+Z: ¿vuelve justo a su sitio?
- [ ] Lo mismo con un peinado: ¿se pone y se quita bien?
- [ ] ¿Tarda demasiado al deshacer el quitado de una prenda grande (~1 s el vestido)?

### M17 — Assets con deslizadores

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Accesorios; pon una pieza y pulsa «Ajustar ▸».

- [ ] Alas demoníacas: con Tamaño al máximo y al mínimo, ¿siguen pegadas a la espalda?
- [ ] Nueve colas y cola de tiburón: ¿Altura y Delante/detrás las dejan bien puestas en la cadera?
- [ ] Tentáculos de la espalda: ¿se ven bien grandes y pequeños, y al animar?
- [ ] ¿Los límites de cada deslizador son razonables (ni se quedan cortos ni sacan la pieza del cuerpo)?
- [ ] Ctrl+Z deshace cada cambio; guardar y abrir el proyecto lo conserva; el `.glb` exportado sale igual.

### M72 — Deshacer color y sitio de piezas

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestañas Ropa y Accesorios; Ctrl+Z deshace, Ctrl+Y rehace.

- [ ] Cambiar el color de una prenda puesta (arrastrando por el selector) y Ctrl+Z: ¿vuelve al color anterior de una vez?
- [ ] Cambiar el color o el material de una zona (Zonas ▸) y Ctrl+Z: ¿vuelve? ¿el selector enseña el color de antes?
- [ ] Colocar un accesorio: arrastrar el gizmo (mover, girar, escalar) y Ctrl+Z: ¿vuelve justo a su sitio con un solo Ctrl+Z por arrastre?
- [ ] Cambiar su hueso o pulsar «Restablecer» y Ctrl+Z: ¿vuelve? ¿el desplegable de hueso lo refleja?
- [ ] «Ajustar ▸» (alas, colas): Ctrl+Z y Ctrl+Y siguen bien.

- [ ] F69: en una pieza importada con colores propios (Accesorios), elegir un color y Ctrl+Z: ¿vuelve cada parte a su color?
### M27 — Texturas en la ropa

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, botón **Materiales**, elegir un material y abrir «Más ▸» (al final: Textura, Fuerza y Tamaño de la textura).

- [ ] Trama de tela, metal rayado y escamas en la esfera y en el casco felino de la vista previa: ¿se reconoce cada una?
- [ ] Fuerza y tamaño de 0 a 1: ¿el tamaño de serie (0,2) y el rango te parecen bien en una prenda?
- [ ] Guardar el material (crea «(mío)»), ponerlo en una zona de una prenda o accesorio: ¿se ve igual en el personaje, de frente y de lado, en anime y en semirrealista?
- [ ] Rayado sobre Metal y escamas sobre Cuero: ¿siguen leyéndose como metal y cuero?
- [ ] En el estudio de poses, al animar: ¿se nota que el dibujo resbala por la pieza? (se calcula desde la malla, como el pelaje)
- [ ] Desde M27b el dibujo sale en el `.glb` de las piezas con UV (sección M27b).

### M27b — La textura de la ropa en el `.glb`

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, poner una prenda (p. ej. el body con arnés o la
falda plisada), darle a una zona un material propio con Textura (Materiales › «Más ▸») y exportar (Ctrl + E). Abrir el
`.glb` en Blender o en otro visor glTF.

- [ ] ¿Se ve la trama, el rayado o las escamas en el `.glb` como en el editor (tamaño y fuerza)?
- [ ] Con el color de la zona cambiado: ¿el dibujo sigue igual y solo cambia el color?
- [ ] Casco felino o botas: ¿molestan las partes donde las UV se pisan (dibujo de otra fase o de otra zona)? (idea M27c)
- [ ] La costura de detrás (donde se cierra el cilindro): ¿se nota una franja?
- [ ] Sabido: escudos y objetos no tienen UV y salen sin dibujo.

### M27c — UV sin solapes en los generadores

Packs regenerados (+41 % en total; la máscara de gas, borrada): **ya se puede probar a mano**. Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, poner el casco felino v2 o las
botas futuristas (también el leotardo negro o la sudadera con capucha), darle a una zona Textura (Materiales › «Más ▸»:
trama o escamas) y exportar (Ctrl + E). Abrir el `.glb` en Blender o en otro visor glTF.

- [ ] Casco felino, botas, leotardo, sudadera: ¿el dibujo del `.glb` sale igual que en el editor en todas partes (forro, cara de fuera, sisa, los dos zapatos)?
- [ ] ¿Ya no hay franja en la costura de detrás?
- [ ] ¿Se nota que el dibujo es algo más basto que antes (~1,1-1,5 mm por píxel)?

### M33 — Piezas que crecen

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`. Accesorios › poner una pieza de «Piezas que crecen (pruebas)» › «Ajustar ▸».

- [ ] Cuernos: ¿el deslizador Largo los alarga desde la frente sin moverlos de sitio?
- [ ] Púas (nuca), placas (hombros) y cristales (espalda baja): ¿salen bien pegadas al cuerpo y el Largo las estira hacia fuera?
- [ ] Largo al máximo (2) y al mínimo (0,5): ¿se ven bien, o prefieres otros límites? (provisionales)
- [ ] Con Largo y Tamaño, animar el personaje: ¿siguen al cuerpo?
- [ ] Exportar (Ctrl + E): ¿el `.glb` lleva el largo elegido?
- [ ] Sabido: las formas de muestra son sencillas (sin UV) y el eje del Largo es de la raíz a la media de la pieza.

### M71a — Dobladillo al acortar una prenda

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Ropa, poner la **Malla de cuerpo completo** o el **Vestido negro con mangas campana**, «Largo ▸», bajar manga, pernera o falda y marcar «Dobladillo».

- [ ] Mirando dentro de la manga, la pernera o la falda: ¿se ve la tela por dentro (3 cm) en vez del brazo, la pierna o el hueco?
- [ ] ¿Se ve una raya oscura (contorno) justo dentro del borde? ¿Molesta?
- [ ] ¿Quieres que el borde tenga grosor (hoy es igual de fino que sin dobladillo)? ¿Es buen ancho 3 cm (`HEM_WIDTH`, provisional)?
- [ ] Desmarcarlo: ¿la prenda queda como sin dobladillo? Guardar, abrir y Deshacer: ¿lo conservan?
- [ ] Con el vestido, ¿tarda demasiado al soltar el deslizador con dobladillo (~1,7 s)?

### M71b — Alargar más que la prenda

Largo de 0 a 2 en «Largo ▾» (a 2: tobillo o muñeca). Ninguna manga de hoy se alarga: ya llegan a la muñeca (lo previsto).

- [ ] `vestido_mangas_2` y `vestido_mangas_4`: falda a 1,5 y a 2 (cae recta hasta el tobillo; bajo con su grosor)
- [ ] `cargo_futurista` y `cargo_tactico`: pernera a 2 (sigue a la pierna hasta el tobillo)
- [ ] `mallas_franja`, `mallas_tecno` y `mono_rosa`: pernera a 2
- [ ] `traje_futurista` y `traje_plumas`: pernera a 2
- [ ] `female_casualsuit01` y `female_sportsuit01`: pernera a 2
- [ ] `vestido_mangas`: falda a 2 (solo 2 cm)
- [ ] Unión entre la tela original y la parte nueva: salto de sombra o de color; textura estirada en la parte nueva
- [ ] Con varios cuerpos (Peso, Altura, niño, adulto): la parte nueva sigue al cuerpo y no lo atraviesa
- [ ] Animando o en pose: la falda larga se parte entre las piernas (lleva pesos de pierna)
- [ ] Manga a 2 en cualquier prenda: no cambia nada
- [ ] Combinado: falda a 2 y manga a 0,5, con y sin dobladillo
- [ ] El `.glb` exportado lleva la prenda alargada

### D6a — Física en colas y tentáculos

Pestaña **Accesorios**: pongo la cola de tiburón, las colas kitsune o los tentáculos, y en la pose elijo una animación (por ejemplo «caminar»).

- [ ] Al andar, la cola y los tentáculos se balancean solos. ¿Me gusta cuánto se mueven? (Los tentáculos llegan a apartarse unos 22 cm.)
- [ ] El movimiento es suave, sin saltos ni temblores, y la punta se mueve más que la raíz.
- [ ] No se meten dentro del cuerpo ni de las piernas.
- [ ] Quietos, en reposo, se ven exactamente igual que antes.
- [ ] Cambio la altura, las caderas, y Tamaño/Alto/Adelante de la cola: sigue bien puesta y se sigue moviendo bien.
- [ ] Con pelo largo y una cola a la vez, los dos se mueven; quito el pelo y la cola sigue funcionando.
- [ ] Exporto: el `.tscn` abierto en Godot mueve la cola al animar, como el pelo.

### D6b — Física en faldas y vestidos

Me pongo la falda plisada, la falda neos o los vestidos 1, 2 y 4, y en la pose elijo una animación (caminar, correr, atacar, sentarse).

- [ ] Al andar, la falda se balancea sola de forma natural, sin saltos ni temblores.
- [ ] Al correr, atacar y sentarse, ¿se mete mucha tela dentro de los muslos? (Medido: entra entre un 1 y un 6 % de la tela; es un límite de este tipo de física.) ¿Me vale?
- [ ] Quieta, en reposo, la falda se ve exactamente igual que antes.
- [ ] Acorto y alargo la falda («Largo ▸»): se sigue moviendo bien, y al volver al largo de serie queda como estaba.
- [ ] El qipao no se mueve (va ajustado); el vestido 3 y los bodysuits tampoco (no tienen falda). ¿Me parece bien?
- [ ] Exporto: el `.tscn` abierto en Godot mueve la falda al animar.

### D6c — Física en las orejas de conejo

Pestaña **Accesorios**: me pongo las orejas de conejo y en la pose elijo «caminar».

- [ ] Las orejas se balancean un poco al andar (unos 3 cm la punta), suaves, sin temblores.
- [ ] La parte de dentro de la oreja se mueve junto con la oreja, sin separarse.
- [ ] Quietas se ven exactamente igual que antes.

### M47 — Piezas con física más rígidas

Pestaña **Accesorios** y **Ropa**: me pongo una cola (kitsune o tiburón), los tentáculos, una falda o un vestido, el leotardo blanco con mangas o la chaqueta negra, y en la pose elijo «caminar».

- [ ] Se mueven menos que el pelo, sin el vaivén blando del cabello (rigidez 3,0 y punta 1,5; el pelo, 1,0 y 0,4).
- [ ] Siguen moviéndose algo al andar (no van pegadas como una pieza fija).
- [ ] Las orejas de conejo se mueven como antes (se quedaron con la rigidez del pelo).

### M47a — Cascos y piezas rígidas sin formas

Pestaña **Accesorios**: me pongo un casco (cornudo, medieval o felino) o el sombrero de bruja, y después las colas o los cuernos.

- [ ] Con el cuerpo muy cambiado (Altura, cabeza o todo al máximo), el casco y el sombrero siguen bien colocados en la cabeza.
- [ ] La luz les da bien con el cuerpo muy cambiado (las normales cambian hasta 9° con todo al máximo, sobre todo la cinta del sombrero).
- [ ] En el Estudio, al abrir la boca o poner una expresión (alegre, sorpresa, parpadeo), el casco y el sombrero no se mueven.
- [ ] Exporto el `.glb` con un casco: en el juego, el casco tampoco se mueve con las expresiones.
- [ ] Las colas y los cuernos siguen al cuerpo como antes.

### D22 — Ropa holgada (aprobado temporal el 2026-12-17, hasta esta revisión)

Herramienta **Ropa**: me pongo la sudadera con capucha, el kigurumi, el jersey rosa o el pantalón cargo; en **Cuerpo**
subo Músculo al máximo con Grasa y Complexión al mínimo (lo que más marca bultos), y luego todo al máximo.

- [ ] La tela suelta ya no marca los abdominales, el ombligo ni los músculos como antes (la sudadera, un 26 % menos;
  el jersey, solo un 12 %: se afina en D22c).
- [ ] Los cambios grandes (altura, anchura, pecho, barriga) siguen moviendo la ropa; el pecho grande, un poco menos
  ceñido que antes (5–15 %, aceptado).
- [ ] La tela no entra en la piel más que antes (sudadera y jersey, igual; el kigurumi, algo más en el pecho).
- [ ] Bikini, leotardo, bodysuits, mallas, tops, shorts, braguitas y medias salen idénticos a antes.
- [ ] Leotardo con mangas: el cuerpo igual; solo las mangas sueltas se suavizan.
- [ ] Traje futurista y arnés de tiras van sin holgura (`"holgura": false`): idénticos a antes.
- [ ] Ponerse la ropa no se nota más lento (+0,16 s la sudadera, +0,28 s el jersey).
- [ ] D22c (radio elegido por recomendación, 3 cm): ¿basta el suavizado? Si quiero más, se pasa a 5 cm
  (`LOOSE_RADIUS` en `body_fit.gd`: marca 25–44 % menos, algo más lento y el kigurumi entra algo más en el pecho).

### D30 — Movimiento en la ropa holgada (recomendaciones aplicadas el 2026-12-17)

Herramienta **Ropa** y luego **Pose** (o la animación de andar): sudadera, bomber, chaquetas (con capucha, tecno, cyber,
negra), kigurumi y los dos pantalones cargo.

- [ ] Al andar, el bajo de las sudaderas y chaquetas se balancea un poco; el resto de la prenda sigue al cuerpo.
- [ ] Chaquetas cortas (con capucha y tecno): su bajo se mueve con el pecho (raíz UpperChest); ¿se mete en la piel?
  (las cadenas entran hasta 13 mm; con la cadera como raíz entraban 30–43 mm).
- [ ] Chaqueta negra: el bajo y las cintas se mueven cada uno lo suyo.
- [ ] Perneras del kigurumi y de los cargo: el balanceo es grande (8–10 cm). ¿Demasiado? (Se puede subir la rigidez:
  con el doble, el cargo baja a unos 5 cm.)
- [ ] Quieta, ninguna prenda se mueve sola.
- [ ] El jersey rosa queda sin movimiento (su anillo arrastraría el body ceñido): ¿vale así?

### D7 — Pelo y piezas que se cruzan (decisiones 1b, 2b, 3b, 2026-12-18)

Herramienta **Pelo** y **Accesorios** / **Ropa**: un peinado con la gorra holgada, la ajustada o el sombrero de bruja;
un pantalón largo (cargo, cargo táctico, traje futurista) con las botas medievales o las futuristas.

- [ ] Con gorra o sombrero, el pelo de arriba queda dentro (sin atravesar la copa); flequillo, melena y coletas que salen
  por debajo del borde no cambian.
- [ ] Peinados altos (afro, moños, coletas atadas arriba): se meten bajo la gorra aunque queden raros (decisión 2b). ¿Vale?
- [ ] En el borde de la gorra no hay escalón en el pelo (franja de mezcla de ~2 cm).
- [ ] Al quitar la gorra, el pelo vuelve a estar como antes.
- [ ] La pernera entra en la caña de la bota y se recoge en los ~4 cm de encima; ¿se ve bien la transición?
- [ ] Cargos con física (D30): la pernera se balancea; ¿se sale de la bota al andar? (sin choque con la bota, 3b).
- [ ] El pelo con física: ¿atraviesa el ala del sombrero al animar? (3b: sin choque; si pasa, se añade.)
- [ ] Exportar con gorra: el `.glb` lleva el pelo metido.

### F88 — Linterna y orbe: zona 0 = metal

- [ ] Poner la linterna y el orbe (pack `claude_luces`): el metal se ve gris plata como antes (ahora es la zona 0 y el color de la pieza es gris).
- [ ] En el panel de zonas, la primera zona de cada una es «Metal»; cambiarle el color pinta el cuerpo/peana.
- [ ] La luz (foco / orbe azul) sigue saliendo igual.

### M39 — Luces como pieza

Abrir el editor, pestaña Accesorios, pack «Luces (muestra)». Valores PROVISIONALES en `godot/addons/creador/agarres.json` → `luces`.

- [ ] Antorcha en la mano: ¿la luz naranja sale de la llama y parpadea suave (sin saltos)? ¿Ilumina el cuerpo y el suelo?
- [ ] Linterna: ¿el foco sale de la cabeza y apunta hacia arriba del objeto (+Y)? ¿Es el ángulo y la fuerza que quieres?
- [ ] Orbe: ¿la luz azul fija sale del centro de la esfera? ¿La mano se ve bien con la postura «esfera»?
- [ ] Al quitar la pieza, ¿se apaga la luz? Con «Colocar» (otra mano, espalda, cadera), ¿la luz va con ella?
- [ ] En el estudio de poses, ¿la luz sigue a la mano al mover el brazo?
- [ ] ¿Las formas (antorcha, linterna, orbe) valen como muestra? Las luces no salen en el `.glb` todavía (tarea aparte).

### M39b — Las luces de las piezas en el `.glb`

Pon antorcha, linterna y orbe, exporta (Ctrl + E) y abre el `.glb` en un proyecto de Godot (o en Blender).

- [ ] ¿La antorcha ilumina con luz naranja desde la llama, la linterna con un foco y el orbe con luz azul?
- [ ] ¿Cada luz está pegada a su pieza y se mueve con la mano al animar?
- [ ] ¿La fuerza de la luz se parece a la del editor? (En Blender puede verse más floja o más fuerte.)
- [ ] Sabido: en el `.glb` la antorcha no parpadea (solo en el editor).

### M36 — Zonas de daño

- [ ] En el diálogo de exportar (Ctrl + E) aparece la casilla «Zonas de daño», apagada. ¿Se lee bien y cabe?
- [ ] Exporto con la casilla encendida y abro el `.glb` en un proyecto de Godot (Depurar › Formas de colisión visibles): ¿cada zona tapa bien su parte del cuerpo (cabeza, cuello, torso, cadera, brazos, antebrazos, manos, muslos, piernas y pies)?
- [ ] Con un clip puesto, ¿las formas siguen a los huesos?
- [ ] Sabido: las formas son del cuerpo (no de la ropa ni el pelo) y no se deforman; en hombros y codos son aproximadas.

### F83 — Zonas de daño: prueba en verde

- [ ] Nada visual cambia (solo se arregla una prueba); sin nada que mirar en el editor.

### M20a — Objetos de pack en los puntos de agarre (bastón de prueba)

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Accesorios, «Bastón» (pack Objetos (pruebas)); su botón de Colocar para cambiar el agarre.

- [ ] ¿Sale en la mano derecha, con la empuñadura de cuero en la palma?
- [ ] ¿Se ven las 3 zonas (madera, metal y cuero) y se puede cambiar el color y el material de cada una?
- [ ] Con Colocar: mano izquierda, espalda y cadera, ¿queda en un sitio razonable (o se arregla con mover y girar)?
- [ ] Con una animación, ¿sigue a la mano sin temblar?
- [ ] Exporta el `.glb` y ábrelo en otro visor (Blender o Godot): ¿el bastón sale en la mano con sus 3 colores?
- [ ] ¿La forma (1,67 m, sencilla) sirve como base para los bastones de M20e?

### M20b — Escudos

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Accesorios: Escudo redondo, Escudo de cometa y Escudo rectangular.

- [ ] En la mano izquierda (de serie): ¿la cara mira hacia fuera y el asa queda en la mano (o se arregla con mover y girar)?
- [ ] ¿Se ven las 3 zonas (madera, metal y cuero) y se puede cambiar el color y el material de cada una?
- [ ] Con Colocar en la espalda y girado 180° en Y: ¿queda apoyado sin meterse en el cuerpo?
- [ ] ¿Los tamaños (redondo 62 cm, cometa 98 cm, rectangular 82 cm) parecen razonables para un adulto y para un niño?
- [ ] ¿Las caras planas (low poly) encajan con el estilo, o hace falta más suavizado?
- [ ] Exporta el `.glb` y ábrelo en otro visor: ¿el escudo sale en su sitio con sus 3 colores?
- [ ] F72: con Colocar > Anclaje: espalda, ¿el escudo sale ya girado (cara hacia atrás) y apoyado en la espalda, sin tocarlo? ¿Y al volver a la mano?
- [ ] F73: ¿salen el bastón, el hacha, la maza y los escudos en Accesorios, y se ponen y quitan con su Colocar y sus zonas?

### M20c — Hacha y maza

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Accesorios: Hacha y Maza (de serie, en la mano derecha).

- [ ] ¿El agarre de cuero queda en la mano y la hoja del hacha mira hacia delante (o se arregla con mover y girar)? ¿Se ven las 3 zonas?
- [ ] ¿La maza (cabeza facetada) y el hacha parecen del tamaño de una mano adulta (64 y 66 cm)? ¿Salen bien en el `.glb`?

### F14 — Presets de espada

Qué es: en el Taller, modo Espada, un desplegable «Modelo» (arriba del panel de la derecha) que pone las medidas de una espada tipo. Después se puede seguir tocando todo.

- [ ] En Taller → Espada, arriba del panel hay un desplegable «Modelo». Tiene Daga, Espada corta, Espada larga, Mandoble y Hoja rota. Al elegir uno la espada cambia al momento y las barras se mueven a sus valores.
- [ ] Cada una se parece a su nombre: la daga es pequeña y fina, la corta algo mayor, la larga más ancha y larga, y el mandoble es la más grande, con mango largo, guarda ancha y pomo grande.
- [ ] Puestas en orden (daga, corta, larga, mandoble) cada una es más larga que la anterior, y las proporciones (guarda, mango, pomo) no se ven raras.
- [ ] La hoja rota es claramente más corta que la espada larga y acaba en una punta roma. Aviso: no tiene un borde dentado de verdad (eso necesitaría cambiar el generador).
- [ ] Elijo un modelo, cambio el color de la hoja y elijo otro: el color se queda. Muevo una barra después de elegir y se sigue pudiendo editar.
- [ ] Elijo un modelo, pulso Guardar, lo reabro desde la biblioteca y es la misma espada.

### M38 — La mano agarra sola

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`. En Accesorios, poner el hacha (mano derecha) y un escudo (mano izquierda).

- [ ] Con el hacha, ¿la mano derecha se cierra en puño y la izquierda sigue abierta?
- [ ] Con el escudo, ¿la izquierda agarra el asa sin que los dedos se metan en ella?
- [ ] Al quitar el hacha, ¿la derecha se abre y la izquierda sigue cerrada?
- [ ] Con un clip (Caminar, Atacar…) y en el estudio de poses, ¿la mano que agarra sigue cerrada y lo demás se mueve?
- [ ] ¿El puño y el asa están bien de cierre (pulgar incluido)? Los grados están en `godot/addons/creador/agarres.json` → `manos`.
- [ ] Sabido: el mango del hacha, maza y bastón va recto hacia arriba y cruza el puño (la prueba mide los dedos a 8,9 mm del eje). ¿Giramos los objetos en la mano (ficha M38 §5)?
- [ ] Sabido: el `.glb` sale con la mano abierta (pose T); exportar la postura sería otra tarea.

### M38b — El mango dentro del puño

- [ ] Con el hacha, la maza y el bastón en la mano derecha (y en la izquierda con «Colocar»): ¿el mango pasa por dentro del puño, la hoja del hacha mira hacia los nudillos y los dedos lo rodean sin meterse?
- [ ] Antorcha y linterna en la mano: ¿la llama y el haz salen hacia donde tienen que salir?
- [ ] Con un clip (Atacar, Caminar) y en el estudio, ¿el objeto sigue bien agarrado?

### D4 — Piezas del Taller en Accesorios (TA.6)

- [ ] En **Accesorios**, al final, hay un apartado **«Taller»** con las piezas que guardé en el Taller, cada una con su nombre. Sin ninguna, sale «Guarda una pieza en el Taller para verla aquí». ¿Se ve bien y se entiende?
- [ ] Le pongo a una pieza del Taller un nombre igual al de una pieza de serie: sigue saliendo en «Taller».
- [ ] Pongo la espada: aparece en la mano derecha, cogida por el mango y con los dedos cerrados. ¿Se ve natural?
- [ ] Con «Colocar» la paso a la mano izquierda, a la espalda y a la cadera.
- [ ] Cambio la espada en el Taller y la guardo: en Accesorios se ve el cambio sin reiniciar, y si estaba puesta, sigue en su sitio.
- [ ] Las piezas que guardé antes de este cambio también se pueden poner.
- [ ] Exporto el `.glb` y lo abro en otro programa: la espada sale en la mano y se mueve con ella.
- [ ] Todo lo anterior, en tema claro y en tema oscuro.

### F115 — Contorno elegido en las piezas puestas después

- [ ] En Acabado elijo un color de contorno para «piezas» y después me pongo una prenda y un accesorio: salen con ese color, no con el del estilo.
- [ ] Guardo, reabro el proyecto: las piezas conservan ese color de contorno.
- [ ] En el Estudio traigo ese personaje: igual.
- [ ] Sin colores elegidos, el contorno de las piezas es el de siempre.

### D8 — Contorno en el borde de la ropa pegada

- [ ] Estilo anime, prenda base de lado: la línea junto a la prenda es del color de la prenda, sin piel colándose.
- [ ] Leotardo (pack «Leotardos (pruebas)») y top sobre la malla: el borde de las perneras, la sisa y el escote lleva línea entera, de cerca y de lejos.
- [ ] Decisión: con el arreglo, el dobladillo de las prendas de borde grueso lleva línea entera (antes salía a trozos). ¿Te vale, o prefieres sin línea en el dobladillo?

### F122 — Piel en la silueta del leotardo

El leotardo («Leotardos (pruebas)») oculta ahora la piel que tapa, como las prendas de MakeHuman.

- [ ] Leotardo puesto, de lado y de tres cuartos, en anime: ¿quedan puntos color piel en su silueta? (antes 17 px en las tomas de la prueba, ahora 9).
- [ ] Con poses del Estudio y cuerpos extremos (muy grueso, muy delgado): ¿se ve piel o un hueco por algún sitio del leotardo?
- [ ] Decisión: con una banda de 1 cm (en vez de 4 cm) junto al borde quedarían 2 px, con más riesgo de hueco en el borde. ¿Lo pruebo así?

### M66 — Armas CC0 (Quaternius y KayKit)

Pestaña **Accesorios**: packs `quaternius_armas` (24 armas) y `kaykit_armas` (6). Tú decides con cuáles te quedas.

- [ ] Me pongo cada arma: sale en la mano que toca (escudos y arcos en la izquierda), del tamaño adecuado y con sus colores.
- [ ] La mano se cierra sobre el mango según su grosor y el arma no sale por la piel de la mano.
- [ ] Cada zona del arma se puede cambiar de color en «Zonas ▾».
- [ ] Con «Colocar» paso las armas a la espalda y a la cadera.
- [ ] Exporto el `.glb` con un arma en la mano: sale y se mueve con la mano.
- [ ] Apunto cuáles quito o cambio.
- [ ] F117: la flecha de Quaternius (mango muy fino): la mano la agarra cerrada, sin dedos que la atraviesen ni que queden flotando.

## Bloque 6 — Taller

### F4 — Taller: borrar, exportar y avisar al salir

- [ ] El botón **Eliminar** debajo de la lista de piezas: ¿se ve bien y en su sitio?
- [ ] Al pulsar Eliminar sale una ventana que pregunta antes de borrar.
- [ ] Si borro la pieza que tengo abierta, se queda en pantalla como pieza nueva. ¿Me parece bien así?
- [ ] **Exportar**: sale la ventana para elegir dónde guardar el `.glb`, y al terminar pone «Exportada: …» a la derecha.
- [ ] Cambio algo en el Taller y abro otra pieza: me avisa de que no he guardado.
- [ ] Cambio algo en el Taller y cierro el programa: me avisa antes de cerrar.
- [ ] Todo lo anterior, en tema claro y en tema oscuro.

### F42 — Taller: duplicar y simetría

Qué es: en el Taller, «Duplicar» en la biblioteca guarda una copia de la pieza, y en «Desde imagen» dos casillas «Reflejar en X» y «Reflejar en Y» voltean la silueta.

- [ ] Duplicar: abro el editor (`(ulimit -v 8000000; timeout 900 godot --path godot)`), Taller, selecciono una pieza de la biblioteca y pulso «Duplicar». Sale «Copia guardada: «<nombre> (copia)»» y aparece en la lista junto a la original, con su miniatura. Pulso otra vez: «(copia) 2». Fallo: la original cambia o desaparece, o la copia no se abre.
- [ ] Abro la copia (clic): se ve igual que la original. Fallo: distinta forma o color.
- [ ] Reflejar: en «Desde imagen» cargo un PNG con una forma que no sea simétrica (por ejemplo, una L). Marco «Reflejar en X»: la pieza 3D se voltea de izquierda a derecha; «Reflejar en Y»: de arriba abajo, y se apoya en el suelo. Con las dos, gira media vuelta. Fallo: la pieza se ve hueca, negra o con partes que parecen del revés (caras mal), o se hunde bajo el suelo.
- [ ] Giro la pieza reflejada con el ratón y la miro por delante y por detrás: la luz la ilumina igual que a la original. Fallo: zonas oscuras o transparentes solo en la reflejada.
- [ ] Guardo la pieza reflejada, la cierro y la reabro desde la biblioteca: las casillas siguen marcadas. Fallo: se pierden.
- [ ] Una pieza vieja (guardada antes de F42) se abre con las casillas apagadas y sin avisos. Fallo: error al abrirla.
- [ ] La espada no tiene casillas de reflejo (ya es simétrica a izquierda y derecha). No es fallo.


### F47 — Autoguardado del Taller

- [ ] En el Taller hago una pieza (muevo la longitud de la espada o cargo una imagen), espero 2 minutos y cierro el programa a la fuerza (matar el proceso). Fallo: nada que comprobar aún.
- [ ] Abro el programa: sale «¿Recuperar lo que había sin guardar?» con «una pieza del Taller». Fallo: no sale o no la nombra.
- [ ] Pulso Recuperar y entro en el Taller: está la misma pieza, sin nombre de biblioteca y con Guardar activo. Fallo: pieza distinta, vacía, o ya aparece en la biblioteca.
- [ ] La guardo; cierro a la fuerza y abro: ya no ofrece nada del Taller. Fallo: sigue ofreciéndola.

### M51 — Errores del Taller
Abrir el editor: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Taller.
- [ ] «Desde imagen» con un archivo que no es PNG (renómbralo a `.png`): sale «No se pudo cargar la imagen: …» en español.
- [ ] «Desde imagen» con un PNG de más de 4096 px o totalmente transparente: sale su motivo y la pieza anterior no cambia.
- [ ] Exportar a una carpeta de la biblioteca (`user://packs`) o a una ruta sin permiso: el texto de estado dice «No se pudo exportar: …».
- [ ] Con cambios sin guardar y la carpeta de la copia sin permiso de escritura: el texto de estado avisa de la copia automática.

### M56a — El dibujo como textura (Taller)

Abre el editor, ve al Taller, modo «Desde imagen», y elige un PNG con dibujo y fondo transparente.

- [ ] Marca «Usar el dibujo como textura»: el frente y la espalda muestran el dibujo, sin estirarse ni salirse del contorno.
- [ ] El canto (lateral) lleva el color elegido en «Color»; cambiar el color no cambia el dibujo.
- [ ] Con «Reflejar en X» o «en Y», el dibujo se refleja junto con la silueta.
- [ ] Guarda la pieza, ciérrala y ábrela de la biblioteca: sigue con textura. Una pieza guardada antes se abre igual que antes.
- [ ] Exporta el `.glb` con textura y ábrelo en otro programa: se ve el dibujo. Sin la casilla, el `.glb` es como antes.
- [ ] Los bordes del dibujo no dejan un filo oscuro o del color del fondo (si lo dejan, apúntalo).

### M57a — Taller: exportar a OBJ

- [ ] En el Taller, exporta la espada y una pieza «Desde imagen» con «Usar el dibujo como textura», eligiendo «Modelo OBJ» (o escribiendo `.obj`), y ábrelas en Blender (Archivo › Importar › Wavefront): forma, colores por región y dibujo bien puestos (no al revés).

### M57b — Taller: imagen encima del visor

- [ ] En el Taller, «Desde imagen», elige una imagen: junto a los botones de vista aparece «Imagen». Púlsalo: la imagen sale semitransparente sobre el visor, centrada, sin tapar la pieza ni quitar el giro con el ratón. Vuelve a pulsarlo y se quita. En «Espada» el botón no está.

### M56b, M57c y M57d — Taller: zonas de color, pivote y lados

- [ ] «Desde imagen» con un dibujo de varios colores: sube «Zonas de color» a 2 o 3. El frente y la espalda se pintan por zonas; cambia el color de una zona y solo esa cambia. ¿Se ven bien los bordes entre zonas?
- [ ] «Pivote» en Centro (imagen) y en Base del pomo / Centro (espada): la pieza se mueve en el visor y, exportada, su origen está donde dice.
- [ ] Espada: «Lados» de 6 a 32: el mango y el pomo se ven más o menos redondos; la hoja y la guarda no cambian.
- [ ] Guarda una pieza con zonas, ciérrala y ábrela: sale igual.

### M60a — Textura de las piezas importadas

- [ ] Abre en Blender `pruebas/capturas/13.3h/con_textura.glb` (lo deja `probar_textura_pieza.gd`, ahora por el camino real de la vista): la daga lleva en mango y hoja su degradado bien puesto. (Aún no hay diálogo para importar piezas desde el programa: falta 13.3f. Con transparencia, la textura se ve opaca: eso es M60b.)

### M60b — Recorte de textura en las piezas

- [ ] Abre en Blender `pruebas/capturas/13.3h/recorte.glb` (lo deja `probar_textura_pieza.gd`): la lámina importada solo muestra su mitad azul; la roja (alfa 0) no se ve, sin borde ni contorno. (Dentro del programa, con una pieza de hojas o plumas, cuando exista el diálogo de importar: M78.)

### M60c — Recorte de textura en las piezas con zonas

- [ ] Lanza `probar_exportar_zonas.gd` con `-- --guardar` y abre en Blender `~/.local/share/godot/app_userdata/Prueba 0.4/prueba_exportar_zonas.glb`: el casco felino lleva una textura blanca con un píxel de alfa 0; sus zonas opacas salen en modo recorte (Alpha Clip) y el visor de cristal sigue transparente. (Hoy solo por código: un objeto de pack con textura aún no se puede poner desde el programa.)

### M61a — Importar un `.json` de material

- [ ] Materiales → «Importar…» (junto a «Guardar»): ¿cabe la fila de botones en el diálogo y se ve bien?
- [ ] Elegir un `.json` guardado antes (carpeta de materiales propios): aparece en la lista con «·» y queda elegido.
- [ ] Elegir un archivo que no es de materiales: la pista de abajo avisa y no cambia la lista.

### M61b2 — Exportar una pieza con mapa de zonas

Ninguna pieza de la app tiene mapa hasta M61b3: se ve con el casco de la prueba. Sacarlo:
`cd pruebas/godot && (ulimit -v 4000000; timeout 300 godot --headless --path . -s probar_exportar_mapa_zonas.gd -- --guardar)`
y abrir `~/.local/share/godot/app_userdata/Prueba 0.4/prueba_exportar_mapa_zonas_guardado.glb` en Blender o en un visor glTF.
- [ ] El casco, en tres franjas: naranja con trama (neón, brilla), cristal azul transparente y verde metálico.
- [ ] El borde entre el cristal y lo opaco va por triángulos (dientes de la malla): ¿se acepta?
- [ ] Sin rayas ni costuras raras en las texturas horneadas.

### M61b3 — Mapa de zonas (más de 8 zonas por pieza)

Pieza de prueba: pack «prueba_mapa_zonas», pieza **«Casco con mapa de zonas (prueba)»** (ya instalada). Tiene 6 zonas: 0, 3, 12, 9 (cristal), 20 (neón) y 31 (metal).

- [ ] Me pongo el casco de prueba: las zonas salen con bordes limpios, cada una de su color, sin manchas ni bordes dentados.
- [ ] La zona de cristal se ve transparente y sin contorno; la de neón brilla; la de metal parece metal.
- [ ] En el editor de zonas aparecen las 6 en la lista y puedo cambiar el color y el material de las zonas 12, 20 y 31.
- [ ] Cambio de estilo (anime y semirrealista): el casco conserva sus zonas.
- [ ] Guardo el proyecto, lo cierro y lo abro: el casco sale con los mismos colores.
- [ ] Exporto el `.glb` y lo abro: el casco se ve igual que en el editor (cristal transparente incluido).
- [ ] Los cascos y las prendas de siempre se ven igual que antes.

### M61c — Zonas pintadas por mí

Qué es: en el editor de zonas de una pieza («Zonas ▾») hay una fila nueva «Pintar»: botón «Pintar», zona del pincel, tamaño del pincel y «Zona nueva». Pieza para probar: **«Casco felino neón (v2)»** (Accesorios). Solo sale en piezas con zonas y UV (no en las generadas ni derivadas).

- [ ] Me pongo el casco y abro «Zonas ▾»: la fila «Pintar» cabe y se ve bien.
- [ ] «Zona nueva» añade «Zona 8» a la lista (blanca) y la deja elegida en el pincel.
- [ ] Pulso «Pintar» y arrastro sobre el casco: la zona se pinta donde paso el ratón, sin saltos raros ni retraso que moleste.
- [ ] Arrastrar fuera del casco sigue girando la cámara.
- [ ] Muevo el tamaño del pincel: el trazo se hace más grueso o más fino.
- [ ] Cambio el color y el material de «Zona 8»: solo cambia lo pintado.
- [ ] Esc (o pulsar otra vez «Pintar») deja de pintar.
- [ ] Arreglado el 2026-12-17: pintando, cambio de herramienta y el pincel se apaga.
- [ ] Deshacer quita el trazo entero; Rehacer lo vuelve a poner.
- [ ] Guardo el proyecto, lo cierro y lo abro: lo pintado y la zona nueva siguen.
- [ ] Exporto el `.glb` y lo abro: lo pintado se ve como en el editor.
- [ ] En una prenda grande (por ejemplo un vestido) pintar va con soltura.

### M78 — Importar una pieza desde la interfaz

- [ ] Pestaña Accesorios: arriba de la lista está «Importar pieza…» (Pelo y Ropa no lo llevan) y el visor no ha encogido.
- [ ] Importar `pruebas/capturas/13.3h/con_textura.glb` (M60a/M60b): sale un aviso «Pieza importada», aparece «con_textura» en la lista; al ponerla se ve con su textura.
- [ ] Importar `pruebas/capturas/13.3h/recorte.glb` (M60c): igual; la textura se ve recortada como se esperaba.
- [ ] «Colocar» mueve la pieza (empieza en la mano derecha, de 0,9 m el lado mayor).
- [ ] Elegir un archivo que no es un `.glb` bueno: avisa «El archivo no vale: …» y la lista no cambia.
- [ ] Las piezas importadas se quedan en la lista al reabrir el programa (se guardan en tu carpeta de packs).

## Bloque 7 — Estudio, poses y animación

### F13 — Cámara

Qué es: botones y atajos para mirar al personaje de frente, de lado, de espalda o de tres cuartos, acercar hacia donde apunta el ratón, ver la imagen en espejo y centrar con doble clic.

- [ ] Arriba a la izquierda de la vista hay los botones Frente, ¾, Perfil y Espalda. Al pulsar cada uno la cámara gira suave al lado correcto (de frente se ve la cara). Pulsar Perfil dos veces cambia de lado. Las teclas 1, 2, 3 y 4 hacen lo mismo.
- [ ] Pongo el ratón sobre una mano (o la cara) y giro la rueda: se acerca justo hacia esa parte, no hacia el centro. Alejar también sale desde ahí. No se acerca más allá del límite de siempre.
- [ ] Pulso «Espejo» (o la tecla M): la imagen se ve volteada y el botón queda marcado. Los botones y el texto no se voltean. Arrastrar para girar sigue la mano, y con «Tocar zonas» la zona que se ilumina es la que tengo bajo el ratón. Al apagarlo todo vuelve igual.
- [ ] Con el espejo puesto, exporto un `.glb` y lo miro: el personaje sale normal, sin voltear. Los deslizadores no se mueven al encender o apagar el espejo.
- [ ] Doble clic sobre el cuerpo (por ejemplo en el pie): la cámara pasa a girar alrededor de ese punto. Doble clic en el fondo vacío: vuelve a centrarse en el personaje (como la tecla Inicio).
- [ ] En F1 (Comandos) salen las filas nuevas: doble clic, 1 · 2 · 3 · 4 y M.

### F16 — Presets de luz

Qué es: la luz de la vista previa (no del personaje) se elige en Ajustes, «Luz de vista previa». Nuevos: Héroe, Mazmorra y Vela.

- [ ] En Ajustes, «Luz de vista previa», recorro Estudio, Héroe, Día, Atardecer, Mazmorra, Noche, Neón y Vela: cada uno cambia el ambiente y se reconoce (héroe cálida con dos bordes fríos, día claro, atardecer naranja, mazmorra fría y tenue, neón rosa y cian, vela cálida).
- [ ] En todos la piel y el pelo se ven bien: nada queda negro del todo ni quemado. Míralo en Anime y en Semirrealista.
- [ ] El estilo anime (dos tonos con sombra) sigue viéndose limpio con cada luz, sin manchas raras.
- [ ] Vela y Mazmorra: la cara se distingue (ojos, nariz, boca) aunque haya poca luz.
- [ ] Vuelvo a «Estudio»: queda igual que al principio. Guardo el personaje: la luz no cambia nada en el archivo.
- [ ] Cierro y abro el programa: se recuerda la luz que dejé.

### F22 — Límites al posar

Qué es: cada articulación se para en su tope (la muñeca no se tuerce de más, el codo no se dobla de lado, la rodilla no se dobla hacia delante). Vale para las animaciones, las poses fijas y el estudio. Se enciende y se apaga con la casilla «Límites», junto a la lista de animaciones (empieza encendida).

- [ ] Animación «Atacar»: la mano derecha ya no se tuerce de más hacia el meñique.
- [ ] Animación «Sentarse»: las dos manos ya no se ven retorcidas sobre el antebrazo.
- [ ] Animaciones «Caminar» y «Correr»: las manos se ven naturales.
- [ ] Animación «Correr»: el codo se dobla hacia delante, sin doblarse de lado.
- [ ] Apago «Límites» y vuelvo a mirar Atacar y Sentarse: se ve como antes del cambio; la vuelvo a encender y se corrige.
- [ ] Pose «Sentadilla»: rodillas y tobillos igual que antes, con la casilla encendida o apagada.

### F34 — Reservas viejas

Qué es: tres reservas viejas del revisor, medidas sin arreglar nada. Solo la de las manos es un fallo real (apuntado como F53).

- [ ] Pongo a un personaje la animación «Sentarse», con «Límites» encendidos, y miro las manos sobre los muslos: ¿se ve algún dedo o la mano metida dentro del muslo?
- [ ] Lo mismo con «Límites» apagados: ¿es peor o mejor que con ellos?
- [ ] Miro la cara de cerca con luz fuerte (interior de la boca y cuencas de los ojos): ¿alguna mancha o corte de luz raro?

### F38 — Modo presentación

Qué es: el personaje gira solo, despacio, para verlo desde todos lados sin tocar el ratón.

- [ ] Pulso la tecla P (o el botón «Girar», arriba junto a «Espejo»): el personaje da una vuelta completa en unos 20 segundos, suave, sin tirones.
- [ ] Pulso P otra vez: se para donde esté. El botón «Girar» se ve apagado.
- [ ] Con el giro encendido, arrastro con el ratón: se para y me deja girar a mano. Fallo: sigue girando solo.
- [ ] Con el giro encendido, pulso una vista rápida (1-4): llega a ella sin pelearse con el giro.

### M11 — Estudio de poses

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, personaje nuevo (con alguna pieza puesta), y la pestaña **Estudio** (la última, a la derecha del Taller). Las poses se guardan en `~/.local/share/godot/app_userdata/GameMolde/poses/` y las imágenes en `.../imagenes/` (el panel dice la ruta exacta).

- [ ] Al entrar sale «Preparando el estudio…» y luego el personaje con sus piezas, como en Cuerpo.
- [ ] Elegir «Brazo izquierdo» en la lista y mover los tres deslizadores: el brazo gira y el antebrazo y la mano le siguen.
- [ ] Tocar con el ratón el antebrazo, la cabeza y una pierna en la vista: se elige ese hueso (su nombre sale arriba).
- [ ] El codo y la rodilla no se doblan al revés (el deslizador se para en su límite).
- [ ] «Restablecer hueso» deja solo ese hueso recto; «Pose de reposo» deja todo en pose T.
- [ ] Escribir un nombre, «Guardar pose», «Pose de reposo» y luego tocarla en la Biblioteca (M12: sustituye a «Abrir pose»): vuelve la misma pose.
- [ ] «Guardar imagen (PNG)» y abrir el PNG: el personaje sin fondo (transparente).
- [ ] Volver a Cuerpo: el personaje vivo, como estaba; las demás pestañas, igual que antes.

### M12 — Poses (biblioteca, espejo, mezcla, bloqueos y gestos)

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña **Estudio**, y bajar el panel. Lado = el del personaje (su izquierda).

- [ ] Biblioteca: tocar «brazos abajo», «brazos en jarra» y «saludo»: cada una se pone con un toque. ¿Se ven naturales (manos en la cadera, mano saludando)?
- [ ] Una pose guardada por ti sale en la Biblioteca con «(mía)» y también se pone con un toque.
- [ ] Espejo: con «saludo», «Der. → izq.» sube también el brazo izquierdo; «Izq. → der.» baja el derecho; «Espejo completo» saluda con la otra mano.
- [ ] Mezcla: A = «brazos abajo», B = «saludo»; mover el deslizador: el brazo sube poco a poco, sin doblarse raro.
- [ ] Bloquear «Brazo izquierdo», subirlo con los deslizadores y tocar otra pose: ese brazo no cambia, lo demás sí.
- [ ] Gestos en cada mano: Puño, Abierta, Señalar y Paz. ¿Los dedos cierran hacia la palma y el pulgar queda bien?
- [ ] Con el dedo (o ratón): los botones y casillas se tocan bien, sin quedar pequeños.

### M13 — Foto del estudio

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña **Estudio**, y bajar el panel hasta «Foto». Las imágenes salen en la carpeta que dice el panel (`user://imagenes/`).

- [ ] Dibujo: probar Silueta, Contorno, Color plano, Facetado, Maniquí de cajas, Normales y Profundidad. ¿Cada uno se entiende en la vista? ¿«Normal (estilo)» lo devuelve todo como estaba?
- [ ] Maniquí de cajas: girar un brazo con los deslizadores: ¿las cajas le siguen y tienen un tamaño razonable?
- [ ] Lente: mover de 24 a 135 mm. ¿El personaje sigue encuadrado y a 24 mm se nota la perspectiva exagerada?
- [ ] «Vista ortográfica»: ¿desaparece la perspectiva? ¿La rueda sigue acercando?
- [ ] Guardar imagen a 1×, 2× y 4× y abrir los PNG: ¿la misma imagen, más grande, con el contorno igual de grueso y fondo transparente?
- [ ] Guardar hoja de giro: ¿frente, ¾, lado y espalda alineados, a la misma escala y con fondo transparente?
- [ ] Al volver a Cuerpo, ¿la cámara y el resplandor están como antes?
- [ ] Parpadeo al guardar: al guardar a 2× o 4×, durante 2 fotogramas la vista muestra el contorno más grueso, y al guardar la hoja de giro se ve al personaje girando. ¿Te molesta o se puede quedar así?

### M31 — Más clips y cargar los tuyos

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Estudio: botón **Más clips…** junto a la lista Animación.

- [ ] Elegir `godot/datos/animaciones/UAL1_Extra.glb`: ¿salen 12 clips nuevos en la lista y se mueven bien el personaje (baile, sprint, golpes)?
- [ ] ¿Los pies y la cadera se ven bien en agachado y salto (sin hundirse ni flotar demasiado)?
- [ ] Cargar un `.glb` humanoide tuyo en pose T: ¿entran sus clips y se ven bien?
- [ ] Cargar un `.glb` que no sea humanoide o esté en pose A: ¿el aviso se entiende?
- [ ] Tras cargar, ¿siguen funcionando las poses fijas y «Rango de movimiento» de la lista?
- [ ] M31b: al abrir el editor, ¿la lista Animación trae ya los 12 clips de Extra (tras los 5 de serie), sin pulsar «Más clips…»?
- [ ] M31b: cargar un `.glb` humanoide en pose A: ¿carga y el aviso «puede verse torcido» se entiende (y el personaje se ve torcido, como avisa)?

### M34 — Vida en la vista

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`. Con el personaje quieto, mirar la cara unos 30 segundos.

- [ ] ¿Parpadea cada pocos segundos, con ritmo irregular, y el parpadeo se ve natural (ni muy lento ni muy rápido)?
- [ ] ¿Los pequeños movimientos de los ojos se notan sin ser exagerados (como mucho 1,5°)?
- [ ] Ajustes › «Parpadeo y ojos con vida» apagado: ¿todo queda quieto? ¿Se recuerda al reabrir el editor?
- [ ] Poner una expresión (Cara › expresión, p. ej. «Sonrisa» o «Guiño izquierdo»): ¿el parpadeo automático se calla?
- [ ] Con una animación en marcha o una pose: ¿los ojos siguen bien, sin temblar?
- [ ] Con estilo anime y con semirrealista: ¿el párpado cerrado se ve bien (pestañas y cejas siguen)?
- [ ] Exportar (Ctrl + E) en pleno parpadeo: ¿el `.glb` sale con los ojos abiertos?
- [ ] Sabido: no se exporta; F64 (Cabeza › Alto) sigue pendiente aparte.

### M52 — Luces del estudio
Abrir el editor: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Estudio, sección «Luces» (abajo del panel).
- [ ] «Añadir luz» cuatro veces: salen 4 luces de color sobre el personaje; la quinta avisa «Como mucho 4 luces».
- [ ] Elegir una luz y cambiar su color: el personaje se tiñe de ese color por ese lado, y solo donde llega la luz.
- [ ] Marcar «Mover la luz arrastrando» y arrastrar en la vista: la luz se mueve y la vista no gira; desmarcada, gira como siempre.
- [ ] Animación: Órbita (da vueltas alrededor), Parpadeo (como una antorcha), Pulso (sube y baja despacio), Ninguna (quieta).
- [ ] «Quitar luz» quita la elegida; salir y volver al Estudio: las luces siguen (solo mientras el programa está abierto).
- [ ] ¿Valen la energía (1,5), el alcance (6 m) y las velocidades (`studio_lights.gd`)? ¿Y el máximo de 4 (pensado para Android)?
### M53 — Escena del estudio (básica)
Abrir el editor: `(ulimit -v 8000000; timeout 900 godot --path godot)`, guardar antes un personaje como `.gmolde`, pestaña Estudio, sección «Escena» (al final del panel).
- [ ] «Añadir personaje…» y elegir el `.gmolde`: la ventana se para ~1-2 s y sale al lado, con su aspecto, su ropa y la pose del principal; al volver a Cuerpo, tu personaje está igual.
- [ ] Con el personaje elegido en «Elemento»: Izq./der., Delante/detrás y Giro lo mueven; «Copiar la pose» le pone la pose de ahora del principal.
- [ ] Máximo: el 4.º personaje extra avisa «como mucho 3 personajes más».
- [ ] «Añadir objeto» con Cubo, Cilindro, Esfera y Suelo: apoyan en el suelo; Tamaño y Color cambian el elegido; «Quitar» lo quita.
- [ ] Fondo Liso y Degradado (colores Arriba y Abajo) se ven en la vista y en «Guardar imagen»; Transparente vuelve a lo de antes.
- [ ] Niebla, Desenfoque (nítido el principal) y Viñeteado (bordes oscuros): ¿valen la fuerza (`studio_scene.gd`: niebla 0,08, desenfoque ±0,8 m, viñeteado 0,65)?
- [ ] Salir del Estudio: no queda nada; al volver, siguen objetos, fondo y efectos, pero no los personajes extra.

### M19 — Visor transparente

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Accesorios; pon el casco de astronauta con su visor (`claude_cascos`) o el casco felino.

- [ ] ¿El visor se ve como cristal: se ve la cara detrás, tintado y con algo de brillo?
- [ ] ¿Sin raya oscura de contorno en el cristal, y con contorno en el resto del casco?
- [ ] En las zonas de la pieza, cambia el cristal a «Tela» y vuelve a «Cristal»: ¿se ve bien las dos veces?
- [ ] En estilo anime y semirrealista, ¿se ve bien?
- [ ] Exporta el `.glb` y ábrelo en otro visor (Blender o Godot): ¿el visor sale transparente?
- [ ] Con «Borrar la piel tapada» y el casco puesto: ¿la cara detrás del visor sigue entera?
- [ ] F70: pon una prenda con máscara (p. ej. medias) y cambia su material a «Cristal»: ¿se ve la piel a través, sin hueco? Vuelve a «Tela»: ¿la piel tapada se oculta otra vez?

### M54a — Capas en PNG
Abrir el editor: `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Estudio, sección «Foto», «Guardar capas (PNG)»; abrir la carpeta que dice el mensaje (`capas_<fecha>`) en un programa de dibujo.
- [ ] Salen 6 PNG (`1_color` … `6_normales`) del mismo tamaño y encuadre; al apilarlos, el personaje coincide.
- [ ] `3_lineas`: solo la línea, sobre transparente, sin restos blancos; ¿vale el grosor a 1×, 2× y 4×?
- [ ] Con un objeto, un fondo liso o otro personaje puestos, las capas salen solo con el principal; después, todo sigue en la vista.
- [ ] Tras guardar, el modo de dibujo elegido sigue igual.

### M54b — Capas en `.ora`
Abrir el editor, pestaña Estudio, sección «Foto», «Guardar capas (.ora)»; el mensaje dice la ruta del `.ora`.
- [ ] Abrir el `.ora` en Krita y en GIMP y ver que salen las 6 capas (color, color plano, líneas, silueta, profundidad, normales), del mismo tamaño y alineadas.
- [ ] Al abrirlo se ven solo color y líneas (las otras vienen ocultas); se pueden activar.
- [ ] La miniatura del archivo (en el explorador de archivos, si la muestra) es el personaje.

### M54c — Formatos de viñeta
Abrir el editor, pestaña Estudio, sección «Foto», desplegable «Formato».
- [ ] Al elegir un formato aparece un marco blanco centrado en la vista con esa proporción; «Libre» lo quita.
- [ ] El marco se ajusta al cambiar el tamaño de la ventana.
- [ ] La imagen guardada contiene justo lo que hay dentro del marco, con esa proporción (1:1, 4:3, 3:4, 16:9, 2:3, 3:1).
- [ ] Las capas PNG y el `.ora` salen con la misma forma y alineadas con la foto.

### M54d — Hoja de expresiones
Abrir el editor, pestaña Estudio, sección «Foto», «Guardar hoja de expresiones (PNG)»; el mensaje dice la ruta.
- [ ] Rejilla de 4×3 con la cara de frente, en este orden: neutra, alegre, enfadada, triste, sorpresa, ojos cerrados, aa, ih, ou, ee, oh (la última casilla, vacía).
- [ ] La cara cabe entera (con el pelo) y no sale demasiado pequeña: límite `FACE_SPAN` 6 distancias entre ojos.
- [ ] Al acabar, el personaje sigue con la misma cara y pose, y el parpadeo automático vuelve si estaba puesto.
- [ ] ¿Hacen falta los nombres en las celdas? (ahora no los lleva).

### M54e — Imagen de referencia de fondo
Abrir el editor, pestaña Estudio, sección «Escena», «Imagen de referencia…» (un PNG o JPG tuyo).
- [ ] La imagen se ve entera y centrada detrás del personaje (y de los objetos y otros personajes), sobre el fondo liso o degradado.
- [ ] El deslizador «Opacidad» la aclara y la oscurece al momento.
- [ ] La foto, la hoja de giro y las capas salen sin ella; con «Sale en la foto», la foto la lleva y las capas añaden `0_referencia.png` (abajo en el `.ora`).
- [ ] «Quitar» la quita; al salir y volver al Estudio sigue puesta; un archivo que no es imagen o de más de 4096 px da un mensaje claro.
- [ ] La capa `0_referencia.png` va sin la opacidad (opaca): ¿vale así o la quieres con la opacidad de la vista?

### M54f — Rejilla de perspectiva
Abrir el editor, pestaña Estudio, sección «Escena», casilla «Rejilla de perspectiva».
- [ ] El suelo a cuadros sale bajo el personaje y el horizonte (rojo) a la altura de los ojos de la cámara; el personaje y los objetos tapan la rejilla.
- [ ] Al cambiar la lente (24-135 mm) y girar la vista, la rejilla y el horizonte siguen a la cámara; en ortográfica, líneas paralelas y sin horizonte.
- [ ] «Cuadro (m)» cambia el tamaño de los cuadros al momento; los colores (azul y rojo) y el alcance de 20 m te valen.
- [ ] La foto sale sin ella; con «Sale en la foto», la lleva. Las capas añaden `7_rejilla.png` (transparente, sin el personaje); en el `.ora` va arriba y oculta: ¿vale así o la quieres visible?
- [ ] Al salir y volver al Estudio sigue puesta.

### M54g — Giro animado
Abrir el editor, pestaña Estudio, sección «Foto», botón «Guardar giro animado» (prueba con un formato, p. ej. 16:9).
- [ ] La carpeta `giro_<fecha>/` tiene 12 PNG (`000.png`…`011.png`) que dan una vuelta completa, con el encuadre del formato.
- [ ] Abrir `giro_<fecha>.png` (APNG) en Firefox/Chrome y en Krita y ver que gira sin parar; la velocidad (150 ms por vista) te vale.
- [ ] La referencia y la rejilla solo salen si está marcado «Sale en la foto».

### F90 — PNG del Estudio en Android
Con la etiqueta `estudio` (modo móvil en el PC), pestaña Estudio:
- [ ] «Guardar hoja de giro» a escala alta: el PNG mide como mucho 4096 px de lado y se ve igual de nítida, sin deformarse.
- [ ] En PC normal, la hoja y las fotos salen del mismo tamaño de siempre.

### F103 — Marco de la foto del Estudio
- [ ] El marco blanco de la foto del Estudio se ve igual que antes (blanco casi opaco, 2 px); su color ahora sale de `tema/tokens.gd` (`MARCO_FOTO`).

### D9 — Pies al suelo al animar

- [ ] En el Estudio, con «Caminar», «Correr», «Atacar» y «Sentarse»: los pies pisan el suelo, sin flotar ni hundirse.
- [ ] Igual con piernas largas, cortas, cuerpo bajo y alto, y una pierna más larga.
- [ ] Al correr, ¿hay algún tirón al despegar el pie?

### D2c — Piercings en el Estudio

- [ ] Traigo al Estudio («Escena») un proyecto con piercings: el personaje sale con sus piercings.
- [ ] El personaje vivo vuelve con los suyos (o sin ninguno, si no tenía).
- [ ] Un proyecto sin piercings se trae como siempre.

### D10 — Posar arrastrando manos y pies

Herramienta **«Pose» (Alt+7)** (antes, pestaña Estudio), con el cuerpo neutro y luego con «Hueso largo» de brazos y piernas.
Arreglado el 2026-12-17: con la interfaz B no salían los círculos, ni el arrastre, ni el gizmo, ni el toque en los huesos de la vista.
- [ ] Al entrar en «Pose» se ven los círculos; tocar un hueso en la vista lo elige; al salir de «Pose» desaparecen.
- [ ] Hay un círculo blanco en cada mano y cada pie; arrastrar desde uno mueve el brazo o la pierna; desde otro sitio, la cámara gira como siempre.
- [ ] El codo y la rodilla se doblan de forma natural (codo atrás, rodilla delante), de frente, de lado y con la vista en espejo.
- [ ] Al estirar del todo (arrastrar lejos) no hay saltos.
- [ ] «Mantener el giro de manos y pies»: encendida, la mano no gira; apagada, gira con el antebrazo. ¿Cuál prefieres de serie?
- [ ] Con «Brazo derecho» en «Bloquear», su círculo no se arrastra y el mensaje lo dice.
- [ ] Con los límites encendidos, la mano se queda algo lejos del cursor cuando la articulación no da más: ¿te vale?
- [ ] D10c: al tocar un círculo sale encima el gizmo (roja a su lado, verde arriba, azul hacia donde mira el personaje). «Mover»: arrastrar una flecha mueve la mano solo por ese eje; «Girar»: los anillos giran solo la mano o el pie.
- [ ] D10c: un toque fuera del personaje quita el gizmo; con la vista en espejo, las flechas se cogen donde se ven (también al colocar piezas rígidas).

## Bloque 8 — Exportar y juego

### F11 — Exportar en lote

Qué es: sacar muchos personajes distintos de una vez, sin hacerlos a mano uno por uno. Parten del personaje que tengo ahora, respetan las zonas fijadas y el atrevimiento de la pestaña Zonas.

- [ ] En la barra de abajo, junto a «Licencias», hay un botón «Exportar en lote…». Al pulsarlo sale una ventana con Cuántos (10), Semilla inicial, Carpeta, «Elegir…» y los botones «Empezar» y «Cerrar».
- [ ] Fijo una zona (por ejemplo Brazos) en Zonas, pongo Cuántos en 3 y pulso «Empezar»: la barra avanza, el editor no se queda congelado y al final dice «Hechos: 3.». En la carpeta (si no he elegido otra antes, sale `exportados` dentro de los datos del programa, aparte de proyectos y autoguardado) hay tres archivos `lote_<semilla>_001.glb`, `_002` y `_003` (con su `.tres` al lado). Los abro: son tres personajes distintos pero con los brazos iguales.
- [ ] Al acabar mi personaje en pantalla sigue exactamente como estaba (mismos deslizadores, mismo aspecto) y Deshacer no tiene nada nuevo.
- [ ] Vuelvo a pulsar «Empezar» con los mismos datos: avisa de que los 3 ya existían («Saltados…») y no cambia los archivos. Con otra carpeta y la misma semilla salen los mismos tres personajes.
- [ ] Pongo Cuántos en 10, pulso «Empezar» y enseguida «Cancelar lote»: se para tras el que está en marcha, los ya exportados se quedan y mi personaje sigue como estaba.

### F40 — Escena de Godot de ejemplo

Qué es: al exportar, junto al `.glb` y el `.tres` sale siempre un `.tscn` listo para darle a «play» en Godot: con el material anime puesto y la animación de reposo en marcha (y el pelo con física si el peinado la tiene).

- [ ] Exporto: abro el editor (`(ulimit -v 8000000; timeout 900 godot --path godot)`), pongo un personaje (una vez sin peinado con física y otra con «Pelo largo») y pulso «Exportar .glb». El aviso nombra el `.glb`, el `.tres` y el `.tscn`. Fallo: falta el `.tscn`.
- [ ] Proyecto vacío: en el gestor de proyectos de Godot 4.7, «Nuevo proyecto» en una carpeta vacía; copio dentro el `.glb`, el `.tres` y el `.tscn`. Abro el `.tscn` (doble clic) sin tocar nada más. Fallo: errores en la pestaña «Salida» o «Dependencias rotas».
- [ ] Pulso «Ejecutar escena actual» (F6). Si pide una escena principal, elijo esa. Añado una cámara si no se ve nada (Escena › añadir `Camera3D` mirando al personaje y una `DirectionalLight3D`). Veo el personaje con el estilo anime (dos tonos, contorno fino), en reposo respirando, en bucle. Fallo: blanco o gris plano, en pose T quieto, o un salto al volver a empezar.
- [ ] Con «Pelo largo»: el pelo se mueve con el cuerpo al respirar y no atraviesa la cabeza ni la espalda. Fallo: pelo rígido o que atraviesa.
- [ ] Ojo (no es fallo): en el editor de Godot, sin jugar, el personaje se ve en pose T con el material sencillo; el anime y la animación aparecen al ejecutar.
- [ ] (Opcional) Con BoneMap: «Import» del `.glb` → «Advanced…» → `Skeleton3D` → «Bone Map» con `SkeletonProfileHumanoid` → «Reimport», y otra vez F6: igual que sin BoneMap. Fallo: quieto, sin material o avisos.

### F41 — Perfil para Blender

Qué es: una casilla «Para Blender» en el diálogo de «Exportar .glb» que saca el `.glb` con los huesos apuntando a su hijo (solo el `.glb`, sin `.tres` ni `.tscn`).

- [ ] Exporto: abro el editor (`(ulimit -v 8000000; timeout 900 godot --path godot)`), pulso «Exportar .glb» y en el diálogo veo la casilla «Para Blender» (apagada). La marco y guardo. El aviso dice «Guardado para Blender» con solo el `.glb`, y en la carpeta no hay `.tres` ni `.tscn` nuevos. Fallo: no hay casilla, o salen el `.tres` o el `.tscn`.
- [ ] Abro en Blender: «File» › «Import» › «glTF 2.0», opciones por defecto. Se ve de pie, de frente (vista frontal, tecla 1 del teclado numérico), a tamaño real. Fallo: tumbado, de espaldas o diminuto.
- [ ] Huesos rectos: selecciono el esqueleto y miro los dedos, las piernas y la columna: cada hueso va hacia el siguiente. (Solo el hueso «Root», en el suelo, va tumbado: es normal.) Fallo: huesos de los dedos o de las piernas que salen de lado.
- [ ] Comparo con el `.glb` normal (sin la casilla): ahí los dedos y las piernas se ven torcidos. Es lo esperado (son los ejes de Godot).
- [ ] Reexporto: «File» › «Export» › «glTF 2.0», en «Data» › «Mesh» › «Vertex Colors» pongo «Use Vertex Color» en «Active». Vuelvo a importar ese archivo en Blender: se ve igual (prenda, boca oscura, huesos). Fallo: cambia de color, de tamaño o de pose. Ojo: si se olvida «Active», en Blender se ve igual, pero en Godot el `.tres` pintaría todo el cuerpo como prenda; eso lo mide la prueba automática (5701 esquinas de prenda antes y después).

### M40 — Exportar optimizado para juego

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, ponerle pelo, ropa con zonas y un arma; «Exportar .glb» con la casilla «Optimizado para juego» encendida (y otra vez apagada, a otro nombre). Abrir los dos `.glb` en Godot o Blender.

- [ ] ¿El optimizado se ve igual que el normal (colores de piel, ropa, pelo, ojos, cejas y pestañas, arma)?
- [ ] ¿Las cejas, pestañas y líneas del ojo se ven bien con recorte (sin borde suave) y desde los dos lados?
- [ ] ¿Las expresiones (happy, aa, blinkLeft…) mueven la cara, las cejas y los ojos a la vez?
- [ ] Con un clip, ¿el arma y los cuernos siguen a su hueso?
- [ ] ¿La piel se ve con bastante detalle con el cuerpo a 0,78 de su textura (atlas de 2048)?
- [ ] Sabido: el optimizado es mate (sin metal ni brillo ni emisión por zona) y sale sin `.tres` ni `.tscn` (idea M40b).

### M40b — El optimizado ya no es mate

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, ponerle el orbe (Luces) o el hacha y ropa; «Exportar .glb» con «Optimizado para juego» encendida (y otra vez apagada, a otro nombre). Abrir los dos `.glb` en Godot o en un visor glTF.

- [ ] ¿El metal del orbe o del hacha brilla igual en el optimizado que en el normal?
- [ ] ¿La luz del orbe (neón) se ilumina igual en los dos?
- [ ] ¿La piel y la ropa siguen sin brillo raro (igual que en el normal)?
- [ ] Con la piel de «Metal» (Acabado) y la prenda base, ¿la piel brilla y la prenda no, como en el normal?
- [ ] Sabido: las líneas del ojo siguen con recorte y el optimizado sigue sin `.tres` toon (idea M40b2).

### M40b2 — Material anime para la malla junta

Abrir el editor `(ulimit -v 8000000; godot --path godot)`, ponerle ropa, peinado y el orbe; «Exportar .glb» con «Optimizado para juego» encendida. Copiar el `.glb`, el `.tres` y la `.tscn` a un proyecto de Godot vacío, abrir la `.tscn` y darle a «play» (F6).

- [ ] ¿El aviso de «Guardado optimizado para juego» lista el `.glb`, el `.tres` y la `.tscn`?
- [ ] Al jugar, ¿el personaje se ve anime (sombra en dos tonos), con su contorno, y con los colores de piel, ropa, pelo y maquillaje como en el editor?
- [ ] ¿Las líneas del ojo y las pestañas se ven (sin cuadros) como en el `.glb`?
- [ ] ¿Se anima (reposo) y el pelo con cadenas se mueve como en la exportación normal?
- [ ] Sabido: en el toon no hay metal ni neón (el `.glb` sí los lleva), ni sombra de cara limpia, ni brillo de piel, ni el contorno más fino en cara y manos.

### D16 — Niveles de polígonos al exportar

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, ponerle pelo y ropa; «Exportar .glb» cuatro veces, con «Polígonos» en Completo, Medio, Ligero y Low-poly (a nombres distintos). Abrir los `.glb` en Godot o en un visor glTF.

- [ ] ¿Medio y Ligero se ven bien de lejos (silueta, cara, manos)?
- [ ] ¿El borde de la prenda pintada no sale demasiado dentado en Low-poly?
- [ ] Expresiones (`aa`, `happy`, `blinkLeft`) en Low-poly: ¿la boca y los párpados se ven aceptables?
- [ ] Sabido: Low-poly sale al 12,5 % (el simplificador va a mitades); ropa de menos de 500 triángulos, ojos, piercings y rígidas no se reducen.
- [ ] Límite `RATIO_TOL` 0,05 de `probar_niveles_poligonos.gd` (PROVISIONAL; medido 0,50 / 0,25 / 0,125 del cuerpo y del pelo).
- [ ] Vista previa en el Estudio: pestaña Estudio › Foto › «Polígonos». Al cambiar de nivel, el personaje se rehace (~1 s) con la misma pose; abajo dice cuántos triángulos quedan. ¿Se ve igual que el `.glb` exportado con ese nivel? ¿Te sirve para decidir?

### D15 — Especies sencillas

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, ☰ › «Nuevo…», desplegable «Especie».

- [ ] Orco: ¿verde, robusto, panzón y grueso?
- [ ] Enano: ¿bajo y ancho, con manos y pies grandes, sin parecer un niño?
- [ ] Elfo: ¿pálido, esbelto, con orejas de elfo?
- [ ] ¿Las miniaturas del desplegable se ven bien?

### D11a — Hombro que no se hunde

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)`, pestaña Estudio, y posar el brazo arriba, abajo (pegado al cuerpo) y adelante; también con un cuerpo muy musculoso o grueso. Exportar y abrir `heroe.tscn` en un proyecto vacío con «Reposo».

- [ ] ¿El hombro y la axila conservan el volumen, sin hundirse, con el brazo arriba, abajo y adelante?
- [ ] ¿No sale ningún bulto raro, sobre todo en la axila con el brazo pegado al cuerpo?
- [ ] ¿Se ve natural a medio camino (brazo a 45°) y en diagonal (arriba y adelante a la vez)?
- [ ] En el juego (`heroe.tscn`), ¿se ve igual que en el Estudio?
- [ ] Vista principal (pestaña Cuerpo): poner el clip «Atacar» y la pose T; ¿el hombro no se hunde? Al mover un deslizador se ve un momento sin corrección (normal). Medido: brazo muy arriba 5,7 mm y adelante 4,6 mm (más que el límite de 4): ¿aceptable?
- [ ] D11b, pesos del hombro: descartado (empeora todo salvo la pose T).
- [x] Límite `MAX_SINK_MM` de `probar_hombro_correctivo.gd`: **6 mm, aprobado** 2026-12-17 (medido 0,9–1,9 mm neutro y 1,4–3,2 mm extremo).

### F123 — La cadera se mueve en el clip exportado

- [ ] Exporto un personaje con piernas largas, abro la `.tscn` en un proyecto de Godot vacío y juego «Reposo»: los pies pisan el suelo.
- [ ] Igual con BoneMap (importado como humanoide).
- [ ] «Sentarse» o una animación con rodillas dobladas: la cadera baja y los pies no flotan.

## Bloque 9 — Interfaz, ventana y archivos

### F7 — Autoguardado

- [ ] Cambio algo del personaje (por ejemplo la altura), espero unos 2 minutos y cierro el programa **a la fuerza** (matando el proceso, no con la X). Al volver a abrirlo sale «¿Recuperar el personaje sin guardar?» con Recuperar y Descartar.
- [ ] Con Recuperar vuelve el personaje como estaba, sin nombre de archivo y con el punto de «cambios sin guardar». Con Descartar empiezo de cero y la pregunta no vuelve a salir.
- [ ] Si cierro con la X de forma normal (guardando o con «Salir sin guardar»), al abrir no pregunta nada.
- [ ] Las copias quedan en su propia carpeta, separada de proyectos y exportaciones: en Linux `~/.local/share/godot/app_userdata/<nombre del programa>/autoguardado/`; en Windows `%APPDATA%\Godot\app_userdata\<nombre del programa>\autoguardado\`. Solo hay un archivo, `autoguardado.gmolde`.

### F39 — Personajes de ejemplo

Qué es: un menú «Ejemplos» que abre los `.gmolde` de `godot/datos/ejemplos/` como personaje nuevo.

- [ ] Con la carpeta vacía (como está ahora), abro el menú «Ejemplos» (arriba, junto a «Nuevo…»): sale una sola entrada gris «No hay ejemplos». Fallo: sale vacío, no se abre o da error.
- [ ] Copio un `.gmolde` (guardado desde el programa, nombre en minúsculas) a `godot/datos/ejemplos/` y reabro el menú: sale su nombre sin la extensión. Fallo: no aparece o sale con `.gmolde`.
- [ ] Lo elijo: el personaje se carga y arriba pone «Personaje nuevo» con el • de cambios. Fallo: pone el nombre del ejemplo.
- [ ] Pulso «Guardar…»: me pide dónde guardar y el ejemplo no se modifica. Fallo: lo guarda encima sin preguntar.

### F44 — Acceso directo de Linux

- [ ] Descomprimo el `.zip` de Linux: están `gamemolde.desktop` e `icono.png` junto al ejecutable. Fallo: falta alguno.
- [ ] Edito `Exec` e `Icon` con la ruta completa, lo marco «Permitir lanzar» y hago doble clic: abre el programa. Fallo: no arranca.
- [ ] Al copiarlo a `~/.local/share/applications/`, GameMolde sale en el menú con su icono. Fallo: sin icono o sin entrada.

### F89 — Copia de créditos

- [ ] Nada visual cambia (solo `godot/CREDITOS.txt`).

### M50 — La ventana según la plataforma

Abrir el editor: `(ulimit -v 8000000; timeout 900 godot --path godot)`.
- [ ] En PC la barra de arriba y la de abajo están igual que antes (Exportar .glb con Ctrl+E, Probar huesos, animaciones, Más clips…, Límites, expresiones, Exportar en lote…, informe).
- [ ] F1 (Comandos) sigue con la fila «Ctrl + E».
- [ ] En el Taller de Assets siguen los cuatro botones (Generar, Guardar, Equipar, Exportar) y Exportar abre su diálogo `.glb`.
- [ ] Android aún no se puede ver en PC (sin la etiqueta `estudio` del preset, 15.1): lo comprueba `probar_plataforma.gd`.

### M73 — Botones de Deshacer y Rehacer (ya existían)

Cómo abrirlo: `(ulimit -v 8000000; timeout 900 godot --path godot)`, barra superior.

- [ ] ¿Ves los botones de flecha (Deshacer y Rehacer) arriba? ¿Su sitio y tamaño te valen?
- [ ] ¿Se ponen en gris cuando no hay nada que deshacer o rehacer?

### I1 — Barra de poses sobre la vista y menú «Más ▾»

Abrir el editor `(ulimit -v 8000000; timeout 900 godot --path godot)` con la ventana a 1280×720 y luego más grande.

- [ ] La barra de poses (Probar huesos, Animación, Más clips, Límites, Expresión, Prenda base) flota abajo sobre la vista: ¿se lee bien y no tapa demasiado los pies? A 1280×720 ocupa dos líneas.
- [ ] Arrastrar en la vista por los huecos de la barra sigue girando el personaje.
- [ ] Arriba, «Más ▾» abre Copiar código, Pegar código, Exportar en lote, Licencias, Materiales y Ajustes; «Comandos» y el sol/luna siguen sueltos. ¿Te gusta el orden? ¿Sigue ahí en el Taller?
- [ ] A 1280×720 la vista es 53 px más estrecha que antes (antes el panel derecho se salía de la pantalla) y 44 px más alta en todos los tamaños: ¿te vale?

### I2 — Filas de piezas que bajan de línea

Abrir el editor, pestañas Pelo, Ropa y Accesorios, a 1280×720 y más grande; poner una pieza con «Zonas ▸» o «Largo ▸».

- [ ] Cada fila lleva nombre (220 px, los largos bajan a dos líneas) y color; «Zonas ▸», «Largo ▸», «Ajustar ▸», «Colores ▸» y «Colocar» bajan de línea si no caben. ¿Se lee bien?
- [ ] Al abrir un «▸» se cierra el que hubiera abierto (de esta pieza o de otra). ¿Te vale?
- [ ] La columna derecha mide 360 px (antes en Ropa llegaba a 543 y se salía 90 px de la ventana) y la vista es más ancha: a 1280×720, 588 px en vez de 474.

### I3 — Ajustes en tres pestañas

Abrir el editor y pulsar «Ajustes» (menú «Más ▾»), a 1280×720 y más grande.

- [ ] El diálogo cabe entero en 1280×720 (antes medía 762 px de alto y se salía 78 px).
- [ ] Pestaña General: tema, tamaño de la interfaz (con su aviso a más del 100 %) y «Reducir animaciones». ¿Te vale?
- [ ] Pestaña Vista: rejilla, mirada, ojos con vida y «Elegir zona tocando el cuerpo» (su descripción sale al encenderla).
- [ ] Pestaña Luz: estilo, «Volver al de serie» y los 4 grupos; baja con la rueda si no cabe. Todo se aplica y se recuerda como antes.

### I4 — Casillas y botones de color de 32 px

Abrir el editor y mirar Cuerpo («Simetría»), Estilo, Cara y ojos, Taller («Desde imagen»), Ajustes y Materiales.

- [ ] Las casillas («Simetría», «Mantener la diferencia», «Reducir animaciones»…) son más altas y fáciles de pulsar; el tilde sigue donde estaba.
- [ ] Los botones de color son rectángulos de 32 px de alto (antes 20-24). ¿Se ven bien en sus filas?
- [ ] Las filas con casillas o colores no se ven apretadas ni se montan.

### I5 — Ayudas al pasar el ratón

- [ ] Pasa el ratón unos segundos sobre: las pestañas de arriba, «Exportar .glb», «Probar huesos», una barra y su número en Cuerpo, y «Restablecer zona»: sale una frase corta y clara.
- [ ] En el Estudio, sobre «Puño» y «Guardar pose»; en el diálogo Materiales, sobre la lista «Esfera». Dime si alguna frase no se entiende.

## Límites provisionales que aprobó el coordinador hasta tu revisión

Al revisar cada tarea, di si el valor vale o hay que cambiarlo (está marcado `# PROVISIONAL` en el código).

- [ ] SH.14 — Sombra nítida: `SHADOW_REACH` 1,5 m y `ORTHO_REACH` 4 m (`body_view.gd`) y `PHOTO_REACH` 2 m (`studio_view.gd`).
- [ ] SH.15a — Luces de la vista: colores e intensidades de Héroe y Neón (`preview_light.gd`).
- [ ] M56b, M57c y M57d — Receta v3: lados de 6 a 32 (`SIDES`), de 2 a 8 zonas (`ZONES`); en `zone_map.gd`, 256 px para buscar colores (`MAX_SAMPLES_SIDE`) y separación mínima 48 (`MIN_GAP`).

- [ ] M22 — Pelo de varios colores: `COLOR_TOL` 0,02 y `PIXEL_TOL` 0,05.
- [ ] F72 — Giro de agarre: `BACK_GAP_MM` (separación del objeto en la espalda).
- [ ] PO.3 — Tatuajes: máximo 12 por personaje.
- [ ] M23 — Cicatrices, lunares y marcas: límites nuevos de su prueba.
- [ ] M74 — Porcelana: brillo mínimo `GLOSS_PORCELAIN_MIN` 0,7.
- [ ] M27 — Texturas en la ropa: 3 límites de su prueba (fuerza y variación del dibujo).
- [ ] M27b — Textura en el `.glb`: imagen de 1024 px (`SIZE`, `MARGIN`, `STRETCH`) y 4 límites de su prueba.
- [ ] M31b — Pose de reposo de clips propios: aviso a partir de 25° (`REST_DEG`).
- [ ] M52 — Luces del estudio: `TOL` 0,0001 y `MOVED_MIN` 0,01 de `probar_luces_estudio.gd` (medido: órbita 0,62 m, parpadeo 0,076, pulso 0,137 en 0,5 s).
- [ ] F95 — Reservas del revisor: `GLB_MAX_BYTES` 1 730 896 (medido; antes 1 540 000, F34).
- [ ] F95 — Reservas del revisor: `PEN_LIMITS_ON_MM` 72,0 (medido; antes 70,5, F34).
- [ ] F106 — `probar_animacion`: la cadera se mueve más de 5 cm entre capturas (medido 0,42 m). Las capturas de `pruebas/capturas/animacion/` dejan el pie más bajo a 0,2 m del suelo porque la prueba no aplica el `motion_scale` del BoneMap; no afecta al veredicto.
- [ ] M27c — UV sin solapes: `TAU` 0,4 y `CELL` (`uv_atlas.py`); `MAX_OVERLAP` 0,2 % en `probar_uv_atlas.py` (medido: máx. 0,09 %).
- [ ] M33 — Piezas que crecen: «Largo» de ×0,5 a ×2,0.
- [ ] M71a — Dobladillo: ancho `HEM_WIDTH` 0,03 m (`garment_length.gd`).
- [ ] D19a — Dibujo de la piel: recalcular ≤ 2 s (`MAX_MS`; medido 0,36–1,6 s), al menos 100 000 texels por dibujo (`MIN_PAINTED`), costuras: `SEAM_STEP` 32/255 y `SEAM_SHARE` 3 % (medido: 0, 0 y 3 de 1133).
- [ ] D19b — Relieve del dibujo: escama ≥ 0,3 mm más alta que su surco (`MIN_STEP`; medido 1 mm) y surco del `.glb` ≥ 8/255 más oscuro (`MIN_DARK`; medido 14).
- [ ] D20a — Piel transparente: transparencia máxima 0,95 (`SkinClear.MAX`), prepasada 2 mm hacia el fondo (`PUSH`); en `probar_piel_transparente_vista.gd`, `BLUE_SEEN` 0,25 (medido 0,53) y `PREPASS_GAIN` 0,1 (medido 0,29–0,33); alfa del `.glb` ±0,01.
- [ ] D20b — «Fantasma»: transparencia 0,6, borde 0,8, emisión 0,2, suavidad 0,5 (`materiales.json`).
- [ ] D20c — Runas y venas (`probar_brillo_piel.gd`): recalcular ≤ 2 s (`MAX_MS`; medido venas 1,85 s, runas 1,1 s), al menos 50 000 texels por tipo (`MIN_PAINTED`; medido 785 094 y 53 432), costuras `SEAM_STEP` 32/255 y `SEAM_SHARE` 3 % (medido 0 de 1133), con la prenda brilla ≤ 95 % (`DRESSED_SHARE`; medido 84 %). `MAX_MS`, `MIN_PAINTED` y `DRESSED_SHARE` aprobados por mí el 2026-12-17; las costuras siguen provisionales, como en D19. Valores de serie (color naranja, brillo 1, cara, mejillas y manos apagadas) por revisar.
- [ ] D14 — Huesos largos y gruesos: recorridos de las 4 barras (`deslizadores.csv`); grosor medio ±3 % (`GIRTH_TOLERANCE`; medido hasta 0,6 %) y como mucho 10 triángulos dados la vuelta en los extremos (`FLIP_EXTRA`; medido 3 y 4) en `probar_huesos_largos_gruesos.gd`.
- [ ] D14b — Pies en el suelo: a menos de 5 mm (`FLOOR_MM`; medido < 0,1 mm) en `probar_pies_en_el_suelo.gd`; a menos de 0,1 mm el editor no lo mueve (`FootGround.GROUNDED`).
- [ ] M34 — Ojos con vida: parpadeo cada 2,5–6 s, ojos hasta 1,5°, 120°/s, 15 % de doble parpadeo.
- [ ] M45 — Hombros: `UNTANGLE_MM` 3,0 mm en `probar_formas_propias.py` (lo que desenredar mueve un vértice; medido 2,64 mm).
- [ ] M36 — Zonas de daño: `INSIDE_MIN` 0,75 (parte de la zona dentro de su forma).
- [ ] F81 — Parpadeo: hueco máximo `MAX_GAP_MM` 3,21 mm en `probar_expresiones.gd` (medido 3,207 mm en `azar_8`; antes 0,3).
- [ ] M38 / M38b — Mano que agarra: dedos cerrados 85°, puño [40, 80, 60], dedos a 3,5 mm del asa del escudo, `GRIP_RADIUS` 19,5 mm.
- [ ] M39 — Luces: color, fuerza y alcance de antorcha, linterna y orbe; postura «esfera»; 0,1 mm y 0,1° en su prueba.
- [ ] M39b — Luces en el `.glb`: 0,1 mm (sitio de la luz) y 0,1° (dirección del foco) en `probar_luces_glb.gd`.
- [ ] M40 — Exportar optimizado: atlas de 2048 px y límites de su prueba (colores del atlas).
- [ ] M41 — Exageración: el `.glb` a ×2 debe cambiar al menos 1 mm de ancho (`GROW_MM`; medido: 197 mm).
- [ ] M42 — Delineado de abajo y rabillo: simetría de las tiras ≤ 0,05 mm (`SYMMETRY_MM`; medido: 0,0006 mm).
- [ ] M43 — Guardar el .glb en un hilo: `MAX_GAP_MS` 120 ms (segundo peor fotograma al escribir; medido: 58-59 ms con ventana).
- [ ] M44 — Pelo con la cabeza grande: `NEAR` 0,01 m y `FAR` 0,04 m (`hair_contact.gd`) y `EXTRA_MM` 10 mm en `probar_pelo_cabeza_grande.gd` (medido: 7,5 mm con long01; sin el arreglo, 28–34 mm).
- [ ] F85 — Invertidos fuera de la raja en `probar_expresiones.gd` (`MAX_INVERTED`, peor cuerpo, medido el 2026-12-10): parpadeo 36, happy 36, visemas 8, angry 10, surprised 6, sad 2.
- [ ] F87 — `probar_expresiones.py` con parpadeo, fuera de la raja: `MAX_BLINK_INVERTED` 36 (el de Godot; medido 8) y `MAX_BLINK_CROSSED` 18 (medido 18, `blink + eye_spacing_decr`).
- [ ] M53 — Escena del estudio: `MAX_EXTRA` 3 en PC y 1 en Android (`studio_cast.gd`; medido: +145 MB por personaje con ventana, pico 1,96 GB con 2); `TOL` 0,0001 y `POSE_TOL` 0,01 de `probar_escena_estudio.gd` (medido: 0 y 0).
- [ ] M54a — Capas en PNG: `RECT_TOL` 4 px de `probar_capas_estudio.gd` (medido: 0 en las capas planas y 2 en color y líneas, por el contorno).
- [ ] M54d — Hoja de expresiones: `FACE_SPAN` 6 (alto de la celda en distancias entre ojos).
- [ ] M54e — Imagen de referencia: `ALPHA_TOL` 0,03 y `COLOR_TOL` 0,02 de `probar_referencia_estudio.gd` (medido: 0 y 0); opacidad de partida 0,5.
- [ ] M54f — Rejilla de perspectiva: `HORIZON_TOL` 0,5 px y `CELL_TOL` 1,5 px de `probar_rejilla_estudio.gd` (medido: 0,000 y 0,0); cuadro de partida 0,5 m (de 0,1 a 5 m) y alcance 20 m.
- [ ] M60a — `VIEW_PIXEL_MIN` 0,9 y `VIEW_PIXEL_MAX` 0,1 (medido: 1,0 y 0,0) y `UV_BAKED_MAX` 1e-4 (medido 2,3e-5: Godot guarda en 16 bits las UV fuera de 0..1) de `probar_textura_pieza.gd`.
- [ ] M54g — Giro animado: `GIRO_FRAMES` 12 vistas y `GIRO_DELAY_MS` 150 ms (medido: 12 vistas de 811 × 456 en 16:9 a 1× = APNG de 220 KB).
- [ ] M61b3 — Mapa de zonas: tamaño máximo del mapa 2048 px de lado (`pack_library.gd`).
- [ ] M61c — Pintar zonas: `RAY_MS` 50 ms por punto del rayo en `probar_pintar_zonas.gd` (medido 2,8 casco y 3,2 vestido); mapa nuevo de 1024 px si la pieza no trae textura; pincel de 2 a 64 px (de serie 8); las zonas propias empiezan en la 8.
- [ ] D8 — Contorno de la ropa pegada: `SKIN_IN_LINE` 10 px (medido 4) y `HEM_RATIO` 0,5 (medido 0,19 y 0,23) de `probar_contorno_ropa_pegada.gd`.
- [ ] F122 — Leotardo: `SKIN_IN_LINE_LEOTARD` 12 px de `probar_contorno_ropa_pegada.gd` (medido 9; sin máscara, 17). La medida cambia entre pasadas: a veces da 13 y la prueba falla, también antes de SH.10.
- [ ] D9 — Pies al suelo: `FLOAT_MM` 3 mm de `probar_pies_animados.gd` (antes del arreglo, de 10 a 96 mm de error).
- [ ] F123 — Cadera exportada: `FLOOR_MM` 3 mm de `probar_cadera_exportada.gd` (medido 0,7 mm; antes 74,7).
- [ ] M68 — Dientes: `TOUCH` 1 mm (dos labios se tocan) de `probar_dientes.gd`.
- [ ] M71b — Alargar prendas: `HEM_KEEP` 0,03 m, `RING_STEP` 0,02 m, `MIN_GAP` 0,002 m y `FOLLOW_TOL` 0,01 m (`garment_length.gd` y `probar_largo_prendas.gd`; medido: 0 m bajo la piel).
- [ ] D2 — Piercings: espejos a < 2 mm (medido 0,000), seguir a la piel < 0,5 mm (medido 0,064), bolita hundida ≥ −0,5 mm (medido −0,056), ≤ 600 triángulos por pieza (medido 552), máx. 12 piercings, tamaño 3–30 mm, grosor 0,5–4 mm, expresión añadida si mueve el punto ≥ 0,1 mm (`probar_piercings.gd`, `piercing_piece.gd`).
- [ ] D4 — Piezas del Taller: `GRIP_MAX` 1 mm, el mango en el origen del agarre (medido 0,000 mm; `probar_equipar_taller.gd`).
- [ ] D6a — Física en piezas: `REST_MM` 0,1 mm en reposo (medido 0,0005), `SWING_MM` 20 mm de balanceo mínimo al andar (medido 105,6 tiburón, 177,4 kitsune, 223,5 tentáculos), `SKIN_MM` 30 mm el del pelo (medido 0,0); valores de serie rigidez 1,0, arrastre 0,4, gravedad 0 (`probar_fisica_piezas.gd`, `fisica_pack.py`).
- [ ] D6b — Física en faldas: `SKIRT_SHARE` (tela que entra más de 20 mm en las piernas) andar 4 % (medido 3,61), correr 6 % (5,44), atacar 5 % (4,47), sentarse 6,5 % (5,81); `STEP_MM` 30 mm (medido 22,6); 24 cadenas por falda (la ficha decía 8–12: con 12 se metía la tela) (`probar_fisica_faldas.gd`).
- [ ] M69 — Relieve: `DEEP_ABS` 0,02 de `probar_relieve_shader.gd` (hondura media del abdomen con Definición 1 y cuerpo neutro; medido 0,179) y `ABS_DARKER` 0,0015 de `probar_pintar_piel.gd` (cuánto se oscurece el abdomen horneado; medido 0,0028). Aprobados por mí el 2026-12-14. M69e (raja): `MIN_DARK` 200 px (medido 522), `DARK_OUT` 0,1 (medido 0,086) y `CLEFT_DARKER` 0,03 (medido 0,089), en `probar_relieve.py`, `probar_relieve_shader.gd` y `probar_pintar_piel.gd`; fuerza de partida `relief_dark` 0,6.
- [ ] D23 — Sombra de cara limpia: D23a (`probar_cara_sombra.py`) `MAX_MIRROR` 0,01 (medido 0,0036), `MIN_FRONT` 0,03 (medido 0,067), `MIN_FAR` 0,95 (medido 1,000), `MIN_NOSE` 300 px (medido 594), `MAX_ISLANDS` 1 (medido 1); D23b (`probar_cara_sombra_shader.gd`) `FRONT_LIT` 0,99, `FAR_DARK` 0,95 y `NEAR_LIT` 0,95 (medidos 1,000), `HEIGHT_SAME` 0,001 (medido 0,00008); D23c sin límites; borde de serie `face_sdf_soft` 0,02.
- [ ] D17a — Luz continua: `MAX_STEP` 0,02 de `probar_luz_continua.gd` (mayor cambio de luz entre dos de 200 ángulos seguidos; medido 0,0099–0,0116 con luz continua, 0,131 en el anime).
- [ ] D17c — Relieve de verdad: `MIN_DIFF` 0,02 de `probar_relieve_bump.gd` (diferencia mínima de N·L entre una pared del surco y lo plano; medido 0,14–0,21); `RELIEF_HEIGHT` 0,004 m en `toon_soft`.
- [ ] D29 — Cabeza en el juego: `ROT_MAX_DEG` 0,5°, `POS_MAX_MM` 1 mm y `TURN_TOL_DEG` 1° de `probar_cabeza_juego.gd` (medido 0,04°, 0,0002 mm y 90,000°).
- [ ] D29b — Pelo toon en el juego: `TURN_TOL_DEG` 1° de `probar_pelo_toon_juego.gd` (medido 90,000°).
- [x] D1c — Tatuaje con clic: `TOL` 1 cm de `probar_tatuaje_clic.gd` y `PLACE_DEPTH` 0,05 m de `tattoo_paint.gd` (aprobados el 2026-12-14; medido 9,6 mm).
- [ ] M40b2 — Toon de la malla junta: `MAX_TRES` 100 000 bytes de `probar_optimizado_toon.gd` (medido 63 014).
- [ ] D10 — Posar arrastrando: `REACH_MM` 1 mm y `STRETCH_MM` 2 mm de `probar_posar_arrastrando.gd` (medido 0,0002 mm al alcance; estirado, < 1 mm); círculos de 9 px y toque a 24 px.
- [ ] D22b — Ropa holgada (`body_fit.gd`): R 3 cm, 24 vecinos, PEGADO 4 mm, SUELTO 25 mm, zona de 6 cm (percentil 10, de 8 a 12 mm); en `probar_ropa_holgada.gd`, la sudadera baja ≥ 20 % (medido 26 %).
- [ ] D30 — Ropa holgada en movimiento: `MOVE_MM` 10 en `probar_fisica_holgadas.gd`; en `fisica_pack.py`, `ALTO_BAJO` 0,09 m y `BAJO_RODILLA` 0,08 m.
- [ ] D7 — Pelo y piezas que se cruzan: en `probar_contener.gd`, `STILL_MAX` 1 mm (medido 0) y `MS_MAX` 1200 ms (medido ~100 ms un peinado, 959 ms un pantalón largo); en `piece_contain.gd`, `BAND` 3 celdas, `PIERCE` 1 cm y `HEAD_CENTER` (0; 4; 1,2) cm.
