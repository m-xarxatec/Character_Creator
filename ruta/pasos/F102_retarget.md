# F102 — probar_retarget en rojo («t_con se anima como la biblioteca»)

Nivel: fuerte (mira huesos y exportación; no los cambia). Archivos: `pruebas/bateria.sh`,
`pruebas/godot/probar_ejes_perfil.gd`, la cabecera de `pruebas/godot/probar_retarget.gd` (sin tocar el núcleo, los huesos ni el `.glb`).

- Medido: la batería lanzaba `probar_retarget.gd` sola en `pruebas/godot/`, donde no hay `t_con.glb`: daba `inf°`. Con su
  lanzador `pruebas/fase_5/probar_overwrite_axis.sh` (y los `.glb` de `probar_exportar.gd` y `probar_ejes_perfil.gd`),
  `t_con` se anima a 0,00° de la biblioteca. La pose T y los huesos están bien.
- Arreglo 1: la batería lanza el `.sh` en lugar del `.gd` (detrás de las dos pruebas que escriben sus `.glb`).
- Medido también: `t_perfil_sin` se aparta 9,04 mm de `t_con` (límite 1 mm). Causa: M30 (commit `7fcefab`) añadió
  `toe_size_l` y `thumb_size_r` a `al_azar` en `probar_exportar.gd` y no en `probar_ejes_perfil.gd`, que debe hacer
  «el mismo cuerpo». Arreglo 2: las mismas escalas en las dos. Lo que mide la prueba no cambia.
- Control negativo: el de la cabecera (t_con sin Overwrite Axis) ya no salta desde el 5.16; el nuevo, colgar `LeftHand`
  de `LeftUpperArm` en `CharacterBaker._skeleton`, da 93,40°.
