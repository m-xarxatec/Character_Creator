# F106 — probar_animacion da SCRIPT ERROR

Nivel: simple. Archivos: `pruebas/godot/probar_animacion.gd`, `pruebas/bateria.sh` (sin tocar el núcleo ni el `.glb`).

- Medido: las pistas de la biblioteca de Quaternius apuntan a `%GeneralSkeleton:<hueso>`; el esqueleto del `.glb` se llama
  distinto, así que no resolvían (avisos en `player.play`) y el personaje no se movía (cadera siempre a 0,77 m).
- Arreglo: renombrar el esqueleto a `GeneralSkeleton` con nombre único (como hace `probar_retarget`).
- Si el `.glb` o la biblioteca no existen o no se importan: FALLO y `quit(1)` (antes se colgaba).
- Veredicto: `RESULTADO: TODO BIEN` / `N FALLOS`; mira que cada animación exista y que la cadera se mueva más de 5 cm (PROVISIONAL; medido 0,42 m).
- Batería: parte con ventana (`DISPLAY=:1`, 8 GB) con `probar_cara_anime` y `probar_animacion` (copia `al_azar.glb` de `probar_exportar` como `_anim.glb`, lo importa y lo borra).
- Control negativo: `.glb` inexistente da FALLO en 1 s; sin el renombrado, FALLO por cadera quieta (0,000 m).
