# F101 — probar_pelo_proyecto_vacio en rojo («el cuerpo lleva heroe.tres»)

Nivel: simple. Archivos: `pruebas/godot/probar_pelo_proyecto_vacio.gd` (sin tocar el núcleo).

- Medido: la `heroe.tscn` exportada está bien: `Body` (14 517 vértices) lleva `heroe.tres` y nada más. Sin pelo, la prueba pasa.
- Causa: `_scene_data` tomaba como cuerpo la malla con más vértices; la trenza (`cabello_trenza`, 24 886 tras regenerar los packs) ya tiene más que el cuerpo, así que comparaba la trenza.
- Arreglo: el cuerpo se busca por su nombre, `Body` (el que el `.glb` pone y el que la `.tscn` apunta). Lo que mide la prueba no cambia: el `.tres` en el cuerpo y en ninguna otra malla.
