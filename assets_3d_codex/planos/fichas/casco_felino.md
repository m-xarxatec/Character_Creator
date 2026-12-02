# Plano de modelado 3D — Casco felino futurista neón

> Casco integral de moto, negro con detalles rosa neón, con dos orejas de gato en la parte de arriba, visor tintado y un emblema de gato en cada pivote del visor. Sale de la ficha técnica `Ficha técnica de casco felino futurista neon.webp` (vista principal, cuatro vistas, detalles ampliados, alambre, tres variantes de color y despiece). Es un accesorio que se lleva puesto sobre la cabeza de un personaje humano y se exporta a `.glb` para Godot. Hay que seguir las fases del apartado 7 en orden. La revisión visual la hace el usuario al terminar, con los renders.

## 0. Objetivo y entregables

**Objetivo:** generar por código un casco integral felino de estilo anime/cyberpunk, separado en piezas, con cuatro variantes de color y un despiece, listo para Godot.

| Entregable | Ruta (desde `assets_3d_codex/claude_casco_felino/blender/`) |
| --- | --- |
| Script de Blender | `build_casco_felino.py` |
| Archivo de Blender | `casco_felino.blend` |
| Exportación, variante por defecto | `export/casco_felino_neon_pink.glb` |
| Exportaciones, otras variantes | `export/casco_felino_white_pink.glb`, `export/casco_felino_cyan.glb`, `export/casco_felino_purple.glb` |
| Exportación del despiece | `export/casco_felino_despiece.glb` |
| Renders | `renders/` (ver fase 7.10) |
| Imagen de referencia | copiarla a `reference/casco_felino.webp` (hoy está en `assets_3d_codex/planos/`) |

- Nombres de archivo siempre en minúsculas (regla del proyecto).
- El generador existente `claude_casco_felino/generar_casco_felino.py` no se toca: este plano describe una construcción nueva e independiente en Blender.
- **Herramienta:** Blender sin ventana. En este equipo está Blender 5.2.2 LTS (la API de Python usada debe ser compatible con 4.x y 5.x). Comando:
  `(ulimit -v 4000000; timeout 120 blender -b -P build_casco_felino.py)`
  Si Blender faltara, pedir permiso antes de instalarlo (`snap install blender --classic`).
- **Regla:** todo se genera por código y de forma reproducible (mismo script, mismo resultado). Cada pieza es un objeto separado, con el nombre de la tabla del apartado 3 y su origen en el punto indicado en el apartado 4.

## 1. Sistema de coordenadas y escala

- Unidades: metros, escala de la escena 1,0.
- **En Blender:** Z arriba, el casco mira hacia **−Y**, la izquierda del casco (la del personaje) está en **+X**.
- **En el `.glb`:** el exportador glTF convierte a **Y arriba, mirando a +Z** (convención del personaje del proyecto). No girar nada a mano: basta con la opción `export_yup=True` (por defecto).
- **Origen (0, 0, 0):** el centro de la cabeza, que coincide con el centro del elipsoide del hueco interior. En Godot el casco se coloca con un `BoneAttachment3D` del hueso `Head`, desplazado hasta el centro de la cabeza.
- **Simetría:** plano X = 0. Todas las piezas centrales son simétricas (modificador Mirror en X, aplicado antes de exportar); las laterales van en parejas `_L` (+X) y `_R` (−X).

| Medida general | Valor |
| --- | --- |
| Ancho total de la carcasa (X) | 0,244 m (de −0,122 a +0,122) |
| Ancho con los pivotes del visor | 0,268 m (de −0,134 a +0,134) |
| Largo total (Y) | 0,311 m (de −0,158 en la punta de la mentonera a +0,153 en la nuca) |
| Alto de la carcasa (Z) | 0,290 m (de −0,135 en la mentonera a +0,155 en la coronilla) |
| Alto total con orejas | 0,350 m (puntas de las orejas en Z = +0,215) |
| Hueco interior (cabeza) | elipsoide de semiejes 0,085 × 0,105 × 0,125 m, centro en el origen |
| Grosor de pared (forro + carcasa) | 0,022 m en la coronilla y los lados |

## 2. Lectura de la referencia

| Panel de la imagen | Para qué sirve |
| --- | --- |
| Grande, arriba a la izquierda (tres cuartos frontal izquierdo) | Forma general, proporción de las orejas, visor con reflejo, emblema del pivote, franjas rosas y galones claros, correa colgando con hebilla |
| Fila superior derecha: frontal, lateral izquierdo, trasera, lateral derecho | Silueta en cada eje, posición de las orejas, pico de la mentonera, barra de luz trasera, rombos claros traseros |
| Detalle: interior visto desde abajo | Forro acolchado con paneles y almohadillas de mejillas, abertura del cuello |
| Detalle: correa | Correa negra de tejido con hebilla de plástico y una lengüeta rosa |
| Detalle: rejilla de la mentonera | Rejilla con lamas en V apuntando hacia abajo y malla oscura detrás |
| Detalle: oreja | Oreja triangular, cara de dentro hundida con marco de neón y panel rosa luminoso |
| Detalle: visor suelto | Contorno del visor, agujero del pivote en cada extremo, degradado rosa a violeta |
| Alambre (cuatro vistas) | Densidad de malla moderada, costuras de paneles de la carcasa y lamas de la rejilla |
| Variantes de color | Cuatro combinaciones: negro/rosa (principal), blanco/rosa, negro/cian y violeta |
| Despiece | Separación en piezas: tapa superior con orejas, dos molduras laterales, visor, carcasa con forro, disco del pivote, dos tornillos, mentonera y correa |

**Estilo:** superficie dura facetada de ilustración anime/cyberpunk. Volúmenes suaves y redondeados con aristas biseladas marcadas, costuras de paneles hundidas, detalles de neón emisivo y decoraciones planas (galones, franjas) en ligero relieve. Sombreado de ilustración con contorno oscuro; la malla debe ser limpia y de poca densidad (uso en juego).

## 3. Lista de piezas

Empty raíz: **`CatHelmet`** (tipo Plain Axes, en el origen). Todas las piezas son hijas suyas directa o indirectamente.

| N.º | Objeto en Blender | Padre | Descripción | Material |
| --- | --- | --- | --- | --- |
| 1 | `ShellBody` | `CatHelmet` | Carcasa principal: cúpula completa con abertura de cara y de cuello, labio trasero | `Shell` |
| 2 | `Liner` | `ShellBody` | Forro acolchado interior con almohadillas de mejillas | `LinerFabric` |
| 3 | `TopCap` | `CatHelmet` | Tapa superior sobrepuesta (frente, coronilla y nuca alta) | `Shell` |
| 4 | `Ear_L`, `Ear_R` | `TopCap` | Orejas de gato (volumen exterior y cuenco interior) | `Shell`, `EarPanel` |
| 5 | `EarNeon_L`, `EarNeon_R` | `Ear_L` / `Ear_R` | Marco triangular de neón del borde interior de la oreja | `Neon` |
| 6 | `SideFin_L`, `SideFin_R` | `TopCap` | Molduras laterales traseras de la tapa, con línea rosa | `Shell`, `Neon` |
| 7 | `TopVents` | `TopCap` | Toma de aire frontal central y dos ranuras superiores | `ShellDark` |
| 8 | `Visor` | `CatHelmet` | Visor tintado con agujeros de pivote | `Visor` |
| 9 | `VisorPivot_L`, `VisorPivot_R` | `ShellBody` | Disco del pivote del visor | `ShellDark` |
| 10 | `PivotEmblem_L`, `PivotEmblem_R` | `VisorPivot_L` / `_R` | Anillo y cabeza de gato en relieve sobre el disco | `Neon` |
| 11 | `PivotScrew_L`, `PivotScrew_R` | `VisorPivot_L` / `_R` | Tornillos del pivote (ocultos con el casco montado) | `Metal` |
| 12 | `ChinGuard` | `CatHelmet` | Mentonera con pico central | `Shell` |
| 13 | `ChinVent` | `ChinGuard` | Rejilla de lamas en V con malla detrás | `ShellDark`, `Mesh` |
| 14 | `RearLightBar` | `ShellBody` | Barra de luz horizontal en la nuca | `Neon` |
| 15 | `Decal_Cap` | `TopCap` | Galones claros y líneas rosas de la tapa | `Chevron`, `Stripe` |
| 16 | `Decal_Body` | `ShellBody` | Franjas rosas y rombos claros de los lados y la nuca | `Chevron`, `Stripe` |
| 17 | `Decal_Chin` | `ChinGuard` | Galón claro central y franjas rosas laterales de la mentonera | `Chevron`, `Stripe` |
| 18 | `ChinStrap` | `ShellBody` | Correa en U bajo la barbilla | `Strap` |
| 19 | `StrapBuckle` | `ChinStrap` | Hebilla de plástico con lengüeta rosa (lado izquierdo) | `Plastic`, `Stripe` |

## 4. Especificación de cada pieza

Todas las coordenadas son de Blender (Z arriba, frente en −Y). "Elipsoide exterior" significa: centro (0, +0,005, +0,005), semiejes X 0,122, Y 0,148, Z 0,150.

### 4.1 `ShellBody`

- **Forma:** cúpula ovoide del elipsoide exterior, cortada por abajo, con la abertura del cuello y la abertura de la cara (tapada luego por visor y mentonera). La parte trasera baja se ensancha en un labio (como en la vista trasera).
- **Construcción:**
  1. UV sphere de 48 segmentos y 24 anillos, radio 1, escalada a los semiejes del elipsoide exterior y movida a su centro.
  2. Corte inferior con `bmesh.ops.bisect_plane` por el plano que pasa por (Y = −0,10, Z = −0,130) y (Y = +0,12, Z = −0,100) (inclinado 7,8°, la parte delantera más baja); borrar lo de abajo.
  3. Abertura de la cara: booleano Difference con una caja redondeada de X ±0,092, Z de −0,040 a +0,062, que atraviesa desde Y = −0,20 hasta Y = −0,05. Bisel de 0,004 m en el borde (2 segmentos).
  4. Abertura del cuello: booleano Difference con un cilindro elíptico vertical de semiejes X 0,078 y Y 0,088, centrado en (0, +0,010), Z de −0,20 a −0,08.
  5. Hueco interior: modificador Solidify hacia dentro hasta que la cara interior coincida con el elipsoide de la cabeza ampliado (grosor 0,022 m en la coronilla; usar Solidify de 0,022 con `offset = −1`).
  6. Labio trasero: extruir el anillo del borde inferior entre Y = +0,04 y Y = +0,153 hacia fuera 0,008 m y hacia abajo 0,006 m.
  7. Costuras de paneles: dos ranuras de 0,002 m de ancho y 0,0015 m de profundidad (inset + extrusión hacia dentro): una horizontal a Z = −0,075 en la nuca (de X −0,09 a +0,09) y una a cada lado bajando desde el pivote hacia la mentonera.
  8. Modificador Bevel de 0,0015 m, 2 segmentos, por ángulo (30°), y Weighted Normal. Aplicar todos los modificadores.
- **Origen:** (0, 0, 0).

### 4.2 `Liner`

- **Forma:** forro acolchado que recubre el interior, visible por la abertura del cuello y por la de la cara.
- **Construcción:**
  1. Copiar la cara interior de `ShellBody` y desplazarla 0,003 m hacia dentro; Solidify de 0,010 m hacia dentro.
  2. Acolchado: dividir en paneles mediante caras con inset de 0,002 m y extrusión hacia dentro de 0,0015 m siguiendo una rejilla de 6 columnas por 4 filas sobre la cúpula (paneles de 0,05 m aproximadamente).
  3. Almohadillas de mejillas: dos volúmenes de 0,070 × 0,050 × 0,014 m (largo Y × alto Z × grosor), en X ±0,072, Y −0,035, Z −0,085, pegados a la cara interior; bisel de 0,004 m, 3 segmentos.
  4. Borde inferior enrollado: un anillo de 0,006 m de radio sobre el contorno de la abertura del cuello.
- **Origen:** (0, 0, 0).

### 4.3 `TopCap`

- **Forma:** capa sobrepuesta que cubre la parte superior: frente por encima del visor, coronilla y nuca alta. Su borde delantero forma la ceja del visor con una punta en V hacia abajo en el centro.
- **Construcción:**
  1. Duplicar las caras del elipsoide exterior con Z > +0,060 (por delante) a Z > +0,025 (por detrás), interpolando el borde de forma lineal con Y.
  2. Desplazarlas 0,002 m hacia fuera y Solidify de 0,008 m hacia fuera.
  3. Borde delantero: entre X ±0,092 coincide con Z = +0,066; en el centro baja en V hasta Z = +0,056 (punta de la ceja, 0,02 m de ancho a cada lado).
  4. Cresta central: una arista suave a lo largo de X = 0 desde la ceja hasta la coronilla (subir 0,002 m la fila central de vértices).
  5. Bevel 0,002 m, 2 segmentos en todos los bordes libres; Weighted Normal.
- **Origen:** (0, 0, +0,155) (coronilla).

### 4.4 `Ear_L` y `Ear_R`

- **Forma:** pirámide triangular de oreja de gato, ligeramente curva, de punta afilada. Cara delantera hundida en cuenco; cara trasera lisa y convexa (vista trasera: orejas totalmente negras).
- **Medidas:** alto 0,088 m, ancho de la base 0,082 m, fondo de la base 0,045 m, profundidad del cuenco 0,014 m, borde del cuenco 0,005 m.
- **Posición:** centro de la base de `Ear_L` en (+0,072, +0,005, +0,130), hundido 0,010 m en la tapa. `Ear_R` en espejo (X −0,072).
- **Rotación de `Ear_L`:** 18° hacia fuera (alrededor de Y, la punta hacia +X) y 8° hacia atrás (alrededor de X, la punta hacia +Y). Puntas finales en X ±0,100, Z +0,215.
- **Construcción:**
  1. Perfil triangular de base 0,082 m y alto 0,088 m en el plano XZ, con los lados ligeramente convexos (3 vértices intermedios por lado, abombados 0,004 m).
  2. Extruir 0,045 m en Y y estrechar la parte trasera hasta 0,6 en la punta (escala de la cara trasera hacia la punta), para que el lomo sea redondeado.
  3. Cara delantera: inset de 0,005 m y extrusión de 0,014 m hacia dentro (cuenco). Las caras del fondo del cuenco llevan el material `EarPanel`; el resto `Shell`.
  4. Bevel 0,0015 m, 2 segmentos; aplicar.
- **Origen:** centro de la base.

### 4.5 `EarNeon_L` y `EarNeon_R`

- **Forma:** tubo fino que recorre el borde interior del cuenco formando un triángulo (marco luminoso del detalle de la oreja).
- **Construcción:** curva poligonal cerrada de 3 tramos, 0,003 m hacia dentro del borde del cuenco y 0,002 m por delante del fondo; `bevel_depth` 0,0018 m, `bevel_resolution` 1; convertir a malla.
- **Posición y rotación:** las de su oreja (hijo con transformación local nula).
- **Origen:** el de su oreja.

### 4.6 `SideFin_L` y `SideFin_R`

- **Forma:** moldura curva y alargada, como una aleta corta, pegada al lateral trasero de la tapa, por detrás y por debajo de cada oreja. Lleva una línea rosa a lo largo.
- **Medidas:** largo 0,075 m (siguiendo la superficie), ancho 0,018 m, grosor 0,006 m; el extremo trasero termina en punta.
- **Posición de `SideFin_L`:** centro en (+0,112, +0,065, +0,070), tangente a la tapa, inclinada 35° (el extremo trasero más bajo). `SideFin_R` en espejo.
- **Construcción:** tira de 8 × 2 caras proyectada sobre la tapa (modificador Shrinkwrap a `TopCap`, offset 0,002 m, aplicado), Solidify 0,006 m, bevel 0,001 m. Línea rosa: las caras centrales del lado exterior con inset de 0,0015 m y material `Neon`, elevadas 0,0005 m.
- **Origen:** su centro.

### 4.7 `TopVents`

- **Toma frontal:** pieza en forma de ojo (rombo de puntas redondeadas) de 0,026 × 0,010 m, en (0, −0,140, +0,095), con dos lamas horizontales hundidas 0,002 m.
- **Ranuras superiores:** dos ranuras de 0,030 × 0,004 m en (±0,045, −0,060, +0,140), orientadas hacia atrás.
- **Construcción:** planos proyectados sobre la tapa con Shrinkwrap (offset 0,001 m), Solidify de 0,003 m, ranuras con inset y extrusión hacia dentro de 0,002 m.
- **Origen:** (0, −0,140, +0,095).

### 4.8 `Visor`

- **Forma:** lámina curva que cubre la abertura de la cara y se prolonga hasta los pivotes a ambos lados. Borde superior pegado a la ceja de la tapa; borde inferior casi recto que sube hacia los pivotes. En cada extremo, una lengüeta redondeada con un agujero de pivote.
- **Medidas:** de X −0,128 a +0,128; en el centro, Z de −0,048 a +0,064; grosor 0,003 m; separado 0,006 m de la carcasa.
- **Construcción:**
  1. Tomar la franja del elipsoide exterior ampliado 0,006 m entre Z = −0,048 y Z = +0,064 con Y < +0,005.
  2. Recortar el contorno: el borde inferior sube de Z = −0,048 (centro) a Z = −0,015 en los extremos; los extremos acaban en lengüetas semicirculares de radio 0,022 m centradas en los pivotes.
  3. Agujero de pivote de radio 0,005 m en el centro de cada lengüeta; dos agujeros pequeños de radio 0,0015 m por delante de cada pivote (los del detalle del visor).
  4. Solidify 0,003 m; bevel 0,0008 m en el contorno.
- **Origen:** (0, 0, +0,010), en el eje de giro de los pivotes, para poder abrirlo girando en X.

### 4.9 `VisorPivot_L` y `VisorPivot_R`

- **Forma:** disco grueso con borde biselado y un escalón interior.
- **Medidas:** radio 0,026 m, grosor 0,010 m; escalón a radio 0,022 m hundido 0,002 m.
- **Posición:** `VisorPivot_L` en (+0,126, 0,000, +0,010), eje del disco en X. `VisorPivot_R` en espejo.
- **Construcción:** cilindro de 32 lados con rotación Y = 90°, bevel 0,0015 m en las aristas exteriores, inset + extrusión para el escalón.
- **Origen:** centro de la cara interior del disco.

### 4.10 `PivotEmblem_L` y `PivotEmblem_R`

- **Forma:** anillo fino más una cabeza de gato de frente (círculo con dos orejas triangulares y dos ojos rasgados huecos), en relieve sobre el disco.
- **Medidas:** anillo de radio exterior 0,021 m, ancho 0,003 m; cabeza de gato de 0,018 m de ancho y 0,017 m de alto con las orejas; relieve 0,0015 m.
- **Construcción:** perfiles 2D con curvas convertidas en malla, extruidos 0,0015 m; los ojos son agujeros (booleano). Se colocan sobre la cara exterior del disco.
- **Origen:** el de su disco.

### 4.11 `PivotScrew_L` y `PivotScrew_R`

- **Forma:** tornillo de cabeza redonda.
- **Medidas:** cabeza de radio 0,004 m y alto 0,002 m; vástago de radio 0,0018 m y largo 0,014 m.
- **Posición:** coaxial con su disco, la cabeza oculta bajo él (X ±0,124), el vástago hacia dentro.
- **Origen:** centro de la cabeza.

### 4.12 `ChinGuard`

- **Forma:** pieza que cubre la parte de abajo de la cara, desde debajo del visor hasta la barbilla, y envuelve por los lados hasta la mitad de la mejilla. En el centro forma un pico en V que sobresale (la "nariz" bajo el visor) y la parte de abajo termina en punta (vista frontal).
- **Medidas:** de X −0,122 a +0,122; de Y −0,158 (pico) a Y +0,020 (extremos laterales); de Z −0,135 a −0,046.
- **Construcción:**
  1. Franja del elipsoide exterior ampliado 0,003 m entre Z = −0,135 y Z = −0,046 con Y < +0,020.
  2. Pico: mover hacia delante (−Y) 0,012 m la fila central de vértices, con caída lineal hasta X ±0,040; esto crea la arista central en V.
  3. Punta inferior: bajar el vértice central del borde de abajo hasta Z = −0,140.
  4. Abertura de la rejilla: booleano Difference con un trapecio centrado en X = 0, de 0,060 m de ancho arriba y 0,034 m abajo, Z de −0,120 a −0,068.
  5. Solidify 0,008 m hacia dentro; bevel 0,0015 m, 2 segmentos.
- **Origen:** (0, −0,158, −0,050) (pico).

### 4.13 `ChinVent`

- **Forma:** cuatro lamas en V con el vértice hacia abajo, encajadas en la abertura de la mentonera, y una malla oscura plana detrás.
- **Medidas:** lamas de 0,004 m de alto y 0,006 m de fondo, separadas 0,010 m, entre Z = −0,115 y Z = −0,075. Malla: placa de 0,002 m, 0,006 m por detrás de las lamas.
- **Construcción:** cada lama es una tira en V extruida y recortada al contorno del trapecio; la malla es un plano con el material `Mesh`.
- **Origen:** (0, −0,152, −0,094).

### 4.14 `RearLightBar`

- **Forma:** barra luminosa horizontal de puntas redondeadas en la nuca, dentro de un hueco.
- **Medidas:** 0,060 m de ancho, 0,007 m de alto, sobresale 0,002 m; hueco en la carcasa de 0,066 × 0,011 m, 0,002 m de profundidad.
- **Posición:** centro en (0, +0,151, −0,045), siguiendo la curva de la carcasa (Shrinkwrap).
- **Origen:** su centro.

### 4.15 Decoraciones `Decal_Cap`, `Decal_Body` y `Decal_Chin`

Todas son geometría fina proyectada sobre su pieza: planos dibujados con su contorno, Shrinkwrap a la pieza (offset 0,0008 m), Solidify 0,0012 m, aplicados. Simétricas con Mirror en X salvo que se indique.

| Objeto | Elemento | Material | Posición (lado +X; se refleja en −X) | Medida |
| --- | --- | --- | --- | --- |
| `Decal_Cap` | Galón (V tumbada apuntando hacia delante) | `Chevron` | centro (+0,105, −0,040, +0,085) | brazos de 0,040 × 0,010 m, ángulo de 70° |
| `Decal_Cap` | Dos líneas rosas finas delante de las orejas | `Stripe` | de (+0,040, −0,110, +0,115) a (+0,085, −0,060, +0,125) | 0,003 m de ancho |
| `Decal_Cap` | Línea rosa central en la ceja (solo en el centro) | `Stripe` | (0, −0,147, +0,072) | 0,030 × 0,003 m |
| `Decal_Body` | Franja rosa inclinada bajo el pivote | `Stripe` | centro (+0,118, +0,040, −0,060) | paralelogramo de 0,050 × 0,012 m, inclinado 30° |
| `Decal_Body` | Galón claro trasero | `Chevron` | centro (+0,095, +0,105, −0,010) | paralelogramo de 0,035 × 0,012 m |
| `Decal_Body` | Rombo claro en la nuca | `Chevron` | centro (+0,060, +0,140, −0,040) | rombo de 0,014 × 0,018 m |
| `Decal_Chin` | Galón claro central (V con vértice abajo, sobre la rejilla) | `Chevron` | centro (0, −0,154, −0,060); sin espejo | brazos de 0,030 × 0,008 m |
| `Decal_Chin` | Dos franjas rosas paralelas en cada lado | `Stripe` | centros (+0,100, −0,095, −0,100) y (+0,108, −0,075, −0,115) | paralelogramos de 0,040 × 0,010 m, inclinados 35° |

- **Origen:** el de su pieza padre.

### 4.16 `ChinStrap`

- **Forma:** correa plana de tejido que sale del interior de cada mejilla y cuelga formando una U bajo la barbilla.
- **Medidas:** ancho 0,020 m, grosor 0,0025 m.
- **Recorrido (curva):** (+0,080, −0,010, −0,100) → (+0,070, −0,020, −0,165) → (0, −0,035, −0,185) → (−0,070, −0,020, −0,165) → (−0,080, −0,010, −0,100).
- **Construcción:** curva Bézier con ese recorrido y un perfil rectangular de 0,020 × 0,0025 m como bisel (o barrido de un rectángulo), convertida a malla; costuras de borde con un inset de 0,0015 m hundido 0,0004 m.
- **Origen:** (0, −0,035, −0,185).

### 4.17 `StrapBuckle`

- **Forma:** hebilla de plástico de enganche lateral (macho y hembra en una sola pieza visual) con una lengüeta rosa.
- **Medidas:** 0,032 × 0,022 × 0,008 m; lengüeta rosa de 0,012 × 0,016 × 0,002 m en su cara exterior.
- **Posición:** centro en (+0,074, −0,018, −0,150), alineada con la correa (lado izquierdo, el visible en la vista principal).
- **Construcción:** caja con bevel de 0,002 m; ranura central con inset y extrusión de 0,002 m; dos ventanas laterales para el paso de la correa (booleano).
- **Origen:** su centro.

## 5. Materiales

Todos son Principled BSDF compatibles con glTF. Sin nodos procedurales; el degradado del visor se resuelve con color por vértice (ver nota).

| Material | Color base | Metallic | Roughness | Extras |
| --- | --- | --- | --- | --- |
| `Shell` | `#241A22` | 0,0 | 0,35 | Coat 0,5, coat roughness 0,1 |
| `ShellDark` | `#16111A` | 0,0 | 0,55 | — |
| `LinerFabric` | `#2A2228` | 0,0 | 0,95 | — |
| `EarPanel` | `#FF5FA8` | 0,0 | 0,40 | Emisión `#FF4FA0`, fuerza 2,0 |
| `Neon` | `#FF2E8A` | 0,0 | 0,30 | Emisión `#FF2E8A`, fuerza 5,0 |
| `Stripe` | `#E8337E` | 0,0 | 0,40 | Emisión `#E8337E`, fuerza 1,2 |
| `Chevron` | `#C8B4B2` | 0,0 | 0,45 | — |
| `Visor` | `#8A2A6A` | 0,0 | 0,05 | Alpha 0,80 (Blend), IOR 1,5; degradado por color por vértice de `#FF4FA0` (abajo) a `#4A1A50` (arriba) |
| `Mesh` | `#0D0A0E` | 0,0 | 0,90 | — |
| `Metal` | `#6E6670` | 1,0 | 0,35 | — |
| `Strap` | `#1E1A1E` | 0,0 | 0,85 | — |
| `Plastic` | `#2B2530` | 0,0 | 0,50 | — |

**Variantes de color.** El script tiene una función `apply_colorway(name)` que solo cambia los valores de color y emisión de los materiales anteriores (la geometría no cambia). Las variantes:

| Material / valor | `neon_pink` (principal) | `white_pink` | `cyan` | `purple` |
| --- | --- | --- | --- | --- |
| `Shell` color | `#241A22` | `#ECE6E8` | `#1C1B20` | `#3B2350` |
| `ShellDark` color | `#16111A` | `#3A3338` | `#121116` | `#24152F` |
| `EarPanel` color / emisión | `#FF5FA8` | `#FF5FA8` | `#5FE8F5` | `#C98BFF` |
| `Neon` color / emisión | `#FF2E8A` | `#FF2E8A` | `#18D8F0` | `#B04BFF` |
| `Stripe` color / emisión | `#E8337E` | `#E8337E` | `#1FB8D0` | `#9A45E0` |
| `Chevron` color | `#C8B4B2` | `#5A4E55` | `#B8C4C8` | `#C9B6D8` |
| `Visor` color | `#8A2A6A` | `#7A1F5A` | `#1A7F8F` | `#6A2C9E` |
| Degradado del visor (abajo → arriba) | `#FF4FA0` → `#4A1A50` | `#FF4FA0` → `#3A1238` | `#3FE0F0` → `#0E3440` | `#B06BFF` → `#2C1446` |

En `white_pink`, `Liner`, `Strap` y `Plastic` siguen oscuros (así se ve en la referencia).

## 6. Topología y presupuesto de polígonos

- Uso: accesorio de personaje para juego en tiempo real (Godot, PC y Android). Total entre **9 000 y 15 000 triángulos**.

| Pieza | Límite de triángulos |
| --- | --- |
| `ShellBody` | 3 500 |
| `Liner` | 2 500 |
| `TopCap` | 1 800 |
| `Ear_L` + `Ear_R` (cada una) | 500 |
| `EarNeon_L` + `EarNeon_R` (cada uno) | 150 |
| `SideFin_L` + `SideFin_R` (cada una) | 150 |
| `TopVents` | 300 |
| `Visor` | 900 |
| `VisorPivot_*` + `PivotEmblem_*` + `PivotScrew_*` (por lado) | 700 |
| `ChinGuard` + `ChinVent` | 1 200 |
| `RearLightBar` | 100 |
| `Decal_*` (las tres juntas) | 900 |
| `ChinStrap` + `StrapBuckle` | 500 |

- Quads mientras se modela; triangular al exportar (opción del exportador), sin n-gons en el `.glb`.
- Normales hacia fuera y coherentes (`bmesh.ops.recalc_face_normals`); sombreado suave con normales personalizadas por Weighted Normal o "auto smooth" por ángulo de 30°.
- Sin vértices duplicados (merge por distancia de 0,0001 m) ni caras internas.
- UV automáticas por pieza con Smart UV Project (ángulo 66°, margen 0,02). No hay texturas pintadas.
- Todos los modificadores aplicados y escala de objeto 1,0 antes de exportar.

## 7. Fases de trabajo

### 7.1 Preparación
- Crear `claude_casco_felino/blender/` con `reference/`, `export/` y `renders/`, y copiar la imagen a `reference/casco_felino.webp`.
- Script base `build_casco_felino.py`: vaciar la escena, unidades métricas, crear el Empty `CatHelmet`, funciones auxiliares (crear material, aplicar modificadores, proyectar con Shrinkwrap, reflejar en X).
- Cámaras de render (todas apuntando a (0, 0, +0,02), lente 85 mm, fondo blanco plano):

| Cámara | Posición |
| --- | --- |
| `Cam_Front` | (0, −0,95, +0,02) |
| `Cam_Side_L` | (+0,95, 0, +0,02) |
| `Cam_Back` | (0, +0,95, +0,02) |
| `Cam_Side_R` | (−0,95, 0, +0,02) |
| `Cam_Hero` | (+0,62, −0,68, +0,30) (tres cuartos, como la vista principal) |
| `Cam_Below` | (0, −0,05, −0,90), mirando hacia arriba (interior) |

- Luces: una de área principal de 60 W en (+0,6, −0,6, +0,8), una de relleno de 20 W en (−0,7, −0,3, +0,3) y una de contorno de 40 W en (0, +0,8, +0,5). Motor EEVEE con bloom/brillo activado para que se vea el neón.

### 7.2 Pieza principal
- `ShellBody` según 4.1.

### 7.3 Tapa y orejas
- `TopCap` (4.3), `Ear_L`/`Ear_R` (4.4) y `EarNeon_L`/`EarNeon_R` (4.5).

### 7.4 Visor y pivotes
- `Visor` (4.8), `VisorPivot_L`/`_R` (4.9), `PivotEmblem_L`/`_R` (4.10) y `PivotScrew_L`/`_R` (4.11).

### 7.5 Mentonera
- `ChinGuard` (4.12) y `ChinVent` (4.13).

### 7.6 Detalles
- `SideFin_L`/`_R` (4.6), `TopVents` (4.7), `RearLightBar` (4.14) y las decoraciones `Decal_Cap`, `Decal_Body`, `Decal_Chin` (4.15).

### 7.7 Interior y correa
- `Liner` (4.2), `ChinStrap` (4.16) y `StrapBuckle` (4.17).

### 7.8 Materiales y variantes
- Crear los materiales del apartado 5, asignarlos por cara y pintar el color por vértice del degradado del visor.
- Implementar `apply_colorway(name)` con los valores de la tabla de variantes; la variante activa al guardar el `.blend` es `neon_pink`.

### 7.9 Despiece
- Duplicar la jerarquía en una colección `Exploded` y aplicar estos desplazamientos (coordenadas de Blender, en metros) a cada pieza raíz de su grupo; los hijos se mueven con su padre.

| Pieza | Desplazamiento (X, Y, Z) |
| --- | --- |
| `ShellBody` (con `Liner`, pivotes, `RearLightBar`, `Decal_Body`) | (0, 0, 0) |
| `TopCap` (con orejas, neón, `TopVents`, `Decal_Cap`) | (0, 0, +0,140) |
| `SideFin_L` / `SideFin_R` | (+0,100 / −0,100, +0,030, +0,160) |
| `Visor` | (0, −0,180, +0,020) |
| `VisorPivot_L` / `VisorPivot_R` (con emblema) | (+0,110 / −0,110, 0, 0) |
| `PivotScrew_L` / `PivotScrew_R` | (+0,170 / −0,170, 0, −0,030) |
| `ChinGuard` (con `ChinVent` y `Decal_Chin`) | (0, −0,140, −0,110) |
| `ChinStrap` (con `StrapBuckle`) | (0, 0, −0,140) |

- Para el despiece, `SideFin_*`, `VisorPivot_*` y `PivotScrew_*` se desemparentan conservando la transformación antes de moverlos.

### 7.10 Exportación y renders
- Exportar con el exportador glTF de Blender: formato `GLB`, `export_yup=True`, solo la jerarquía de `CatHelmet` (o de su copia en `Exploded`), modificadores aplicados, triangulado, materiales, color por vértice, sin animaciones, sin Draco.
- Un `.glb` por variante (llamando a `apply_colorway` antes de cada exportación) y uno del despiece con la variante `neon_pink`; rutas del apartado 0.
- Guardar `casco_felino.blend`.
- Renders PNG de 1 024 × 1 024 en `renders/`: `front.png`, `side_l.png`, `back.png`, `side_r.png`, `hero.png`, `below.png` (variante principal); `hero_white_pink.png`, `hero_cyan.png`, `hero_purple.png`; `exploded.png` (desde `Cam_Hero` alejada a (+0,95, −1,05, +0,45)).

## 8. Notas para resolver dudas

- **La imagen manda en forma y estilo; este plano manda en nombres, medidas, archivos y presupuesto.**
- **No se modelan:** el reflejo de la ciudad en el visor, los fondos y marcos de los paneles, los contornos negros de la ilustración, los brillos pintados ni el resplandor alrededor del neón (el resplandor lo da la emisión con bloom en el motor).
- **Acercarse al estilo de la ilustración:** si se quiere un render con aspecto dibujado, se puede activar en una escena aparte un contorno con Line Art (grosor 1,5 px, color `#1A0F18`) y un sombreado toon, sin tocar los materiales que se exportan. En Godot, el aspecto anime lo da el shader del proyecto.
- **Partes deducidas porque no se veían:**
  - La cara trasera de las orejas: lisa, negra y convexa (en la vista trasera no hay neón detrás).
  - El interior completo del forro: se deduce del detalle visto desde abajo; detrás de la mentonera el forro sigue la misma pared.
  - Los tornillos van dentro del pivote, ocultos con el casco montado (solo se ven en el despiece).
  - La parte de abajo de la mentonera: cerrada y lisa.
- **Decisiones tomadas ante ambigüedades:**
  - Las dos piezas curvas pequeñas del despiece (arriba a izquierda y derecha) se interpretan como molduras laterales traseras de la tapa (`SideFin_L`/`_R`), situadas por detrás y por debajo de las orejas.
  - El visor es semitransparente (alpha 0,80): en la referencia casi no se ve la cara, pero se lee como cristal tintado. En el juego, si se ve el interior vacío, se puede subir el alpha.
  - Las franjas rosas de la carcasa se tratan como emisivas de baja intensidad (1,2) porque en la ilustración destacan casi como el neón; el neón de verdad (orejas, emblema, barra trasera, líneas de las molduras) es más intenso (5,0).
  - La hebilla va solo en el lado izquierdo (+X), como en la vista principal y en el detalle de la correa.
  - En la variante violeta, la carcasa se lee violeta oscura y no negra.
  - El origen se ha puesto en el centro de la cabeza (no en la base del casco) para encajarlo con el hueso `Head`; el tamaño del hueco corresponde a una cabeza adulta media. Para otras cabezas se escala el objeto raíz en Godot.
- **Ante cualquier decisión visual no cubierta** (colores, formas, piezas nuevas), Claude Code debe preguntar al usuario antes de decidir. Las decisiones técnicas (orden interno del script, número exacto de segmentos dentro del presupuesto, nombres de funciones) puede tomarlas libremente.
