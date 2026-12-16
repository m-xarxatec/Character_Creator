# D14 — Huesos largos y gruesos

> Ficha del 2026-12-16 (nivel: fuerte, Opus 5.5 high). Fila D14 del listado. Es el paso 16.1 de
> `ruta/pasos/16_especies_y_extremos.md`, con el diseño de `ruta/ARQUITECTURA.md` §2.2 (capas 3 y 5) y la decisión D23 a)
> (`ruta/DECISIONES.md`: siguen siendo «Proporción», con prefijos `largo:` y `grosor:`). Escrita tras leer
> `deslizadores.csv`, `proportions.gd`, `shape_weights.gd`, `character_updater.gd`, `skeleton_refit.gd`,
> `bone_refit.gd`, `t_pose.gd`, `character_baker.gd`, `mesh_baker.gd`, `body_piece.gd`, `pose_retarget.gd`,
> `random_roll.gd`, `exaggerate.gd`, `preset.gd` y las pruebas que cuentan deslizadores. Rama `trabajo-b`.
> Después viene D15 (elfo, orco, enano y gigante), que lo necesita.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** brazos y piernas más largos o más gruesos, cada lado por su cuenta, sin cizalla al animar.
**Hecho cuando:**
1. Brazos y Piernas tienen dos deslizadores nuevos cada una, de dos lados: «Hueso largo» y «Hueso grueso».
2. «Hueso largo» alarga brazo + antebrazo (o muslo + pierna) a lo largo del hueso; mano y pie no cambian de tamaño.
   «Hueso grueso» engorda brazo + antebrazo (o muslo + pierna) alrededor del hueso, sin alargarlo.
3. Izquierda y derecha pueden ser distintas; Simetría (F10, también relativa), Deshacer, Aleatorio con candados (F6),
   Exageración (M41) y las medidas en cm (F5/F18) siguen funcionando con ellos sin código propio.
4. Con todo en 0,5, la malla y el `.glb` sin pelo son idénticos a hoy (sha256). El preset solo cambia en las 8 claves
   nuevas a 0,5 (como en cada deslizador nuevo; uno viejo carga igual, con ellas en neutro).
5. `.glb` con valores extremos: 56 huesos, pose T, escala 1, pesos válidos, sin más triángulos invertidos que el neutro
   (medido) y, al animar, la distancia entre articulaciones no cambia (sin cizalla).

## 2. Qué hay ya y qué falta

| Ya existe | Qué cubre | Qué no cubre |
| --- | --- | --- |
| `arm_length`, `leg_length` (Forma, un lado) | Largo de brazos y piernas, los dos a la vez | Un lado distinto del otro; mucho recorrido |
| `arm_thickness`, `thigh`, `calf` (Forma, un lado) | Grosor de brazo, muslo y pantorrilla | Un lado distinto; antebrazo; mucho recorrido |
| `arm_muscle`, `shoulder_muscle` (Forma, dos lados) | Músculo por lado | Largo y grosor del hueso |
| `hand_size`, `foot_size` (Proporción, dos lados) | Mano y pie por lado (escala uniforme en la pose) | Brazo y pierna |
| `height` (Proporción, ×0,65–1,15) | Altura de todo | Proporciones de las extremidades |
| Simetría relativa (F10), Aleatorio (F6), Exageración (M41), medidas (F5/F18) | Valen para cualquier fila Forma o Proporción de la tabla, con `_l`/`_r` | — |

Las formas de MPFB de largo y grosor (`measure-*`) son simétricas: no hay una por lado. Partirlas por lado obliga a
regenerar `cuerpo.glb` con Blender. Por eso el largo y el grosor por lado van por el esqueleto (D23), no por formas.

## 3. Decisión del usuario (tomada el 2026-12-16: **a**, y Aleatorio las mueve)

Cualquier deslizador nuevo que se vea en el panel cambia cuentas **aprobadas** de pruebas viejas (regla 9) y, si va en la
tabla, los archivos de `datos/` y sus sha256 del manifiesto. Hace falta tu OK.

| # | Opción | Qué cambia fuera del núcleo | Recomendación |
| --- | --- | --- | --- |
| a | **4 filas nuevas en la tabla** (como dice D23): Brazos y Piernas › «Hueso largo» y «Hueso grueso», de dos lados (8 valores). Cada fila mueve los dos huesos de la extremidad a la vez | `deslizadores.csv` (+4 filas), los 3 presets de `datos/humana/presets/` (+8 claves a 0,5, para que sigan «completos»), 4 sha256 en `manifiesto.json` (a mano, sin Blender y sin cambiar su formato ni su `version`). Pruebas viejas: `probar_carga` 74 → 78 filas, `probar_panel` `ROWS` 85 → 93, `probar_proporciones` 10 → 18 valores, `pruebas/fase_2/probar_deslizadores.py` (Blender) acepta `largo:`/`grosor:` además de `escala:` | **a** |
| b | Como a, pero un deslizador por hueso (brazo, antebrazo, muslo, pierna × largo y grosor: 8 filas, 16 valores) | Lo mismo con más números: 74 → 82, 85 → 101, 10 → 26; el panel de Brazos y Piernas crece mucho | Solo si quieres afinar cada tramo |
| c | Filas fuera de la tabla, definidas en el núcleo | Igual cambia `probar_panel` y `probar_presets` (cuentas), y esconde datos de la especie en el código; contradice D23 («en la tabla es una fila») | No |

Una frase por opción: **a)** cuatro barras nuevas en la tabla, lo más simple y lo que ya decidimos en D23; **b)** ocho
barras, más control pero más ruido en el panel; **c)** sin tocar la tabla, pero tocando igual las pruebas y peor
ordenado.

Otra pregunta menor (con recomendación, no bloquea): **Aleatorio** también moverá estas barras (igual en los dos
lados, entre 0,2 y 0,8 como las demás). Si prefieres que no, van a `RandomRoll.KEEP`. Recomendación: que las mueva.

## 4. Qué no entra

- Rangos ampliados de Altura para gigante y enano, y el resto de D15 (presets y piezas de especie): otro encargo.
  Cambiar el rango de `height` cambiaría lo que significan los presets ya guardados.
- Largo y grosor de otros huesos (cuello, torso, dedos) y patas de animal (16.6).
- (El editor que apoya los pies en el suelo entró después, a petición del usuario: D14b, §9.)
- Normales exactas en vivo (ver §8): solo al exportar.

## 5. Archivos (con la opción a)

- Datos: `godot/datos/humana/deslizadores.csv` (+4 filas), `presets/anime.json`, `femenino.json`, `masculino.json`
  (+8 claves a 0,5), `manifiesto.json` (4 sha256).
- Núcleo nuevo: `godot/addons/creador/limb_bones.gd` (lee `largo:`/`grosor:`, calcula los factores y los aplica).
- Núcleo: `proportions.gd` (`scales` solo lee `escala:`; cabecera), `character_updater.gd` (llama a `LimbBones.apply`
  justo después de `SkeletonRefit.apply`), `mesh_baker.gd` (normales con la inversa traspuesta si la matriz no es
  conforme).
- App: `godot/app/textos/ayuda_deslizadores.csv` (ayuda y extremos de los 4 ids).
- Pruebas: nueva `pruebas/godot/probar_huesos_largos_gruesos.gd`; con OK, las 4 cuentas del §3.
- Documentos: listado, `PLAN.md`, `revision-visual.md` (sección D14), `CLAUDE.md` (Proporción: «escala de hueso:
  `escala:`, `largo:`, `grosor:`», texto ya preparado en `ruta/propuesta_CLAUDE.md`).

**No se tocan:** `glb_exporter.gd`, `character_baker.gd`, `skeleton_refit.gd`, `t_pose.gd`, `pose_retarget.gd`,
`body_piece.gd`, `blender/`, `cuerpo.glb`, `articulaciones.json`, el formato del preset (`VERSION` 4) y el del manifiesto.

## 6. Diseño (una frase cada decisión)

1. Filas: `arm_bone_length` y `arm_bone_girth` (zona Brazos, tras `arm_muscle`), `leg_bone_length` y `leg_bone_girth`
   (zona Piernas, tras `calf`); tipo Proporción, lados 2, neutro 0,5. Nombres de 11–12 letras (caben sin corto).
2. Notación: `largo:UpperArm+LowerArm=0.7` / `=1.3` y `grosor:UpperArm+LowerArm=0.7` / `=1.6`; piernas, largo 0,7–1,3 y
   grosor 0,75–1,4 (los muslos se tocan antes). Rangos PROVISIONALES hasta tu revisión visual.
3. Valor → factor igual que `escala:` (lineal por tramos, neutro = 1); `_l` es el hueso `Left…`, `_r` el `Right…`.
4. Grosor `g` y largo `l` de un hueso: matriz `S` = `l` a lo largo del eje y `g` en las dos perpendiculares; el eje se
   calcula (posición de reposo del hueso siguiente, en el espacio del hueso), no se supone que sea Y.
5. La *bind pose* del hueso pasa a `S × bind` (no se hereda): sus vértices se estiran o engordan alrededor de su cabeza.
6. Largo: el reposo (y la pose) del hueso siguiente pasa a `S × su posición`; su *bind* no cambia, así que todo lo que
   cuelga de él se traslada entero. Va en el reposo, no en la pose, porque el horneado pone la pose = reposo.
7. Factor exactamente 1 → no se toca nada (así el neutro es idéntico byte a byte).
8. Estado completo: `SkeletonRefit.apply` reescribe reposos y *binds* en cada cambio; `LimbBones.apply` va detrás, así
   que nunca se acumula. `BodyPiece.follow` copia los *binds* del cuerpo: la ropa ceñida sigue sola.
9. Sin escala en la pose de ningún hueso: los huesos siguen rígidos al animar (en el editor y en el `.glb`); el `.glb`
   sale con la escala horneada en la malla y el esqueleto a escala 1 (como hoy la Proporción).
10. Los ejes no cambian de dirección (el hijo se mueve a lo largo del hueso): `TPose` y `PoseRetarget` no se tocan.
11. `MeshBaker._skin`: normal con `basis.inverse().transposed()` solo si `not basis.is_conformal()` (con giro o escala
    uniforme la dirección es la misma, y así el neutro no cambia ni un bit). `is_conformal` comprobado en Godot 4.7.2.

**Sonda ya hecha (2026-12-16, script fuera del proyecto, sin guardar nada):** con `S` en el *bind* de `LeftUpperArm` y
`LeftLowerArm` y el reposo del hijo movido, largo 1,3 y grosor 1,4: hombro → muñeca 44,7 → 58,1 cm (×1,300); grosor
medio del brazo (152 vértices con peso > 0,9) 4,45 → 6,21 cm (×1,393). El diseño funciona en vivo.

## 7. Prueba (`pruebas/godot/probar_huesos_largos_gruesos.gd`, sin ventana)

1. Neutro: malla horneada y `.glb` sin pelo, sha256 idénticos a los de antes del cambio (guardados como constantes al
   empezar, medidos con el código de hoy); el preset neutro = el de hoy + las 8 claves a 0,5.
2. Cada deslizador a 0 y a 1, un lado: largo del brazo (hombro → muñeca) o de la pierna (cadera → tobillo) en cm
   × el factor (± 0,1 mm); grosor medio alrededor del eje × el factor (± 3 %, PROVISIONAL); el otro lado, la mano, el
   pie y la cabeza no se mueven (< 0,1 mm).
3. Un lado distinto del otro: izq. 1, der. 0 → largos distintos en la proporción esperada; con Simetría relativa, mover
   uno mueve el otro conservando la diferencia (F10).
4. Codo a 90° (pose de la lista): ángulos de un triángulo de la palma iguales que en reposo (< 0,1°).
5. `.glb` con todo a 0 y con todo a 1: 56 huesos, escala 1, pose T, ≤ 4 pesos que suman 1, triángulos invertidos ≤ los
   del neutro + margen PROVISIONAL (medido); cargado y con un clip de `animation_set.gd`: distancia hombro–codo–muñeca
   y cadera–rodilla–tobillo constante en todo el clip (< 0,1 mm).
6. Medidas (F5): la envergadura crece lo que crecen los brazos.

Control negativo: sin mover el reposo del hijo (paso 6 del diseño) → falla el 2; con la escala en la pose en vez del
*bind* → falla el 4/5. Se relanzan las de Proporción, formas, simetría, aleatorio, exageración, medidas, presets,
carga, panel, exportar, retarget y la autoprueba.

## 8. Trampas

- La GPU gira las normales con la misma matriz que los vértices: con `g ≠ l` la luz en vivo es algo inexacta en el
  tramo estirado; al exportar sale bien (§6.11).
- Huesos de cadena de una pieza (D6a) que cuelguen de antebrazo, mano, pierna o pie: su *bind* sale de su reposo, no del
  cuerpo, así que no se trasladarían con el largo. Hoy no hay ninguna pieza así; si aparece, la cadena se recalcula.
- Muslos gruesos: las dos piernas se tocan en la entrepierna; por eso su grosor máximo es 1,4.
- Orden de Aleatorio: las filas nuevas van dentro de su zona, así que cambian las tiradas de las filas de detrás con la
  misma semilla (la tirada sigue siendo repetible).
- El código del personaje (F8) compara con un personaje por defecto congelado: las claves nuevas a 0,5 pueden alargar
  un poco el código del neutro; comprobar con `probar_codigo_personaje.gd`.

## 9. D14b — Pies en el suelo en el editor (pedido del usuario, 2026-12-16)

**Objetivo:** el editor apoya los pies en el suelo con el criterio del `.glb` (`CharacterBaker`: el punto más bajo del
cuerpo en y = 0, en la pose base). Antes, `leg_length` a 1 los hundía 18,5 cm y a 0 los dejaba 13,4 cm en el aire.
**Hecho cuando:** con `leg_length` 0 y 1, Altura 0 y 1, y las barras nuevas (largas, cortas, una distinta, gruesas y
todo junto), en pose A y T, el punto más bajo de la malla horneada entera está a < 5 mm del suelo (PROVISIONAL); el
neutro no se mueve (igual que hoy); el `.glb` no cambia.
**Archivos:** nuevo `godot/addons/creador/foot_ground.gd`; `character_updater.gd` (lo llama al final); prueba nueva
`pruebas/godot/probar_pies_en_el_suelo.gd`.
**Diseño:**
1. Solo se miran los vértices con peso en Foot o Toes (en pose A o T el punto más bajo está ahí): formas (de la copia
   en la CPU, M21) + piel, como `MeshBaker.bake` pero con unos cientos de vértices (medido 0,74 ms).
2. Se mueve la **pose** de los huesos sin padre (Root), no el reposo: el horneado parte del reposo y se apoya solo
   (el `.glb` queda igual, sha256), y `PoseRetarget`/`StaticPose` no tocan Root (al animar sigue subido).
3. A menos de 0,1 mm ya está apoyado y no se mueve: el neutro está a −0,00005 mm y queda byte a byte igual.

## 10. Juicio visual

Sí: lo juzga el usuario (`revision-visual.md`, sección D14): extremos de cada barra, un brazo distinto del otro, ropa
ceñida encima y una animación.

## Estado

D14 y D14b hechos el 2026-12-16 con la opción a) (falta revisión visual). Pruebas: `probar_huesos_largos_gruesos.gd`
y `probar_pies_en_el_suelo.gd`. Cuentas de pruebas viejas cambiadas con el OK del usuario: `probar_carga` 78,
`probar_panel` 93, `probar_proporciones` 18, `probar_deslizadores.py` acepta `largo:`/`grosor:`.
Con OK del usuario (2026-12-16), después: `probar_update.gd` no cuenta la subida de Root (solo su y; control
negativo: mover Hips o Root en x 1 cm → FALLO) y `probar_expresiones.gd` no sortea las claves `*_bone_*` (límites sin
tocar). Las dos y `probar_expresiones_m5.py`: TODO BIEN.
