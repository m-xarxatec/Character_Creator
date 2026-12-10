# F89: copiar la entrada de M31 a `godot/CREDITOS.txt`

Nivel: simple.

- Problema: `probar_licencias` falla porque la línea 15 de `CREDITOS.md` (Universal Animation Library, M31, CC0 de Quaternius) no está en `godot/CREDITOS.txt`.
- Archivos: `godot/CREDITOS.txt` (solo la línea 15, copia exacta).
- Licencia: CC0, admitida por la regla 5.
- Prueba: `(ulimit -v 4000000; timeout 120 godot --headless --path godot -s "$PWD/pruebas/godot/probar_licencias.gd" 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')`
