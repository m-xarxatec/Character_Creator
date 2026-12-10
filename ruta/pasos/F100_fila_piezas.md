# F100 — probar_fila y probar_piezas_limpias en rojo

Nivel: simple. Archivos: `pruebas/godot/probar_piezas_limpias.gd`, `pruebas/godot/probar_fila.gd` (sin tocar).

- piezas_limpias: el panel (F73) enseña también los accesorios rígidos con archivo (`RigidPiece.is_rigid`); la prueba solo contaba los que tienen `generador` (39 frente a 48 botones). Se alinea el filtro de la prueba con el del panel.
- fila: `help.size() == 60` pero `ayuda_deslizadores.csv` tiene 68 filas (M30/M30b, commit 7fcefab). El programa está bien; solo cambia la cuenta. PENDIENTE de aprobación del usuario (60 → 68).
