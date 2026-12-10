# F98 — `probar_cara_anime` en rojo

Nivel: simple.

**Causa:** la prueba lee `pruebas/fase_3/salida/cara_anime/cara_anime.json`, que solo genera `blender -b -P blender/cara_anime.py -- <ruta>` y que no está en git. Sin él: «ERROR Parse JSON» y «SCRIPT ERROR Nil a Dictionary». Además necesita ventana: sin ella se cuelga.

**Archivos:** `pruebas/bateria.sh` (genera el JSON si falta; salta la prueba en la parte sin ventana).

**Prueba:** con el JSON y `DISPLAY=:1`, 0 vértices sin pareja. Control negativo: sin el JSON, salen los dos errores.
