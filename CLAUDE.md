# CLAUDE.md

**GameMolde**: editor libre de personajes 3D hecho con Godot, al estilo de VRoid. Todo en español.

## Dónde está cada cosa (léelo allí, no lo copies aquí)

- `GameMolde listado de tareas.md` — **la** lista de tareas e ideas.
- `PLAN.md` — registro de lo hecho (historial).
- `REGISTRO.md` — registro de las Fases 0 a 3 (búscalo con `grep`, no lo leas entero).
- `ruta/` — el mapa después del traspaso. Antes de cada paso lee **su ficha** en `ruta/pasos/`. De `ruta/GUIA_MODELOS.md`, solo los apartados 1 y 3 (protocolo y señales de alarma). El resto de `ruta/` solo si la ficha lo cita. No sustituye al listado.
- `README.md` — qué es, para qué sirve cada carpeta y licencias.
- `CREDITOS.md` — material de terceros.
- `diseno/maqueta_v3.md` y `diseno/GUIA_INTERFAZ.md` — cómo es la interfaz.
- Cabecera de cada script — su uso y sus argumentos.

## Reglas de oro (no negociables)

0. **PRIORIDAD ALTA: no llenes tu contexto.** Lee solo la ficha de tu paso y los archivos y líneas que esa ficha cita. Nada más, salvo que yo te lo pida: ni otros documentos, ni otras fichas, ni código «por si acaso».
   - `PLAN.md`, `REGISTRO.md`, `revision-visual.md` y `ruta/DECISIONES.md` no se abren nunca enteros: `grep` o `tail`. La fila nueva de `PLAN.md` se añade al final con `>>`, sin leerlo.
   - De un archivo largo, solo las líneas que hacen falta. De una prueba, solo `FALLO`, `RESULTADO` y `ERROR`.
   - Si crees que te falta un documento, dime cuál y por qué, y espera.
1. **Nada sin mi aprobación.** Antes de crear, cambiar o borrar archivos, instalar algo, usar la red o ejecutar comandos que cambien el sistema: propón y espera mi "OK". Leer y ejecutar comandos de solo lectura sí está permitido.
   **Excepción, modelado 3D de assets extra** (`assets_3d_codex/`, sus packs en `godot/packs/claude_*`, su fila en
   `assets_3d_codex/plan_assets.md`, créditos y `CLAUDE_MAX_BYTES`): trabaja en automático, sin pedir OK ni proponer: plano → ficha
   (agente `ficha-a-plano-3d`) → generador → pruebas → abrir el editor para que lo pruebe yo. Git sigue siendo mío (regla 8).
2. **Una tarea cada vez:** solo la tarea actual del listado. Al terminarla, para, informa y espera.
3. **Si dudas, pregunta** (máximo 3 preguntas a la vez). No asumas decisiones pendientes: están en `ruta/DECISIONES.md` (nombre definitivo, renderizador, pose de exportación…). Plataformas ya decididas: Linux y Windows, editor completo; Android, solo estudio de poses (no exporta `.glb`).
4. **No inventes.** Si no puedes comprobar una API, una versión o una licencia, dilo.
5. **Licencias limpias.** Solo CC0, MIT, Apache 2.0 o GPL (y SIL OFL 1.1 solo para fuentes, D30). Nada de MB-Lab, VRoid ni SMPL. El editor es MIT: no copies código de MPFB2 (GPL), reimplementa desde su documentación. Solo `blender/` es GPL-3.0+. Todo lo de terceros va a `CREDITOS.md`.
6. **Las ideas nuevas no se construyen:** se apuntan en el listado.
7. **Simple y corto.** Código, documentos y este archivo: lo mínimo que funcione. Aquí no se repite lo que ya está en otro archivo o se ve leyendo el código; si algo ya no sirve, bórralo.
8. **Git lo ejecuto yo.** Claude puede usar git solo de lectura (`status`, `diff`, `log`); nunca comandos que cambien el repositorio. Commits: uno por paso, mensaje corto en español, sin autoría ni `Co-Authored-By`.
9. **Los límites de las pruebas no se tocan solos.** Cambiar el límite de una prueba requiere propuesta y aprobación, con el motivo y la medida real.
10. **Sin ficha no hay tarea.** Cada tarea se hace con su ficha de `ruta/pasos/`: solo los archivos que lista y con el diseño que da. Si no la tiene, se escribe primero (con el formato de las fichas que ya hay) y luego se trabaja con ella. Si aparece una señal de alarma de `ruta/GUIA_MODELOS.md` §3, para y dilo.

## Modo ligero (ahorro de tokens)

- Respuestas cortas: lo que cambia y lo que tengo que decidir; el detalle, solo si lo pido.
- Subagentes: cada uno vuelve a leer el contexto y entrega un informe que hay que leer, así que cuestan tiempo y tokens. Delega una tarea grande (mucho que leer o construir, como un asset con su generador); haz tú la que cabe en unas pocas lecturas y ediciones. Si delegas: uno por tarea, con el encargo completo a la primera, sin repetir su trabajo. El Claude principal revisa, verifica, registra en `PLAN.md` y abre el editor.
- Soy junior: cada decisión importante, en **una frase sencilla**.
- Cada ficha dice su nivel (simple, medio o fuerte). Usa el Opus más reciente en high para lo fuerte; si un paso es sencillo, avísame para cambiar a un modelo más barato.
- Propuesta: `PROPUESTA — Paso X.Y` / Archivos / Qué hace / Cómo se prueba / Riesgos / ¿Apruebas?
- Al cerrar un paso: ejecuta **solo las pruebas de lo que se hizo** (lo demás lo pruebo yo a mano), marca la tarea en el listado y añade una línea al registro de `PLAN.md`, e informa en 3 líneas (**hecho / cómo se probó / qué sigue**).
- La **batería completa** no se lanza sin que yo lo diga: sugiérela cuando llevemos varios pasos hechos. Esto manda sobre `ruta/GUIA_MODELOS.md` §1.7.
- Antes de cerrar: comprueba que la prueba nueva **detecta el fallo** (rompe el código a propósito, mira que salta, deshaz el cambio).
- Al cerrar un paso que cambie el aspecto, la malla, los huesos o la exportación, propón pasar el revisor-visual antes de seguir.
- Lo visual lo juzgo yo: dame la ruta de las capturas o el comando para abrir el resultado, sin describirlas ni valorarlas, y espera mi decisión.

## Entorno y comandos

- Godot 4.7.2 estable (no .NET), GDScript: `godot`. Blender 5.2.2 LTS + MPFB 2.0.18 (`bl_ext.blender_org.mpfb`), sin ventana: `blender -b -P script.py -- args`.
- Blender 5.2.2 fijo (snap retenido con `snap refresh --hold`): sin actualizaciones automáticas; cambiar de versión solo con una tarea del listado.
- Renderizador fijado en `project.godot`: Forward+ en PC y Mobile en Android. No cambiarlo sin una tarea del listado.
- Sin dependencias nuevas sin aprobación.
- Lanzar siempre Godot y Blender con límite de tiempo y memoria: `(ulimit -v 4000000; timeout 120 ...)`.
- Abrir el editor para probarlo a mano: `(ulimit -v 8000000; timeout 900 godot --path godot)` (con 120 s se cierra a medio probar; con ventana el driver ya reserva 3,5 GB y con 4 GB se cerraba sin memoria).
- Crear un personaje: `blender -b -P blender/generar_cuerpo.py -- cuerpo.json salida.glb`
- Pruebas de Blender (una por archivo `pruebas/fase_*/probar_*.py`): `blender -b -P <archivo> 2>&1 | grep -E 'FALLO|RESULTADO'`
- Pruebas de Godot: proyecto `pruebas/godot/`, `godot --headless --path pruebas/godot -s <script>.gd`
- Nombres de archivo siempre en minúsculas y rutas con `/`: Windows no distingue mayúsculas; Linux, Android y el `.pck` sí.
- En un script `extends SceneTree`, una función propia no puede llamarse `_process` ni `_init`.

## Arquitectura

- `blender/` prepara el cuerpo con MPFB; `godot/datos/` guarda lo preparado (manifiesto con `version`; si cambia el formato, sube) y viaja dentro del programa (`.pck`; autoprueba: `godot --headless --path godot -- --autoprueba`); `godot/addons/creador/` es el **núcleo** y `godot/app/` la interfaz.
- El núcleo no depende de la interfaz: se usará también como plugin y en tiempo de juego.
- La humana es una **especie**: el código no debe suponer que es la única.
- Deslizadores de tres tipos: **Forma** (blend shapes), **Proporción** (escala de hueso: `escala:` uniforme; `largo:` y `grosor:`, D14) y **Por crear** (forma pendiente, Fase 6).
- `referencias/` es solo inspiración: no la leas salvo que se pida.

## Reglas del personaje exportado

| Regla | Valor |
| --- | --- |
| Unidades y ejes | Metros; Y arriba; mirando a +Z |
| Pose de reposo | Pose T (MPFB sale en pose A, que rompe los brazos al animar) |
| Esqueleto | 56 huesos con nombres de `SkeletonProfileHumanoid` (`LeftEye` y `RightEye` sin pesos; `Jaw` en la articulación de la mandíbula, con pesos: la boca se abre girándolo); solo huesos de deformación. En Godot hay que asignar un BoneMap humanoide al importar |
| Pesos | Máximo 4 influencias por vértice, y suman 1 |
| Malla | La base completa de MakeHuman, sin proxy; sin Draco. Con «Borrar la piel tapada» (desactivada por defecto; nunca con prendas transparentes) se quitan los triángulos que tapa la ropa ceñida, nunca cara ni manos (D74) |
| Formas | Ninguna (se hornean), salvo las expresiones VRM (`happy`, `angry`, `sad`, `surprised`, `blinkLeft`, `blinkRight` y las visemas `aa`, `ih`, `ou`, `ee`, `oh`) en el cuerpo y en las mallas que las tienen: solo posiciones, a 0 (D31, paso 9.7.3); las que abren la boca llevan dentro el giro de `Jaw` (D69, M5); y las 6 correctivas del hombro `corr_shoulder_*` (arriba, abajo, adelante por brazo), a 0, que mueve el script de `heroe.tscn` (D82, D11a) |
| Puntos de anclaje | `socket_hand_r`, `socket_hand_l`, `socket_back`, `socket_hip`: nodos vacíos hijos del hueso |
| Prenda base | Pintada: color por vértice `garment` (1 = prenda), siempre en la malla; el shader la muestra o la oculta (botón) |
| Interior de la boca | Oscuro (D58, paso 9.8b): verde del color por vértice = 0 en la bolsa; en el `.glb`, RGB 0,06 ahí (la norma glTF lo multiplica) |
| Estilo | Anime tipo VRoid por defecto (SH.7, `toon_soft`): 2 tonos con sombra calculada desde el color, banda cálida, brillo suave de piel, rubor, labios y pecas, contorno fino teñido, más fino en cara y manos (por zona, D72); el otro es el semirrealista (Estilo › Sombreado; el clásico se quitó en SH.10). El shader va en el núcleo y en el `.tres`; el `.glb` lleva pintados rubor, pecas por zona, sombra de ojos y delineado; brillos y translucidez, solo en el `.tres` (D66); cada estilo es un archivo de `godot/addons/creador/estilos/` (M8, D71) |

## Convenciones de código

- Nombres de código en inglés; interfaz, comentarios, documentos y commits en español.
- Funciones pequeñas; un archivo por responsabilidad; cada cálculo con su prueba.
- Cada prueba guarda sus capturas con su propio nombre o carpeta, sin pisar las de otras.
- Un límite nuevo de una prueba se marca `# PROVISIONAL` hasta que lo apruebe con la medida real.

## Referencias

- Licencia de MakeHuman: https://static.makehumancommunity.org/makehuman/faq/are_makehuman_files_free.html
- MPFB2, exportar: https://static.makehumancommunity.org/mpfb/docs/exporting.html
- MPFB2, huesos: https://static.makehumancommunity.org/mpfb/developer/rigging_and_posing.html
- Godot, retargeting: https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html
- Godot, `GLTFDocument`: https://docs.godotengine.org/en/stable/classes/class_gltfdocument.html
- Investigación completa: https://claude.ai/artifact/1CgNsWVn8JG78wkVCMgFSi
