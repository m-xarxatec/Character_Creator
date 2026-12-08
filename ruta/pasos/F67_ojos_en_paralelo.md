# F67 — Ojos y líneas en paralelo (entrar al estudio en menos de 1 s)

> Ficha del 2026-12-08 (nivel: medio). Pedido: opción «c» del diagnóstico «Estudio lento» (`PLAN.md`): entrar al
> estudio tarda ~1300 ms y `probar_estudio.gd` pide ≤ 1000 (`ENTER_MAX_MS`, no se toca).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que las texturas de los ojos y sus líneas (`GlbExporter.compute`, `eye_texture.gd`) tarden menos, sin
cambiar ni un byte de lo que salen.
**Hecho cuando:** `probar_estudio.gd` pasa sin tocar su límite (3 medidas); las texturas y UV de los 10 ojos y líneas
son iguales byte a byte a las de antes; pasan las pruebas de la lista de §4.

## 2. Archivos

- Tocados: `godot/addons/creador/eye_texture.gd` (la línea, partida en plan / filas / imagen),
  `godot/addons/creador/glb_exporter.gd` (`compute` y sus ayudantes de ojos), `pruebas/godot/probar_ojos_paralelo.gd`
  (nueva). Documentos: esta ficha, listado, `PLAN.md`.
- No se tocan: los shaders, `studio_view.gd`, `EYE_THREADS` (2: la fluidez de la ventana al exportar, medida en AC.6b),
  ningún límite de prueba.

## 3. Diseño

- **Medido antes** (un hilo, en este equipo): ojo 230 ms cada uno (130 de ellos, el campo de alturas), línea 155,
  línea inferior 30, pliegue 8, ceja 290. Ya iban en paralelo (AC.6b, `WorkerThreadPool`, 2 hilos), una tarea por malla:
  la ceja sola marcaba el final y cada lado se horneaba entero.
- **Lo que sobra:** las cuatro líneas de un lado salen idénticas a las del otro (mismos UV y mismos valores: misma
  huella md5). Si una malla tiene las mismas entradas (`is_eye`, UV, UV2, índices y valores) que otra anterior, no se
  hornea: copia su imagen (`duplicate`, objeto propio como antes) y sus UV.
- **Reparto:** una sola tarea de grupo, como ahora, con 2 hilos: primero los ojos enteros (su campo de alturas no se
  parte) y después las líneas en trozos de filas (`LINE_CHUNK_PIXELS`). `EyeTexture.line_plan` (en el hilo de
  `compute`, ~7 ms: UV, alto y las columnas) → `line_rows(plan, desde, hasta)` en cada tarea (solo lee el plan; escribe
  en su propio diccionario) → `line_image(plan, trozos)` junta los bytes en orden. `bake_line` = las tres seguidas, así
  que la cuenta es la misma y el resultado, idéntico.
- Nada del RenderingServer en las tareas: solo `Image`, arrays y diccionarios (como ya era).

## 4. Pruebas

`probar_ojos_paralelo.gd` (nueva, sin ventana, `--path godot`): con el cuerpo de `probar_estudio` (WORN), compara cada
textura y UV de `compute` con `EyeTexture.bake_eye`/`bake_line` en serie sobre las mismas entradas (iguales byte a byte)
y mide los dos tiempos (límite nuevo `# PROVISIONAL` con la medida). Control negativo: romper el orden de los trozos o
la copia de la línea repetida → FALLO. Pasan `probar_estudio` (3 veces), `probar_estudio_hilo`,
`probar_ojo_exportado`, `probar_hornear_piel`, `probar_exportar`, `probar_exportar_hilo`, `probar_estudio_pestana`,
`probar_poses_estudio` y la autoprueba.
