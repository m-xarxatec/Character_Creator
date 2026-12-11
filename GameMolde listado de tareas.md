# GameMolde: listado de tareas

Dec 6, 2026 · @Michael Díez

## Cómo usar este documento

Aquí está todo lo pendiente de GameMolde, ordenado de fácil a muy difícil. La interfaz va al final.

- Cada tarea tiene un código fijo: F (fácil), M (media), D (difícil), L (muy difícil) e I (interfaz). Si falta un número, es una tarea quitada.
- La dificultad es una estimación, sacada de lo que dicen los documentos del repo.
- Nada se cambia en el repo sin tu OK, y git lo haces tú.
- Este listado es la única lista de tareas e ideas del proyecto. Las ideas nuevas se apuntan aquí.
- Lo hecho está en el registro de `PLAN.md` y en `REGISTRO.md`; las fichas, en `ruta/pasos/`; los assets extra, en `assets_3d_codex/plan_assets.md`.

## Fáciles

Cada una cabe en un paso corto. Hay 48.

| Código | Tarea | Qué es |
| --- | --- | --- |
| F1 | Ideas sueltas en las fichas (listo) | Traer a este listado las ideas que están sueltas en las fichas de `ruta/pasos/`. |
| F2 | Arreglar la documentación (listo) | Corregir los enlaces a archivos que no están en main. |
| F3 | Archivos .uid (listo) | Hay 68 sin seguimiento en git. Decidir si se guardan o se ignoran. |
| F4 | TA.5c Taller (listo, falta revisión visual) | Borrar piezas, exportar un .glb suelto y avisar si sales sin guardar. |
| F5 | Medidas en cm (listo, falta revisión visual) | La barra ya muestra altura y cabezas. Añadir envergadura y otras medidas junto a los deslizadores. |
| F6 | Aleatorio con candados (listo, falta revisión visual) | Bloquear zonas para que el azar no las cambie, elegir lo atrevido que es y repetir una tirada. |
| F7 | Autoguardado (listo, falta revisión visual) | Guardar una copia sola y recuperarla si el programa se cierra de golpe. |
| F8 | Código de personaje (listo, falta revisión visual) | Un texto corto que copias y pegas para compartir un personaje sin archivos. |
| F10 | Simetría relativa (listo, falta revisión visual) | Al mover un lado, el otro se mueve lo mismo y conserva la diferencia que ya tenían. |
| F11 | Exportar en lote (listo, falta revisión visual) | Sacar muchos personajes aleatorios de una vez. |
| F12 | Física por peinado (listo, falta revisión visual) | Que cada peinado tenga su rigidez y su gravedad. Hoy todos usan los mismos valores. |
| F13 | Cámara (listo, falta revisión visual) | Vistas rápidas (frente, perfil, espalda, 3/4), zoom hacia el ratón, espejo de la vista y doble clic para centrar; sin cámaras guardadas (decisión del usuario). |
| F14 | Presets de espada (listo, falta revisión visual) | En el Taller: corta, larga, daga, mandoble y hoja rota. |
| F15 | Gorra ajustada (listo, falta revisión visual) | Está hecha (para cabezas sin pelo o rapadas), pero falta probarla. |
| F16 | Presets de luz (listo, falta revisión visual) | Día, atardecer, mazmorra, neón y vela. |
| F18 | Más medidas (listo, falta revisión visual) | Contorno de cintura y volumen del cuerpo. |
| F22 | Límites al posar (listo, falta revisión visual) | Que una articulación no se doble hacia donde no puede. Va con el estudio de poses (M11). |
| F24 | Texto a personaje sin IA (listo, falta revisión visual) | Palabras como «alto», «orco» o «cuernos» eligen presets y piezas. |
| F25 | Cámara de la prueba del ojo (listo) | `probar_pecas_maquillaje` pide la cámara a 0,12 m, pero no baja de 1 m: sus pruebas del ojo miden poco. Acercar con el campo de visión, como `probar_brillo_translucidez`. |
| F26 | Sombra elegida a mano (listo, falta revisión visual) | Elegir a mano el color de la sombra, en un apartado «avanzado». Hoy se calcula desde el color (D48). |
| F27 | Tono medio de la cara (listo, falta revisión visual) | Poder ajustar el umbral del tono medio de la cara como un valor más del acabado. |
| F28 | Cuelgue de GLTFDocument (listo: no se reproduce en 4.7.2) | Preparar un ejemplo mínimo del cuelgue al leer un glTF con BoneAttachment y sin malla, y quizá avisar a Godot. |
| F29 | Capturas y vídeo del README (7.2) (pospuesto: tras la revisión visual) | Elegir 3 o 4 capturas y grabar el vídeo cuando el editor esté como quieres. |
| F30 | Publicar la 0.2.0 (7.4) (pospuesto: tras F29) | Subirla a GitHub como versión preliminar y que la pruebe otra persona sin ayuda. Si el .zip no cabe, con un enlace externo. |
| F31 | Pack base suelto (AB.14) (listo) | Decidir si lo nuestro sale CC0 y se publica también como pack aparte (D36). |
| F32 | Descargar armas CC0 (listo) | Decidir si se bajan armas CC0 (Quaternius, Micket, KayKit) una a una, con la licencia comprobada (D39). Necesita tu permiso de red. |
| F33 | Pelo exportado en un proyecto vacío (listo, falta revisión visual) | Abrir `heroe.tscn` en un Godot vacío, con y sin BoneMap: ¿abre sin errores y el pelo se mueve como en el editor? (PE.5 §8) |
| F34 | Reservas viejas del revisor (listo, falta revisión visual) | Mirar si siguen: 762 caras de la cabeza con la normal al revés, `TANGENT` en el .glb y dedos que entran en el muslo al sentarse. |
| F35 | Ojo hundido en tres cuartos (listo, falta revisión visual) | En tres cuartos el ojo se curvaba hacia dentro (AC.4). Mirar si sigue con los ojos nuevos. |
| F36 | Revisor-visual del shader anime (SH.7) (listo, falta revisión visual) | Quedó pendiente, junto con tu OK del coste de la sombra. |
| F37 | Temporizador de poses (pospuesto: opcional o extensión, cuando el editor esté listo) | Para practicar dibujo: la pose cambia sola cada 30 s, 1, 2 o 5 min. Va con el estudio de poses (M11). |
| F38 | Modo presentación (listo, falta revisión visual) | El personaje gira solo en la vista. |
| F39 | Personajes de ejemplo (listo, falta revisión visual) | Unos proyectos .gmolde ya hechos para empezar desde ellos. |
| F40 | Proyecto de ejemplo de Godot (listo, falta revisión visual) | Una escena lista junto al .glb, con el material y una animación. |
| F41 | Perfil para Blender (listo, falta revisión visual) | Una opción de exportación pensada para Blender, comprobada con la prueba que ya existe. |
| F42 | Taller: duplicar y variar (listo, falta revisión visual; lotes descartados) | Duplicar una receta y reflejar en X e Y. Sacar en lote variantes de color o tamaño: DESCARTADO por el usuario (no se hace). |
| F43 | Prueba de rendimiento sin ruta a mano (listo) | `probar_rendimiento.gd` pide la ruta absoluta de `cuerpo.glb`. Que la calcule sola (de la ficha 5.13). |
| F44 | Acceso directo en el .zip de Linux (por ahora solo en local: `gamemolde` en la terminal, con `gamemolde.sh` y alias en ~/.bashrc; el `.desktop` se retiró: los lanzadores y el icono definitivo, al final, cuando el programa esté listo) | Un `.desktop` dentro del `.zip` (de la ficha P.7). |
| F45 | Miniaturas de piezas ya hechas (pospuesto: al final, con la interfaz; las capturas las hace el usuario) | Imágenes comprimidas (WebP o PNG) generadas con un solo comando, sin depender del shader al ejecutar (de la ficha AB.13b). |
| F46 | Pose del estudio en un hilo (listo) | Pasar al hilo el cálculo de la pose con el patrón de `body_actions.gd` (de la ficha 10.3). |
| F47 | Autoguardado del Taller (listo, falta revisión visual) | Que el autoguardado (F7) guarde también la pieza del Taller sin guardar, solo si se está trabajando en el Taller. |
| F48 | Prueba de pose fija (listo) | `probar_acciones` falla en «una pose fija no cambia con el tiempo» (error de archivo no abierto). Ya fallaba antes de F5-F7: arreglarla. Pista (F22): `StaticPose` usa `get_bone_global_pose`, que va atrasado dentro de él. |
| F49 | Pelo hacia atrás al atacar (en parte: listo la mezcla entre clips, falta revisión visual; el pelo largo sigue entrando: long01 27 mm, trenza 46 mm) | En las animaciones de ataque el pelo largo aún entra en la piel (long01 35 mm, trenza 49 mm). Solución: en esas animaciones, lanzar el pelo hacia atrás (empuje o gravedad hacia atrás mientras dura el ataque). |
| F50 (listo) | Prueba de textura de pieza | `probar_textura_pieza` daba 3 FALLOS antiguos (ajustes del shader de piezas `zone_fur*` y una referencia que falta), vistos en F22: arreglada. |
| F51 | Publicar el pack base CC0 suelto (pospuesto: cuando el programa esté listo y se decida lanzarlo, con F30) | Empaquetar los packs propios como pack aparte con licencia CC0 y publicarlo junto a la 0.2.0 (F30). Se publican los dos: el programa con los assets dentro y el .zip de assets aparte. El .zip lleva un LEEME que da a conocer GameMolde (qué es, enlace de descarga y captura) para atraer a quien busca assets CC0. Decidido en F31 (D36) y el 2026-12-07. |
| F52 | Tiras del pelo medidas en pose A al exportar (listo, falta revisión visual) | Visto en F33b: long01 en el `.tscn` exportado se queda atrás 30 mm menos que en el editor al girar la cabeza (257,7 frente a 288,3 mm) porque las tiras de la espalda se miden en el cuerpo en pose T. Propuesta: medir solo las tiras con el cuerpo exportado puesto en la pose A del editor (todo en pose A deja la trenza quieta a 33 mm en pose T). |
| F53 | Mano y dedos dentro del muslo al sentarse (pospuesto: se acepta como defecto del clip CC0; lo resuelven las poses y animaciones propias, F59) | Visto en F34 (reserva vieja del revisor, 5.10): en «Sentarse», con los límites de F22 encendidos, vértices de la mano entran 58 mm (neutro) y 71 mm (todo a 1) en el muslo; sin límites 52 y 103 mm. Los límites no lo arreglan. Medida con `pruebas/godot/probar_reservas_revisor.gd` (pose T, mitad del clip). |
| F54 (listo) | Prueba de brillos del iris | `probar_iris` da 1 FALLO antiguo («los brillos caen del mismo lado»), visto en F35; seguramente viene de `shine_follow` (OV.1). Arreglarlo. |
| F55 | Prueba de sombra recibida (listo) | `probar_sombra.gd` da 1 FALLO («`shadow_receive 0,5`: entre la sombra y la luz»), visto en F36 sin ventana. Mirar si sale también con ventana y arreglarlo. |
| F56 (listo) | Proyectos viejos con `mid_shade` | `pruebas/godot/datos/proyecto_v1.gmolde` ya no abre: «acabado desconocido 'mid_shade'» (`preset.gd`, `_load_finish`), visto en F39. Que un proyecto antiguo abra (ignorar o traducir la clave vieja). |
| F57 | Expresiones vacías (listo con M5, falta revisión visual) | `blender/expresiones.json` está vacío desde el 2026-11-25: el personaje se exporta sin expresiones VRM, aunque CLAUDE.md las da por hechas (visto en F41). Queda así hasta que hagamos las expresiones. |
| F58 (listo) | Prueba de proyecto vacío que no ve errores | `probar_pelo_proyecto_vacio` dice «TODO BIEN» aunque un script suyo no compile (visto en F52). Que un error de compilación o de carga cuente como FALLO. |
| F59 | Poses y animaciones propias (después de la interfaz) | Hacer nuestras propias poses y animaciones en lugar de los clips CC0 de Quaternius, que traen defectos (p. ej. F53: la mano dentro del muslo en «Sentarse»). Decidido el 2026-12-07. |
| F60 | Limpieza y refactorización final (después de la interfaz, al final) | Limpiar directorios, referencias y código viejo. Refactorizar para que el código sea más legible y sostenible: quitar código repetido o desfasado. Hacerlo lo más independiente posible (que no dependa de recursos externos que puedan quedarse sin actualizar). Mejorar los tiempos que se pueda y comprimir lo que se pueda. Documentación completa de funciones y de las partes del código. |
| F61 | Bolsa de la boca que cruza el labio con la cara anime (listo, falta revisión visual) | Visto en M6, medido en F61: con `cara_anime`, en reposo solo «baja» cruzaba en la boca (6 triángulos de la bolsa, tras la raja de los labios); fuerte y delgada, 0 cruces; los demás cruces (mayor 6, baja 38, alto 24) son del ojo (F62). Hecho: la bolsa sigue a su borde con pesos por largo de arista (ficha `ruta/pasos/F61_bolsa_boca_labio.md`). |
| F62 | Piel cruzada alrededor del ojo en cuerpos no neutros (listo, falta revisión visual) | Visto en M7: con Complexión, Músculo o Grasa más la cara anime, la piel ya se cruzaba alrededor del ojo (7196 cruces en 5 cuerpos × 50 posiciones antes de M7; 7860 después). Las formas de ojo se calculan sobre el cuerpo neutro. Medido en F61 (reposo, cara anime del neutro sumada a otro cuerpo, `probar_mandibula.py`): 60 años 6, baja 38 y alto 24 triángulos cruzados alrededor del ojo; la causa es `cuenca_plana` de EyeFit (párpado y bolsa del ojo, `rim`/`inner`). Hecho: correcciones `cuenca_plana*<forma>` (la bolsa y la piel del ojo siguen al borde también en Complexión, Ancho y Alto de cabeza…; ficha `ruta/pasos/F62_piel_ojo_cuerpos.md`). |
| F63 (listo) | Guardar el estilo de los ojos en el proyecto | Visto en M4: el estilo de ojos (OV.2) no se guarda en el preset ni en el .gmolde; al reabrir se pierde. Cambia el formato del proyecto (subir versión). Recomendado y aprobado por el usuario (2026-12-08); con Deshacer (F63b). |
| F64 | Corrección del parpadeo para Cabeza › Alto y Ancho | Visto en M5: con Cabeza › Alto el parpadeo deja un hueco de hasta 1,84 mm (Ancho 0,60). Arreglo: 8 formas de corrección más (unos 7 MB, sin medir). Decidir después de la revisión visual del parpadeo. |
| F65 | Nariz anime que cruza en reposo (listo, con F61) | Visto en F61: en el neutro, cara anime + `nariz_anime` cruzaba 6 triángulos en reposo (MEDIDA de `probar_mandibula.py`). Eran de la bolsa de la boca (el paso «nose+mouth» la mueve): con el arreglo de F61, 0 (lo comprueba `probar_mandibula.py`). |
| F66 | ERROR de `add_child` en la autoprueba (listo) | Visto en M9: la autoprueba muestra un ERROR de `add_child` en `export_scene.gd:48` aunque termina bien. Averiguar desde cuándo sale y quitarlo. |
| F67 (listo) | Ojos y líneas en paralelo (entrar al estudio < 1 s) | Diagnóstico «Estudio lento» (`PLAN.md`), opción «c» aprobada: entrar tarda ~1300 ms (límite 1000) y casi todo es hornear las texturas de los ojos y líneas. Repartirlas mejor entre hilos y no hornear dos veces lo mismo, con el resultado idéntico byte a byte. Ficha `ruta/pasos/F67_ojos_en_paralelo.md`. |
| F68 (listo) | Los generadores de packs no escriben `"largos"` | Visto en M15: los `"largos"` (manga, pernera, falda) se añadieron a mano en el `pack.json` de 26 prendas; si se regenera un pack, se pierden. Que los generadores los escriban. |
| F69 | Deshacer el color de piezas sin color principal (listo, falta revisión visual) | Visto en M72: en una pieza con colores propios, Ctrl+Z devuelve zonas y sitio pero no el color. |
| F70 | Prenda transparente que oculta la piel (listo, falta revisión visual) | Visto en M19: una prenda transparente con máscara `oculta` sigue ocultando la piel de debajo en el editor (12.1b). Hoy ningún casco la trae. |
| F71 (listo) | Dos pruebas en rojo heredadas | `probar_textura_pieza`: 2 FALLOS, porque no conoce los parámetros nuevos del contorno (`face_scale`, `hand_scale`, `hand_max_mm`, `has_zones` y, desde M19, `glass_zones`). `probar_licencias`: `godot/CREDITOS.txt` no es copia exacta de `CREDITOS.md` (ya pasaba en HEAD). Visto en M20a. |
| F72 | Objetos en la espalda, ya girados (listo, falta revisión visual) | Visto en M20b: al llevar un escudo a `socket_back` con «Colocar», la cara mira hacia delante y se mete en el cuerpo; hay que girarlo 180° a mano. Que cada punto de agarre traiga su giro de partida. |
| F73 | Objetos de pack en la pestaña Accesorios (listo, falta revisión visual) | Visto en F72: la pestaña Accesorios no lista las piezas rígidas de pack con archivo (bastón, hacha, maza, escudos), así que no se pueden poner desde el editor. |
| F74 (listo) | Otras dos pruebas en rojo heredadas | Visto en M24a: `probar_material` (no conoce `contorno/has_zones` ni `glass_zones`, como F71) y `probar_brillo_translucidez` (falta `grosor.png` en el manifiesto). |
| F75 | Deshacer en Acabado (listo, falta revisión visual) | Visto en M24a: Ctrl+Z no deshace los cambios del panel Acabado (maquillaje, pintura facial, estilo). |
| F76 | `probar_carga` en rojo (listo) | Visto en F74: espera 387 formas y hay 396. Cambiar el número esperado es un límite de prueba: lo decide el usuario. |
| F77 | `probar_materiales` con ventana espera 10 materiales (listo) | Visto en M27: con M74 hay 12 de serie. Cambiar el número esperado lo decide el usuario. |
| F78 | `exportar_datos.py` borra entradas del manifiesto (listo) | Visto en M30b: al regenerar `datos/humana/` quita los sha256 de `grosor.png`, `maquillaje.png` y `regiones.png` (añadidos en F74). Se repusieron a mano; el script debe conservarlos o generarlos. |
| F79 | Traza en `rescan_packs` durante la autoprueba (listo) | Visto en M31b: la autoprueba da TODO BIEN pero imprime una traza (error) en `rescan_packs`. Investigar la causa. |
| F80 (listo) | `probar_presets.gd` en rojo (6 FALLOS) | Los presets no tienen las 12 claves de los deslizadores nuevos de M27/M30 (dedos, pies, orejas). Ficha `ruta/pasos/F80_presets_en_rojo.md`; espera aprobación para tocar presets. |
| F81 | `probar_expresiones` en rojo (listo, falta revisión visual; invertidos → F85) | Visto en M42: 2 fallos del cuerpo (triángulos invertidos y el parpadeo no cierra el ojo). Averiguar qué paso lo provocó (¿M30b regeneró `cuerpo.glb`?). Ficha `ruta/pasos/F81_expresiones_en_rojo.md`: no es M30b, viene de M5. Hecho A+B (2026-12-10): 48 correcciones `expr_blink*<forma de cabeza>` y la raja del ojo cerrado fuera de la cuenta; hueco 3,2 mm aceptado (límite `MAX_GAP_MM` 3,21, provisional; sin correcciones de segundo orden); los invertidos fuera de la raja pasan a F85. |
| F82 | Pruebas con capturas inestables por el parpadeo (listo) | Visto en M42: `probar_pecas_maquillaje` falla a veces porque el parpadeo automático de M34 cambia la cara entre dos capturas (455 píxeles). Las pruebas con capturas deben apagar «ojos con vida». |
| F83 (listo) | `probar_zonas_dano` en rojo («apagada, igual byte a byte») | Visto en M43: ya fallaba antes de M43. Seguramente compara con un `.glb` de referencia anterior a M38b–M42 (p. ej. M42 añadió filas a la tira del ojo). Comprobar y, si es eso, regenerar la referencia con el OK del usuario. |
| F84 (listo) | `probar_toon_soft` en rojo (1 FALLO) | Visto en F82: los uniforms `paint_frame`, `paint_strokes` y `makeup_strokes` de `toon_soft.gdshader` no coinciden con `SOFT_DEFAULTS`. Sale igual en dos ejecuciones; no es del parpadeo. |
| F85 | Triángulos invertidos fuera de la raja del ojo en `probar_expresiones` (listo, falta revisión visual) | Visto en F81 (medido el 2026-12-10, `probar_expresiones.gd`, cuerpos de serie + 10 al azar, semilla 38): con el parpadeo, 6 en la cara anime (los mismos de M5; `probar_expresiones_m5.py` los admite con `BLINK_INVERTED` 6), de 4 a 10 en los 10 extremos de Ojos y de 10 a 58 en los cuerpos al azar; además, otras expresiones en cuerpos al azar: happy hasta 36 (`azar_8`), angry hasta 10, surprised hasta 6, sad 2 y visemas de 2 a 8; `eye_corner_1` + happy, 2. Es el único fallo que queda en `probar_expresiones.gd`. Ficha `ruta/pasos/F85_invertidos_fuera_de_la_raja.md`. |
| F86 (pospuesto: con otro agente al rehacer peinados) | `probar_fisica_por_peinado` en rojo | Visto en M44 (ya fallaba sin su cambio): la trenza da 34,3 mm con límite 30. |
| F87 (listo) | `pruebas/fase_3/probar_expresiones.py` en rojo | Visto en F85: 13 FALLOS porque cuenta los invertidos de la raja del ojo cerrado (la de Godot ya no, F81) y «formas de antes, idénticas» falla a propósito tras F81 y F85 (hay que rehacer su referencia). |
| F88 (listo, falta revisión visual) | `probar_zonas_packs` en rojo | Visto en M27c (ya fallaba antes): fallan la linterna y el orbe de `claude_luces`. |
| F89 | (listo) `probar_licencias` en rojo | Visto en M27c (ya fallaba en HEAD): la línea 15 de `CREDITOS.md` (M31) no está copiada en `godot/CREDITOS.txt`. |
| F90 | PNG del Estudio en Android (listo) | Visto en M50: la foto PNG del Estudio no respeta el tamaño máximo de imagen de Android (4096 px de lado). Limitarla allí. |
| F91 | Comprobar el bucle de la batería (listo) | Visto en la batería del 2026-12-10 (logs en el scratchpad de esa sesión): `probar_importado`, `probar_animacion`, `probar_glb` y `probar_normales_leidas` fallaron porque el bucle no les pasó sus argumentos (`-- <repo>`, `res://personaje.glb`…), y `probar_exportar_datos.py` y `probar_formas_propias.py` (Blender) agotaron los 120 s. Repetirlas como se lanzan de verdad (p. ej. `probar_importador.sh`) y apuntar como F nueva solo las que fallen. Escribir un script de batería con los argumentos de cada prueba. |
| F92 | `probar_vista_bonita` en rojo (listo) | Visto en la batería del 2026-12-10: SCRIPT ERROR, no encuentra `light_turn` en `settings_dialog.gd` (posible rotura de M52/M53). |
| F93 | `probar_formas` y `probar_formas_rasgos` en rojo (listo) | Visto en la batería del 2026-12-10: cambiaron las cuentas (460 formas en el .glb, 255 correcciones donde se esperaban 303, 20 filas de cara donde se esperaban 23, 40 formas donde se esperaban 46). Averiguar si el fallo está en el código o en la prueba; cambiar lo que mide la prueba requiere el OK del usuario. |
| F94 | `probar_presets` en rojo (listo) | Visto en la batería del 2026-12-10: «cargar y guardar da el mismo texto (sin las claves de la ceja, AC.6c.4a)». Toca presets: preguntar al usuario antes de cambiarlos. |
| F95 | `probar_reservas_revisor` en rojo (listo) | Visto en la batería del 2026-12-10: el `.glb` pasa del límite de 1 730 896 bytes y la penetración entre la mano y el muslo pasa de 72 mm. Los límites no se tocan sin el OK del usuario. |
| F96 | `probar_materiales_piel` y `probar_piel_mojada` en rojo (listo) | Visto en la batería del 2026-12-10: con el material o Mojado a 0, la imagen no vuelve a ser la de antes. |
| F97 | `probar_brillo_translucidez` en rojo (listo) | Visto en la batería del 2026-12-10: con la luz de frente, la translucidez no cambia nada. |
| F98 | `probar_cara_anime` en rojo (listo) | Visto en la batería del 2026-12-10: ERROR al leer el JSON y SCRIPT ERROR (Nil a Dictionary). |
| F99 | `probar_exportar_hilo` en rojo (listo) | Visto en la batería del 2026-12-10: la ventana deja de dibujar durante 847 ms mientras exporta (el límite es menor). Aprobado por el usuario (2026-12-10): opción B, leer las formas `expr_*` al cargar la especie y guardarlas con ella (unos 19 MB); el `.glb` igual byte a byte. Ver `ruta/pasos/F99_exportar_hilo.md`. |
| F100 (listo) | `probar_piezas_limpias` arreglada; `probar_fila` 60 → 68 aprobado por el usuario (2026-12-10). `probar_fila` y `probar_piezas_limpias` en rojo | Visto en la batería del 2026-12-10: `probar_fila` falla en «ayudas leídas para las 68 filas visibles» y `probar_piezas_limpias` no encuentra ningún botón con el nombre de las 39 piezas. |
| F101 | `probar_pelo_proyecto_vacio` en rojo (listo) | Visto en la batería del 2026-12-10: el cuerpo exportado con el `.tres` lleva 0 mallas de `heroe.tres`. |
| F102 | `probar_retarget` en rojo (listo) | Visto en la batería del 2026-12-10: con `t_con` (pose T + Overwrite Axis), la animación se aparta 5° o más de la de la biblioteca. Toca los huesos: nivel fuerte. |
| F103 (listo, falta revisión visual) | `probar_tema` en rojo | Visto en la batería del 2026-12-10: hay colores escritos a mano fuera de `tema/` (`body_view.gd:1221`, `main.gd:303`, `material_editor.gd:220`, `preview_light.gd:21`…). |
| F104 (listo) | `probar_helpers_oculta` (Blender, fase 12) en rojo | Visto en la batería del 2026-12-10: «12.1b: write_pack da el mismo pack.json». Toca el formato de los packs: preguntar al usuario antes de cambiarlo. |
| F105 | `probar_exportar_datos.py` no termina (listo) | Visto en F91: con `timeout 600` no termina (más de 10 min, sin FALLO ni RESULTADO). Medir cuánto tarda de verdad y proponer al usuario subirle el tiempo en `pruebas/bateria.sh` o acortar la prueba (cambiar lo que mide necesita su OK). |
| F106 (listo) | `probar_animacion` da SCRIPT ERROR | Visto en F91: con un `.glb` importado y ventana guarda la hoja, pero da SCRIPT ERROR en la línea 47 (`player.play`). Con un `.glb` que no existe, no termina en 120 s. `pruebas/bateria.sh` la salta mientras tanto. Hecho: faltaba renombrar el esqueleto a `GeneralSkeleton` (las pistas de Quaternius lo buscan); ahora da veredicto y la batería la lanza con ventana, junto a `probar_cara_anime`. Ficha `ruta/pasos/F106_animacion.md`. |
| F107 | Idea: cuentas leídas de los datos | Que probar_formas y probar_formas_rasgos cuenten filas y formas leyendo deslizadores.csv en vez de números escritos a mano (visto en F93). |
| F108 | Idea: peso de los peinados | Visto en F101: la trenza `cabello_trenza` tiene 24 886 vértices, más que todo el cuerpo (14 517). Revisar un presupuesto de vértices por peinado al rehacerlos (con F86). |
| F109 | `probar_exportar` no vigila la jerarquía de huesos | Visto en F102: con `LeftHand` colgada a propósito de `LeftUpperArm`, `probar_exportar.gd` siguió en verde; solo lo detecta `probar_retarget` (por su `.sh`). Añadir una comprobación de padre de cada hueso contra `SkeletonProfileHumanoid`. |
| F110 | Tirón al pulsar Exportar | Visto en F99: tras la opción B, `probar_exportar_hilo` pasa con poco margen (359–384 ms, límite 400). El tirón que queda es el primer fotograma tras pulsar Exportar (`start_export` en el hilo principal, unos 200 ms según la ficha F99). Bajarlo para tener margen. |
| F111 | Idea: versión rápida de probar_exportar_datos | Visto en F105: tarda ~18 min por los 243 cuerpos aleatorios comparados con MPFB. Una versión corta para la batería (menos cuerpos) y la larga para pasarla de vez en cuando. |
| F112 | `probar_textura_pieza` da 3 fallos | Visto en M61b2 (2026-12-11): dos comprobaciones esperan la lista de parámetros de 8 zonas (pasaron a 32 en M61b1) y la tercera compara el `.glb` con una referencia antigua (¿M61b1 o M67?). Averiguar qué cambió y arreglar código o pedir aprobación para la prueba. |

## Medias

Cada una lleva varios pasos. Hay 64. De M1 a M4 son de la Fase PO (ficha `ruta/pasos/po_piel_y_ojos.md`).

| Código | Tarea | Qué es |
| --- | --- | --- |
| M1 | OV.2 Ojos (listo) | Pupila (tamaño y forma), brillos, iris de dos colores y cada ojo por separado. |
| M2 | OV.3 Ojos exportados (en parte: textura completa; mirada por huesos con el VRM, ver D65) (listo, falta revisión visual) | Que los ojos y la mirada salgan en el .glb. |
| M2b | Mirada en el .glb y VRM | Iris en malla aparte pesada a LeftEye/RightEye (diseño en la ficha M2); con la exportación VRM. |
| M3 | PO.2 Maquillaje (listo) | Pecas por zona del cuerpo y maquillaje de ojos (sombra y delineado, hasta 3 mm). |
| M4 | PO.5 Hornear la piel (listo, falta revisión visual) | Que toda la piel decorada salga en el .glb y se guarde en el proyecto. |
| M5 | Rehacer expresiones y visemas (listo, falta revisión visual) | Se quitaron porque se veían mal. Se rehacen con los ojos nuevos. |
| M6 | Boca que se abre (listo, falta revisión visual) | Dar pesos al hueso de la mandíbula, o una boca con dientes y lengua. Decidido (usuario, 2026-12-07): primero pesos al hueso `Jaw` (como VRoid); dientes y lengua como pieza aparte, más adelante. Debe permitir desde lo normal hasta lo extremo. |
| M7 | Ojos más extremos (listo, falta revisión visual) | Más recorrido en los deslizadores de ojos, y separación de los ojos. Pedido del usuario: ojo e iris más grandes, ojos más separados y más inclinados, y más cerrados (efecto achinado); de lo normal a lo extremo, y que las expresiones (M5) funcionen con todo ese recorrido. |
| M8 | Estilo como archivo (listo, falta revisión visual) | Sombras, contorno y luz guardados en un archivo. Un estilo nuevo sería un archivo nuevo. |
| M9 | Contorno por zona (listo, falta revisión visual) | Más fino en la cara, sin grumos en los dedos y con color propio. |
| M10 | Windows (pospuesto: cuando el programa esté listo para lanzarse, con F51 y F30) | Build, paquete .zip y pruebas con rutas que tienen tildes. |
| M11 | Estudio de poses (listo, falta revisión visual) | La parte interna ya está. Falta la pestaña para girar huesos, guardar la pose y sacar un PNG transparente. Aprobado por el usuario (2026-12-08): crear la pestaña nueva sin interferir ni solapar con lo que ya hay. |
| M12 | Poses (listo, falta revisión visual) | Biblioteca de poses, pose en espejo, mezcla de dos poses, partes bloqueadas y gestos de mano. |
| M13 | Foto del estudio (listo, falta revisión visual) | Lente, vista ortográfica, alta resolución, hoja de giro y modos de dibujo (silueta, contorno, color plano, facetado, maniquí de cajas, normales y profundidad). |
| M14 | Borrar la piel tapada al exportar (listo, falta revisión visual) | Un .glb más ligero y sin piel que asome bajo la ropa. |
| M15 | Largo de manga, pernera y falda (listo, falta revisión visual) | Como deslizadores de cada prenda. |
| M16 | Deshacer con piezas (listo, falta revisión visual) | Hoy no se puede deshacer poner o quitar una pieza. |
| M17 | Assets con deslizadores (listo, falta revisión visual) | Tamaño y posición de alas, colas, tentáculos y cola de tiburón. Genérico: cualquier asset de su categoría o apartado que llegue después (alas de ángel, garras…) tiene sus deslizadores sin tocar código. |
| M18 | Arreglos de assets (pospuesto: cuando se arreglen y se den pesos a todos los assets seguidos) | Falda con pesos de piernas, kigurumi sin rasgarse y juntar piezas sueltas en una sola. |
| M72 | Deshacer color y sitio de piezas (listo, falta revisión visual) | Que Ctrl+Z también deshaga cambiar el color (y las zonas) de una pieza puesta y mover un accesorio. Visto en M16. |
| M73 | Botones de Deshacer y Rehacer (listo: ya existían desde IU.4/IU.6b, en la barra superior; `probar_barra_superior` TODO BIEN) | Dos botones pequeños de flecha arriba de la ventana de edición, además de Ctrl+Z y Ctrl+Y. |
| M19 | Visor transparente (listo, falta revisión visual) | Cristal en el casco (piezas con transparencia). |
| M20 (pospuesto: cuando se modelen más assets) | Taller: más objetos | Escudos, hachas, mazas, bastones y puntos de agarre (mano, espalda, cadera). Partida en M20a–M20e. |
| M20a | Objetos de pack en los puntos de agarre (listo, falta revisión visual) | Los 4 anclajes y «Colocar» ya existen (13.1a–13.3e), pero un objeto rígido de un pack `claude_*` pierde sus zonas (`PieceImport` no lee `COLOR_0`) y `probar_zonas_packs` exige zonas. Que un objeto de pack se cuelgue de mano, espalda o cadera con sus zonas, en el editor y en el `.glb`. |
| M20b | Escudos (listo, falta revisión visual) | Primera familia de objetos, con su generador y su pack `claude_escudos` (tras M20a). |
| M20c | Hacha y maza de muestra (listo, falta revisión visual) | Solo una de cada, en `claude_objetos`, para probar el agarre (con el bastón y los escudos). El resto de armas lo hace el usuario con sus assets. |
| M21 | Memoria (listo) | Investigar los 0,48 GB de RAM de más al arrancar. |
| M22 | Pelo de varios colores (listo, falta revisión visual) | Mechas, puntas de otro color y degradado. Idea nueva. |
| M23 | Cicatrices, lunares y marcas (listo, falta revisión visual; después de D1 · PO.3, aprobado: 16 diseños procedurales con color desde el tono de piel) | Usan lo mismo que los tatuajes (D1), con otra biblioteca. |
| M24 | Maquillaje completo (listo: hecho en M24a y M24b; partida en M24a y M24b; investigación: `ruta/investigacion_maquillaje.md`) | Maquillaje de toda la cara y pintura facial. |
| M24a | Pintura facial (listo, falta revisión visual) | 12 diseños por código (ficha `ruta/pasos/M24a_pintura_facial.md`) con color, intensidad, grosor, difuminado, variante y lado. |
| M24b | Resto del maquillaje de cara (listo, falta revisión visual; ficha `ruta/pasos/M24b_maquillaje_cara.md`) | Base, contorno e iluminador; formas de labios y de rubor. Sobre el mismo sistema (SkinPaint y toon_soft). |
| M25 | Piel con sudor o mojada (listo, falta revisión visual) | Más brillo por zonas (ficha `ruta/pasos/M25_piel_mojada.md`): Mojado y Tipo (sudor o mojada) en Acabado. |
| M26 | Materiales para la piel (listo, falta revisión visual) | Ficha `ruta/pasos/M26_materiales_piel.md`: «Material» en Acabado, con Piel normal y los 10 de serie de `materiales.json` (brillo, metal, borde y emisión). |
| M74 | Más materiales para piel y piezas (listo, falta revisión visual) | «Porcelana» y «Piedra» añadidos a `materiales.json` (ficha `ruta/pasos/M74_mas_materiales.md`). **Pendiente, decisión del usuario:** usar en la piel los materiales propios (hoy solo los de serie); hace falta guardar su id en el proyecto, no un número. |
| M75 | Materiales propios en la piel | Visto en M74: guardar en el proyecto el id del material (no su posición) y, en el `.gmolde`, el material entero. Cambia el formato del proyecto. Para más adelante: la piel tendrá materiales propios como escamas y colores. |
| M27 | Texturas en la ropa (listo, falta revisión visual; ficha `ruta/pasos/M27_texturas_ropa.md`) | Trama de tela, metal rayado y escamas, como opción de cada material («Más» del editor de materiales). Solo en el editor: no viaja al `.glb`. El código (`material_pattern.gd`) sirve luego para la piel (M75). |
| M27b | La textura de la ropa en el `.glb` (listo, falta revisión visual; ficha `ruta/pasos/M27b_textura_ropa_glb.md`) | Hornearla en una imagen para las piezas que tienen UV. Medido: casi todas las prendas las tienen (proyección de cilindro, del código de esos 9 generadores); escudos y objetos, no. |
| M27c | UV sin solapes en los generadores (listo, falta revisión visual; ficha `ruta/pasos/M27c_uv_sin_solapes.md`; packs regenerados; máscara de gas borrada, se rehará) | Visto en M27b: las UV de cilindro se pisan (forro y cara de fuera, los dos zapatos, mangas) y cruzan una costura; ahí el dibujo horneado sale del otro lado (casco felino: 71 % de vértices bien; botas: 59 %). Con UV propias saldría todo igual que en el editor. |
| M30 | Más deslizadores de cuerpo (listo, falta revisión visual; ficha `ruta/pasos/M30_deslizadores_pies_dedos_orejas.md`) | Pies, dedos y orejas. Hecho sin Blender: «Pulgar» (Dedos) y «Dedos» (Pies), de Proporción. Orejas y forma del pie: M30b. |
| M30b | Más formas de orejas y de pie (listo, falta revisión visual; ficha `ruta/pasos/M30b_orejas_elfo_pie.md`) | **Orejas de elfo (pedido por el usuario el 2026-12-09):** además de la punta que ya hay, poder bajarlas, girarlas y echarlas hacia delante, como los elfos del anime (orejas largas que salen hacia los lados y caen un poco). Si MakeHuman no basta (giro y bajada: `ear-rot`, `ear-trans`), hacer formas propias. Formas de MakeHuman sin usar: ancho y largo del pie, tobillo, lóbulo, giro y borde de la oreja. ~16 formas (396 → 412), `cuerpo.glb` ~+1,2 MB, ~+21 MB de memoria; regenerar `datos/` y cambiar `probar_carga`. Ver §6 de la ficha M30. Hecho: Orejas › Altura, Inclinación y Elfo (forma propia); Pies › Ancho, Largo y Tobillo. Fuera (idea): lóbulo, borde y posición de la oreja. |
| M31 | Más animaciones | Más clips en la lista y poder cargar las tuyas. (listo, falta revisión visual) Botón «Más clips…» (.glb/.gltf humanoide; los 12 clips de `UAL1_Extra.glb` se cargan con él, no de serie: las pruebas cuentan 5 clips). Ideas: de serie si se actualizan esas cuentas; guardar los clips en el proyecto; mapa de nombres (Mixamo). |
| M31b | Clips de Extra de serie y reposo como aviso | (listo, falta revisión visual) Los 12 clips de `UAL1_Extra.glb` salen de serie en la lista «Animación» (se añaden al cargar el editor, en `body_view.gd`; la lista tiene 22 filas). `REST_DEG` (25°, PROVISIONAL) ya no rechaza: un reposo que no es pose T carga con aviso «puede verse torcido»; archivo ilegible, sin animaciones o no humanoide se siguen rechazando. |
| M32 | Estilos semirrealista y pixel art (listo, falta revisión visual; ficha `ruta/pasos/M32_estilos_semirrealista_pixel.md`) | Dos estilos nuevos. El pixel art es para imágenes del estudio, no para el .glb. Hecho: «Semirrealista» en Acabado (archivo `estilos/semirrealista.json`) y «Pixel art» en la lista «Dibujo» del estudio (vista, PNG y hoja de giro). |
| M33 | Piezas que crecen (listo, falta revisión visual) | Cuernos, púas, placas y cristales con un deslizador de largo. |
| M34 | Vida en la vista (listo, falta revisión visual) | Parpadeo automático y pequeños movimientos de ojos. |
| M36 | Zonas de daño (listo, falta revisión visual) | Exportar una forma de choque por hueso, para el daño por zonas en el juego. |
| M38 | La mano agarra sola (listo, falta revisión visual; ficha `ruta/pasos/M38_mano_agarra_sola.md`) | La mano se cierra según el tipo de arma. El giro de los objetos en la mano, en M38b. |
| M38b | El mango dentro del puño (listo, falta revisión visual; ficha `ruta/pasos/M38_mano_agarra_sola.md` §5) | Elegido por el usuario: las piezas de postura «puno» (espada, hacha, maza, bastón, antorcha, linterna y las que no tienen categoría) se cuelgan de la mano giradas para que el mango pase por dentro del puño; el puño se abre un poco para que quepa. |
| M39 | Luces como pieza (listo, falta revisión visual; ficha `ruta/pasos/M39_luces_como_pieza.md`) | Antorcha, linterna y orbe que dan luz. Exportar la luz al `.glb` (Godot sí escribe `KHR_lights_punctual`) queda como tarea aparte. |
| M39b | Idea: las luces de las piezas en el `.glb` | Visto en M39: Godot 4.7.2 escribe `KHR_lights_punctual`, pero hay que pasar los datos de la luz por el horneado (`glb_exporter.gd`, `character_baker.gd`) y colgarla del anclaje. Hoy el `.glb` sale sin luces. |
| M40 | Exportar optimizado para juego (listo, falta revisión visual; ficha `ruta/pasos/M40_exportar_optimizado.md`) | Todo en una sola malla y una sola textura. Casilla «Optimizado para juego» al exportar: una malla, un material y un atlas de 2048; solo el `.glb`. |
| M40b | Idea: lo que pierde el optimizado | Visto en M40: la malla junta es mate (sin metal, rugosidad ni emisión por zona), las líneas del ojo van con recorte (sin borde suave) y no lleva `.tres` toon. Un segundo atlas de metal/rugosidad/emisión y un toon para la malla junta. |
| M41 | Deslizador «Exageración» (listo, falta revisión visual; ficha `ruta/pasos/M41_exageracion.md`) | Lleva todos los valores más lejos de golpe. |
| M42 | Delineado abajo y rabillo (listo, falta revisión visual; ficha `ruta/pasos/M42_delineado_abajo_rabillo.md`) | Engordar también la línea de abajo del ojo y añadir una punta de rabillo anime, con filas en la tira como la de arriba. Pintarlo en la piel se probó y se descartó: se notaba el corte. |
| M43 (listo) | Guardar el .glb en un hilo | Quita unos 180 ms al final de exportar. Antes hay que resolver qué pasa si se cierra la ventana a mitad (OPT.3c). |
| M44 | Pelo con la cabeza muy grande (listo, falta revisión visual) | Con Cabeza › Tamaño ×2,5 la nuca del pelo se hunde en cuello y hombros en el .glb. En el editor no pasa. |
| M45 | Hombros de la mujer musculada (listo, falta revisión visual) | `shoulder_height_decr` invierte 4 triángulos con mujer, músculo y grasa al máximo. |
| M46 | Varios personajes a la vez (listo) | Compartir la caché del mapa del cuerpo por especie, para no rehacerla al pasar de uno a otro. |
| M47 (pospuesto: hacerlo junto al próximo cambio de formato de pack o con M21; medido en `ruta/pasos/M47_piezas_rigidas_ligeras.md`) | Piezas rígidas más ligeras | Colas, cascos, gorras y orejas guardan el mismo movimiento en cada vértice. Con uno por forma se ahorran unos 61 MB. |
| M48 (pospuesto: hasta que una especie con más huesos —alas, colas con huesos— lo necesite; medido: MPFB da hasta 6 influencias, `blender/poner_rig.py` recorta a 4; 608 vértices de tronco y cuello, error máx. 3,9 mm con el tronco a 45°) | Exportar con 8 influencias | Opción de exportar con 8 influencias por vértice. Godot lo admite; otros motores solo leen 4. |
| M76 (pospuesto: cuando el responsable tenga sus propios assets) | Quitar los packs gratuitos de la fase inicial | Las prendas de MakeHuman y OverScore (y lo que dependa de ellas: presets, pruebas como la lista `REMAKE` de `probar_ropa_extremos.gd`, créditos y ejemplos) se van del programa. Sustituye a la antigua M49 (rehacer 25 de esas prendas), que se borra. |
| M77 | Idea (Android): bajar la memoria del driver | Visto en M21: el driver de la tarjeta reserva ~250 MB en cuanto se lee la malla del cuerpo (`surface_get_arrays`, 42 llamadas en 25 archivos). Guardar también la base del cuerpo en la CPU (igual byte a byte) y usarla en esas llamadas. Solo para la versión de Android; en PC no compensa (ver `ruta/pasos/M21_memoria.md` §5). |
| M78 | Diálogo para importar piezas (13.3f) (listo, falta revisión visual; botón «Importar pieza…» en Accesorios, `pieces_panel.gd`; prueba `probar_importar_dialogo.gd`) | Visto en M60a: no hay forma de importar una pieza (`.glb` propio) desde la interfaz; solo por código y en las pruebas. Comprobar primero si existe en otro sitio (la tabla de funciones de plataforma tiene `importar_pieza`). Con interfaz: seguir el rumbo de interfaz del usuario. |
| M50 | La ventana según la plataforma (15.2b) (listo, falta revisión visual; ficha `ruta/pasos/M50_ventana_plataforma.md`) | La ventana consulta la tabla de funciones por plataforma. Necesita el Estudio (10.3). |
| M51 | TA.10 y TA.11 Cerrar el Taller (listo, falta revisión visual; ficha `ruta/pasos/M51_cerrar_taller.md`) | Mensajes de error claros, límites, documentación y el informe final del Taller. |
| M52 | Luces del estudio (listo, falta revisión visual; ficha `ruta/pasos/M52_luces_estudio.md`) | Varias luces de color que se mueven arrastrando, y luces animadas (órbita, parpadeo, pulso). |
| M53 | Escena del estudio (listo, falta revisión visual; básica, ampliar en v3; ficha `ruta/pasos/M53_escena_estudio.md`) | Varios personajes, objetos de apoyo (cubo, silla, escalera), fondos y efectos de foto (niebla, desenfoque, viñeteado).  Versión básica ahora (aún no hay objetos de fondo ni fondos: lo mínimo con lo que haya); ampliar en la versión 3. |
| M54a | Capas en PNG (listo, falta revisión visual; ficha `ruta/pasos/M54a_capas_png.md`) | Del mismo encuadre, una carpeta con una capa por PNG: color, color plano, líneas (sobre transparente), silueta, profundidad y normales. Sale de los modos de dibujo de M13. Simple. |
| M54b | Capas en `.ora` (listo, falta revisión visual; ficha `ruta/pasos/M54b_capas_ora.md`) | Las capas de M54a en un archivo OpenRaster (zip con `mimetype` sin comprimir, `stack.xml`, `mergedimage.png` y miniatura), para abrirlo en Krita o GIMP. `ZIPPacker` existe en Godot 4.7.2 (comprobado: `open`, `start_file`, `write_file`, `compression_level` = `COMPRESSION_NONE`). Si Krita y GIMP lo abren, lo comprueba el usuario. Necesita M54a. Simple. |
| M54c | Formatos de viñeta (listo, falta revisión visual; ficha `ruta/pasos/M54c_formatos_vineta.md`) | Forma de la foto: libre, 1:1, 4:3, 3:4, 16:9, 2:3 y panorámica 3:1, con un marco en la vista; la imagen y las capas salen con esa forma. Simple. |
| M54d | Hoja de expresiones (listo, falta revisión visual; ficha `ruta/pasos/M54d_hoja_expresiones.md`) | La cara con cada expresión VRM (neutra, `happy`, `angry`, `sad`, `surprised`, parpadeo y las visemas) en una rejilla PNG con su nombre, cámara ortográfica a la cabeza. Medio. |
| M54e | Imagen de referencia de fondo (listo, falta revisión visual; ficha `ruta/pasos/M54e_referencia_fondo.md`) | Cargar un PNG o JPG detrás del personaje en la vista, con opacidad; no sale en la foto salvo que se elija. Convive con el fondo de M53. Medio. |
| M54f | Rejilla de perspectiva (listo, falta revisión visual; ficha `ruta/pasos/M54f_rejilla_perspectiva.md`) | Suelo a cuadros y línea del horizonte según la cámara (lente de M13), en la vista y como capa aparte (PNG transparente); en ortográfica, rejilla paralela. Medio. |
| M54g | Giro animado (listo, falta revisión visual; ficha `ruta/pasos/M54g_giro_animado.md`) | Secuencia PNG del giro (N vistas, como la hoja de giro). Godot no escribe GIF ni APNG (comprobado: `Image` solo guarda PNG, JPG, WebP, EXR y DDS; `MovieWriter` graba toda la ejecución, no sirve dentro del programa), así que vídeo, no. **Decide el usuario**: solo secuencia PNG; APNG con un escritor mínimo propio (MIT: reempaqueta los PNG de Godot, color completo y transparencia suave); o GIF con un codificador propio (MIT: paleta de 256 colores y LZW, transparencia de 1 bit, más código). Medio.  Decidido (usuario): secuencia de PNG + APNG con escritor propio mínimo (MIT); GIF quizá más adelante. |
| M56a | Taller desde imagen: el dibujo como textura de la pieza (listo, falta revisión visual; ficha `ruta/pasos/M56a_dibujo_textura.md`; receta `version` 2) | Casilla «Usar el dibujo como textura»: UV planas de frente y detrás, la imagen de origen como textura y el lateral con el color. |
| M56b | Taller desde imagen: separar zonas por color (listo, falta revisión visual; ficha `ruta/pasos/M56b_receta_v3.md`; receta `version` 3) | Varias zonas de color de la imagen, cada una con su región y su color en la receta (cambia el formato). Aprobado por el usuario (2026-12-10): la receta sube a `version` 3; las recetas de la versión 2 se siguen leyendo como recetas con una sola zona. Hacerlo junto con los demás cambios de la versión 3, si los hay, para adaptarlo todo a la vez. |
| M56c | Taller desde imagen: máscara hecha a mano | Pincel para añadir o quitar silueta sobre la miniatura (interfaz grande; guardar la máscara cambia el formato). |
| M57 | Taller: calidad (partida en M57a… M57e; el contador de triángulos ya existe, TA.3c, y las miniaturas automáticas al guardar, TA.5b) | Silueta encima para comparar, número de lados, recentrar el pivote, historial de recetas y exportar a OBJ. |
| M57a | Taller: exportar a OBJ (listo, falta revisión visual; ficha `ruta/pasos/M57a_exportar_obj.md`; sin cambio de formato ni controles nuevos) | «Exportar» admite `.obj`: escribe `.obj` + `.mtl` (un material por región) y el dibujo en `.png`. |
| M57b | Taller: silueta encima para comparar (listo, falta revisión visual) | En Desde imagen, la imagen de origen semitransparente sobre el visor para comparar con la pieza. Sin cambio de formato; un conmutador en el visor (interfaz pequeña). |
| M57c | Taller: recentrar el pivote (listo, falta revisión visual; ficha `ruta/pasos/M56b_receta_v3.md`; receta `version` 3) | Elegir el origen de la pieza (base, centro o mango). Cambia el formato: campo en la receta (hacerlo con la `version` 3 de M56b). |
| M57d | Taller: número de lados (listo, falta revisión visual; ficha `ruta/pasos/M56b_receta_v3.md`; receta `version` 3) | Lados de las piezas redondas de la espada (mango, pomo). Cambia el formato (receta `version` 3, con M56b). |
| M57e | Taller: historial de recetas | Lista de versiones anteriores de la pieza para volver a una. Interfaz grande; guardarlo en el pack cambia el formato. |
| M58 | Icono del .exe, instalador y firma | Icono propio en el `.exe` (`rcedit` con Wine), un instalador y firma de código (de la ficha 8.4). |
| M59 | Proyecto con la malla dentro (.gmoldez) | Que el `.gmolde` pueda llevar la malla de las piezas importadas (de la ficha 13.3). Decisión del usuario (2026-12-11): el archivo para compartir personajes es el `.gmolde` (con esto, completo); el código corto `GM2` (M64) es para pegar como texto. |
| M60a | Textura de las piezas importadas en la vista y en el .glb (listo, falta revisión visual) | 13.3h-b, que nunca se hizo: hoy la textura de una pieza importada no se ve ni sale en el `.glb` (ficha `ruta/pasos/M60_recortes_texturas_piezas.md`). |
| M60b | Recorte de textura en las piezas (listo, falta revisión visual) | Alpha scissor (plumas, hojas) en la vista, el `.glb` (`MASK`) y el `.tres`, y `SkinCull.see_through` mirando el alfa de la textura (de la ficha 13.3h). |
| M60c | Recorte de textura en las piezas con zonas (listo, falta revisión visual) | Visto en M60b: las piezas con zonas (objetos de pack, `ZoneExport.split`) rehacen sus materiales al exportar y en el `.glb` salen sin recorte (`MASK`). |
| M61a (listo, falta revisión visual; ficha `ruta/pasos/M61a_importar_material.md`) | Importar un `.json` de material | «Importar…» en el editor de materiales: añade a los tuyos los materiales de un `.json` (el mismo formato de «Guardar»; sin cambio de formato). |
| M61b | Más de 8 zonas por pieza (partida en M61b1–M61b3; ficha `ruta/pasos/M61b_mas_zonas.md`) | Decisión del usuario (2026-12-11): opción B directa, mapa de zonas en textura (id por píxel), coherente con M56b; máximo 32 zonas (PROVISIONAL). Sin mapa, el color por vértice como hoy y el `.glb` idéntico (sha256). Con mapa, en el `.glb` las zonas opacas horneadas en texturas y las transparentes (cristal) como superficie aparte (BLEND). Deja preparada M61c. Cambio de formato aprobado: solo un mapa opcional por pieza en el pack. |
| M61b1 (listo; ficha `ruta/pasos/M61b_mas_zonas.md` §6) | Mapa de zonas en el shader | El shader de pieza y el contorno leen la zona de un mapa R8 (id por píxel) si la pieza lo tiene (`PieceShader.set_zone_map`); `ZONES` 8 → 32 (PROVISIONAL). Sin formato nuevo; ninguna pieza de la app tiene mapa todavía. |
| M61b2 (listo, falta revisión visual; ficha `ruta/pasos/M61b_mas_zonas.md` §M61b2) | Exportar piezas con mapa de zonas | Zonas opacas horneadas (albedo, ORM, emisión) en una superficie `<pieza>_mapa`; cada zona transparente, su superficie BLEND (`ZoneMapBake`). El `.glb` de hoy, idéntico (sha256). |
| M61b3 | Mapa de zonas en los packs y en el proyecto | `pack.json`: `"mapa_zonas"` opcional por pieza (aprobado) y zonas 8–31; editor de zonas con más de 8. Cambio de `.gmolde` aprobado por el usuario (2026-12-11): `zonas` hasta 32, código entero 0–31 (aditivo); `"codigo"` del `pack.json` 8–31. |
| M61c | Zonas pintadas por el usuario | De la ficha mz: que el usuario pinte sus propias zonas. |
| M62 | Pelo y ropa de MakeHuman y OverScore con mapa (pospuesto con M76: decisión del usuario 2026-12-11, opción C de la ficha M62_mapa_mhclo.md; fuentes .mhclo recuperadas a recursos_externos/) | Sacar el mapa de sus `.mhclo` en Blender para que sigan al cuerpo (de la ficha mp). |
| M63 | Texturas de los peinados Quaternius (pospuesto con M76: pack gratuito que se quitará) | Hoy se ven lisos; el responsable las quiere como acabado final (de la ficha RE.1b). |
| M64a (listo) | Código de personaje más corto | Formato `GM2:`: solo lo que cambia respecto al personaje por defecto congelado (`character_default.gd`), 3 decimales, sha256 completo; `GM1` se sigue leyendo. Peor caso medido 1090 caracteres (antes ~2100). Pendiente: el responsable decide bajar `LENGTH_LIMIT` de F8 (4000 → 1500). |
| M65 | Más peinados para el pack por defecto | Añadir peinados nuevos (y quitar alguno de los actuales si hace falta), cada uno con su física propia (F12). |
| M66 | Integrar las armas CC0 descargadas | Convertir a pack las armas bajadas en F32, con sus créditos. |
| M67 | Ojo plano también en el .glb (listo, falta revisión visual) | F35 arregló el iris que se curvaba hacia dentro en ¾ solo en el editor (shader). En el `.glb` sigue curvado: hay que aplanar la membrana del ojo en `blender/cara_anime.py` y regenerar los datos. |
| M68 | Dientes y colmillos | Idea del usuario (2026-12-08): pieza de dientes (aparte, como dijo M6) con colmillos de tamaño ajustable: arriba, abajo o ambos, cada uno con su propio selector, y que puedan crecer hasta salir de la boca (vampiro, orco, bestia). Que sigan a `Jaw` y no atraviesen los labios con la boca cerrada ni en las visemas. |
| M69 | Definición muscular en la piel | Idea del usuario (2026-12-08): que la piel no se vea plana: músculos que se notan sobre la piel con sombras o pintado (no músculos rojos, sino sombras naturales), con un deslizador de cuánto se ven. Elegir lo que mejor vaya (mapa de normales, oclusión pintada o sombra en el shader) y que salga también en el .glb si se puede. |
| M70 | Color del contorno en Acabado (listo, falta revisión visual) | Visto en M9: el color propio del contorno por zona hoy se elige en el archivo del estilo. Poder elegirlo en Acabado exige guardarlo en el preset (cambia el formato). |
| M70b | Color del contorno por personaje en el Estudio | Visto en M70: `BodyMaterial.line_colors` es global (como `soft_enabled`); con varios personajes en el Estudio (`studio_cast`) todos comparten los colores del contorno. Pasarlo a cada material. |
| M71 | Dobladillo y prendas más largas (partida en M71a y M71b) | Visto en M15: hoy el largo solo acorta con un borde recto. Añadir dobladillo opcional y poder alargar más que la prenda original. |
| M71a | Dobladillo opcional al acortar (listo, falta revisión visual; ficha `ruta/pasos/M71a_dobladillo.md`) | Casilla «Dobladillo» en «Largo ▾»: la cara de dentro de la tela junto al borde cortado. Sin cambio de formato (`parametros.dobladillo`). |
| M71b | Alargar más que la prenda | Deslizador de largo por encima de 1: la tela sigue bajando por el brazo o la pierna, sigue al cuerpo y no atraviesa la piel (medido). Cambia la malla de la prenda (no el formato: el valor va en `parametros.largos`). |

## Difíciles

Cada una es una fase entera. Hay 27. De D1 a D3 son de las Fases PO y SL.

| Código | Tarea | Qué es |
| --- | --- | --- |
| D1 | PO.3 Tatuajes (aprobada por el usuario el 2026-12-08: va antes de M23; partida en PO.3a y PO.3b, D77) | Biblioteca de diseños, colocarlos en el cuerpo y que sigan a la piel. |
| D1a | PO.3a Tatuajes: núcleo, biblioteca de serie, shader, `.glb`, `.tres` y guardado (listo, falta revisión visual) | 8 diseños propios, 30 zonas, proyección sobre la piel; se guardan en el preset (`"tatuajes"`, opcional). Sin interfaz todavía. |
| D1b | PO.3b Tatuajes: interfaz, Deshacer y bibliotecas del usuario (listo, falta revisión visual) | Sección «Tatuajes» en Acabado (sencilla: se rediseñará), Deshacer (un arrastre = un paso) y PNG propios en `user://tatuajes/`. Mover uno de 10 cm tarda ~0,12 s (meta 0,1 s, PROVISIONAL). |
| D1c | Idea: colocar un tatuaje con un clic en el cuerpo | Después de PO.3b. |
| D2 | PO.4 Piercings | Piezas que siguen un punto de la piel (oreja, nariz, labio, ombligo). |
| D3 | SL.3 Brillos de cara (listo) | Brillos en la cara y piel que deja pasar un poco la luz. |
| D4 | TA.6 Equipar la espada del Taller | Ponerla en la mano y exportarla con el personaje. |
| D5 | TA.7 a TA.9 Camiseta del Taller | Que siga al cuerpo y se exporte junto con la espada. |
| D6 | Física en lo que cuelga | Pompones, cintas, correas, mangas anchas, faldas y capas, y vaivén de colas y tentáculos. |
| D7 | Pelo y piezas que se cruzan | Aplastar el pelo bajo la gorra, correas sobre el pelo y pernera dentro de la bota. Hacerlo con física cuando entren los cascos y demás assets: que aplasten el pelo e interactúen con él (hoy la gorra no oculta ni aplasta el pelo, visto en F15). |
| D8 | Contorno en el borde de la ropa pegada | Hoy sale dentado o se cuela el color de la piel. |
| D9 | Pies al suelo | Que los pies no floten al animar con las rodillas dobladas. |
| D10 | Posar arrastrando manos y pies | En el estudio, mover la mano y que el brazo la siga. |
| D11 | Hombro con el brazo arriba | La piel se hunde. Hace falta una forma que lo corrija. |
| D12 | Peinados propios | La solución de verdad para que el pelo largo no atraviese la espalda. |
| D14 | Huesos largos y gruesos | Brazos o piernas más largos o más gruesos, y un lado distinto del otro. |
| D15 | Especies sencillas | Elfo, orco, enano y gigante con presets y piezas. Necesita D14. |
| D16 | Niveles de polígonos al exportar | Low-poly, ligero, medio y completo. |
| D17 | Grado de realismo | De anime a semirrealista. |
| D18 | Taller desde imagen | Varios contornos, bisel, relieve y volumen abombado. |
| D19 | Manchas, rayas y escamas en la piel | Dibujos que siguen al cuerpo. Se apoya en los tatuajes (D1). |
| D20 | Pieles especiales | Piedra, metal, cristal, fantasma, y runas o venas que brillan. |
| D21 | Ropa importada que se ajusta sola | Cualquier prenda que importes sigue al cuerpo. |
| D22 | Ropa holgada | Que no copie cada bulto de la piel. |
| D23 | Sombra de cara limpia | La técnica del anime para la sombra de la nariz y las mejillas. |
| D25 | Armaduras por piezas | Placas que siguen al cuerpo, y capas con física. |
| D26 | Ojos extra y cuatro brazos | Ojos y extremidades extra, con física. |
| D27 | Genitales | Aprobado | seleccionador (no solo por el genenero del personaje | deslizador par tamaño: pieza aparte, apagada por defecto
| D28 | Taller: más familias | Piezas por revolución (jarrones, botellas, copas), vóxeles desde pixel art, piezas por capas de PNG, y cofres y cajas. |
| D29 | Taller: más ropa | Mangas y cuello como ajustes de la camiseta, y después guantes, calcetines, botas, pantalón y falda. |

## Muy difíciles

Son de largo plazo y cada una cambia mucho el programa. Hay 15. De L8 a L11 son los animales y monstruos.

| Código | Tarea | Qué es |
| --- | --- | --- |
| L1 | Exportar a VRM 1.0 | El formato de los programas de VTuber. Necesita tu permiso de red. |
| L2 | Android | El estudio de poses en el móvil o la tablet. Empieza con un APK de prueba y decide qué hacer con las 40 formas de cara (9.2c). |
| L3 | Base chibi y especies no humanas | Cuerpos con otra malla, no solo el humano. También una base de caricatura. |
| L4 | Plugin para Godot | El editor dentro de Godot, como una pestaña más. |
| L5 | NPC en el juego | Crear multitudes variadas mientras se juega. |
| L6 | Comunidad | Catálogo de packs, guía para crear piezas y traducciones. |
| L7 | Taller avanzado | 3D a partir de varias vistas, y un agente con skill de diseño 3D. |
| L8 | Monstruos con el cuerpo humano | Demonio (cuernos, cola, alas), gólem, robot y esqueleto. |
| L9 | Animales humanoides | Felino, lobo y reptil, con cabeza y pelaje nuevos. |
| L10 | Piernas de animal | Con el talón elevado. |
| L11 | Criaturas raras | Insectoide. |
| L12 | Escultura libre | Moldear la malla con pinceles. Necesita guardar formas dispersas. |
| L13 | Rig automático con IA | Poner huesos a mallas importadas (UniRig). Solo con una GPU de más de 8 GB. |
| L14 | Versión web | Con la exportación web de Godot, sin reescribir el núcleo en otro lenguaje. |
| L15 | Pincel de pelo | Dibujar mechones con un pincel, como en VRoid. La hoja de ruta lo veía muy caro. |



## Interfaz

Por decidir: la interfaz la trabajaré yo al final.

| Código | Tarea | Qué es |
| --- | --- | --- |
| I1 | Color al pasar el ratón | Cambio de color de 120 ms al pasar el ratón por un botón (de la ficha IU.10). Sin decidir. |
