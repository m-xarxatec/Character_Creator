# `sh10_luz/` — luz y shader, antes de la revisión visual

> Escrito y probado el 2026-12-20 sobre el commit `fc67b26`. Sustituye al primer zip, que salía de `52ea010`.
> Para el responsable. El agente solo necesita `INSTRUCCIONES.md` y la ficha del paso.
> Un parche por paso. Cada uno se aplica sobre el anterior, en este orden, con su ficha y su OK.

| Paso | Qué consigue | Parche | Ficha (`ruta/pasos/`) |
| --- | --- | --- | --- |
| SH.10a | Quitar el Clásico: núcleo | `SH.10a.patch` | `SH.10_quitar_clasico.md` |
| SH.10b | Quitar el Clásico: app y pruebas | `SH.10b.patch` | la misma |
| SH.11 | Huecos libres en el shader de la ropa. No cambia el aspecto | `SH.11.patch` | `SH.11_huecos_varying.md` |
| SH.12 | Una luz de color ya no tiñe lo que no alcanza | `SH.12.patch` | `SH.12_luces_de_acento.md` |
| SH.13 | Semirrealista tipo Overwatch | `SH.13.patch` | `SH.13_semirrealista_overwatch.md` |
| SH.14 | Sombra nítida, también en las hojas | `SH.14.patch` | `SH.14_sombra_nitida.md` |
| SH.15a | Luz Héroe y contraluz a los dos lados | `SH.15a.patch` | `SH.15_luz_heroe.md` |
| SH.15b | Cada estilo, con su luz | `SH.15b.patch` | la misma |

También hay: `INSTRUCCIONES.md` (cómo trabaja el agente), `LISTADO_NUEVO.md` y `contexto.patch` (paso 0), los `.docs.patch` (lo que cambia en los documentos) y las muestras de `pruebas/capturas/sh10_muestras/` (git no las sube).

## Cómo se aplica un parche

Desde la raíz del repo:

```sh
patch -p1 --dry-run < ruta/codigo/sh10_luz/SH.10a.patch   # ensayo: no cambia nada
patch -p1 < ruta/codigo/sh10_luz/SH.10a.patch             # de verdad
```

- Si el ensayo dice `FAILED`, parar: el archivo cambió después de `fc67b26`.
- Deshacer, antes del commit: el mismo comando con `-R`.
- `patch` no toca git. El commit lo hace el responsable, uno por paso.

## Pruebas

Se pasaron las de las fichas y las que citan estos archivos, con los parches y sin ellos. Ninguna falla por los parches.

- `probar_piercings_panel` ya fallaba: «Manchas y rayas» está entre Tatuajes y Piercings, y la prueba no lo sabe.
- `probar_contorno_ropa_pegada` da una medida distinta en cada pasada, también sin los parches (prenda base: de 4 a 8, con límite 10). En el leotardo llegó una vez a 13, con límite 12.

## Qué no se pudo comprobar

- **La velocidad en una tarjeta gráfica real.** Aquí se probó con gráficos por software.
- **Los peinados y las piezas de otros autores** (MakeHuman, OverScore, Quaternius, KayKit): no están en el repo público. Se probó con el cuerpo y con casi toda la ropa `claude_*`.
- **`probar_contorno_zona`, `probar_contorno_color` y las de pelo**, enteras: piden un peinado que no está en el repo público.
- **En un móvil de verdad.** El renderizador Mobile sí se probó.

## Para quien use el personaje en un juego

- Luz principal: «Specular» 1, el de serie en Godot.
- Contraluz y luces de color: «Specular» 0. Así no tiñen lo que no alcanzan.

## Cuando todo esté hecho

Esta carpeta ya no hace falta: se borra en el último commit, con el OK del responsable.
