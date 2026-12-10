# F91 — Comprobar el bucle de la batería

Nivel: simple.

**Qué:** repetir con sus argumentos y su tiempo las 6 pruebas que fallaron en el bucle de la batería del 2026-12-10, y dejar `pruebas/bateria.sh` para lanzarla bien.

**Archivos:** `pruebas/bateria.sh` (nuevo).

**Diseño:** el script busca `pruebas/fase_*/probar_*.py` (Blender, 600 s) y `pruebas/godot/probar_*.gd` (sin ventana, 120 s); da sus argumentos a `probar_glb` y `probar_normales_leidas`; lanza `probar_importador.sh` al final; salta `probar_animacion` (F106). Guarda un `.log` por prueba y `RESUMEN.txt` (OK, FALLO o TIEMPO).

**Resultado:** importado, normales_leidas, glb y formas_propias pasan. Quedan F105 (`probar_exportar_datos` pasa de 600 s) y F106 (`probar_animacion`).
