# Instrucciones para el agente

Mandan `CLAUDE.md` y estas líneas.

## Qué lees y qué no (prioridad alta)

En cada paso, solo esto:

1. Estas instrucciones.
2. La ficha del paso, en `ruta/pasos/`.
3. Las líneas de código que cita su apartado 3, y solo si el parche no encaja o una prueba falla.

Nada más, salvo que el responsable lo pida. No abras los `.patch`: se aplican, no se leen. Tampoco `README.md` de esta carpeta, otras fichas, `PLAN.md`, `REGISTRO.md`, `revision-visual.md`, `ruta/DECISIONES.md` ni `diseno/`. No uses subagentes. De las pruebas, solo `FALLO`, `RESULTADO` y `ERROR`. Si crees que te falta algo, di qué y por qué, y espera.

## Paso 0, una sola vez

El responsable ya ha dado su OK. Desde la raíz:

```sh
mv -f ruta/codigo/sh10_luz/LISTADO_NUEVO.md "GameMolde listado de tareas.md"
patch -p1 --dry-run < ruta/codigo/sh10_luz/contexto.patch && patch -p1 < ruta/codigo/sh10_luz/contexto.patch
```

El primero cambia el listado viejo por el nuevo, sin abrirlo. El segundo añade la regla 0 a `CLAUDE.md` y ajusta una línea de `ruta/GUIA_MODELOS.md`.

## Cada paso

Orden: SH.10a, SH.10b, SH.11, SH.12, SH.13, SH.14, SH.15a, SH.15b. Uno cada vez.

1. Lee la ficha.
2. Ensaya: `patch -p1 --dry-run < ruta/codigo/sh10_luz/<paso>.patch`. Si dice `FAILED`, para y enseña solo esas líneas.
3. Da la PROPUESTA, en 10 líneas como mucho, y espera el OK.
4. Aplica el parche (el mismo comando sin `--dry-run`) y lanza solo las pruebas de la ficha. Comprueba que la prueba nueva detecta el fallo y deshaz ese cambio.
5. Si existe `<paso>.docs.patch`, aplícalo igual: pone al día `ruta/DECISIONES.md`, `diseno/GUIA_ESTILO.md` y `CLAUDE.md`, sin que los leas. Existe en SH.10b, SH.12, SH.13 y SH.15b.
6. Pon `[x]` en tu fila del listado y añade la de `PLAN.md` al final, sin leerlo: `printf '%s\n' '| fecha | paso | qué se hizo, medidas y pruebas |' >> PLAN.md`
7. Da las preguntas del juicio visual sin valorar las imágenes, el informe de 3 líneas y el mensaje del commit. Git lo ejecuta el responsable.
8. Para. El paso siguiente, mejor en una conversación nueva.

## Además

- No toques `revision-visual.md`, aunque otra norma lo pida. Se pone al día al terminar los ocho.
- Los límites PROVISIONALES los aprueba el responsable: da tu medida junto al límite.
- Los parches salen de `fc67b26`. Deshacer uno antes del commit: el mismo comando con `-R`.
- Con SH.10a puesto y SH.10b no, `probar_acabado` y otras fallan: es normal.
- `probar_contorno_ropa_pegada` ya daba medidas distintas en cada pasada antes de estos parches. Si falla por «piel en la línea», repítela una vez y di las dos medidas.
