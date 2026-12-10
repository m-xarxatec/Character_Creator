# M50 — La ventana según la plataforma (15.2b)

> Ficha del 2026-12-10 (nivel: medio). Fila M50 del listado. Es el 15.2b de `15.2_funciones_por_plataforma.md`
> (§5 «15.2b — La ventana»), puesto al día con el código de hoy: el Estudio ya existe (M11, M12, M13), y desde 15.2a
> han salido «Más clips…» (M31), «Límites» (F22), la intensidad de la expresión (M5) y «Exportar en lote» (F11).

## 1. Objetivo y «Hecho cuando»

La ventana pregunta a `Platform.can()` y, en Android, lo que no hay **no se crea** (ni nodo ni atajo).
Hecho cuando, con la plataforma simulada «android», no existen Exportar, Ctrl+E, el diálogo `*.glb`, «Exportar en
lote», «Probar huesos», la lista de animaciones, «Más clips…», la de expresiones ni el informe; sí Abrir, Guardar y
el Estudio. En PC, la barra tiene los mismos botones, textos, atajos y orden que antes.

## 2. Diseño (una frase cada decisión)

1. **Banco de pruebas** (`banco_de_pruebas`): «Probar huesos», animaciones, «Más clips…», expresiones y su intensidad,
   e informe de deformación; «Límites» y «Prenda base» se quedan, porque sirven al posar en el Estudio.
2. **Exportar** (`exportar_glb`): botón «Exportar .glb», su atajo Ctrl+E, su diálogo, la fila «Ctrl + E» de Comandos y
   «Exportar en lote…» y, en el Taller, «Exportar» (pieza `.glb` suelta) y su diálogo (decidido por el coordinador:
   Android no exporta `.glb`, CLAUDE.md regla 3; sin fila nueva en la tabla). El mensaje (`message`) se crea siempre: lo usan Guardar y Abrir.
3. **Packs del usuario** (`packs_usuario`): `rescan_packs` solo lee `user://packs` si la plataforma lo tiene.
4. **Los usos protegidos** salen si su control es `null` (`set_pose_t`, `set_animation`, `update_report`,
   `_select_page`, la barra de arriba); sin informe, el botón del informe de la barra de estado se oculta.
5. **Autoprueba:** exportar solo con `exportar_glb`; las licencias se comprueban siempre.
6. **Nombres de nodo** para la prueba: `Exportar`, `ProbarHuesos`, `Animacion`, `Expresion`, `MasClips`, `ExportarLote`,
   `ExportarPieza` (Taller).
7. **Fuera:** la disposición táctil (15.3),
   `max_image_side` en el PNG del Estudio, y el núcleo (no sabe de plataformas).

## 3. Archivos

`godot/app/body_actions.gd`, `godot/app/main.gd`, `godot/app/commands_dialog.gd`, `godot/app/body_view.gd`,
`godot/app/taller_assets/workshop_page.gd`, `pruebas/godot/probar_plataforma.gd`. No se tocan: `godot/addons/creador/`, `platform.gd` (la tabla), `project.godot`,
`export_presets.cfg`, el tema.

## 4. Pruebas

`(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_plataforma.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')`

- **Antes de tocar código:** `-- --guardar-referencia` escribe `pruebas/capturas/15.2/arbol_pc.txt` (clase, nombre
  visible y atajo de cada botón de la ventana, en orden); después la prueba exige que el árbol de PC sea idéntico.
- Android simulado: `find_child(nombre, true, false)` es `null` para los 6 nombres e `InformeDeformacion`; ningún
  botón responde a Ctrl+E; ningún `FileDialog` con `*.glb`; Comandos sin «Ctrl + E»; botón del informe oculto; Abrir,
  Guardar y Estudio presentes; `set_pose_t` y `set_animation` no fallan.
- Fuera de `platform.gd`, ningún `.gd` de `app/` ni de `addons/` usa `has_feature("mobile"/"android")` ni `OS.get_name`.
- Control negativo: crear el botón Exportar sin preguntar → «android: no existe Exportar»; ídem el del Taller →
  «android: no existe ExportarPieza».
- Taller: diálogo `*.glb` solo en PC; `request_export` sin diálogo no falla.
- Además: `probar_autoguardado_taller`, `probar_presets_espada`, `probar_comandos`, `probar_ventana`, `probar_acciones`, `probar_estudio_pestana` y la autoprueba.

## 5. Juicio visual

En PC no cambia nada; Android se juzgará con el aparato (15.3). Prueba a mano: abrir el editor y ver la barra igual.
