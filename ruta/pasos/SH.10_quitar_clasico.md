# SH.10 — Quitar el estilo Clásico

> Ficha del 2026-12-20 (nivel: medio, en dos subpasos). Decidido por el responsable el 2026-12-20. El código está escrito y probado: `ruta/codigo/sh10_luz/SH.10a.patch` y `SH.10b.patch`. Colocarlo es nivel simple.

## 1. Objetivo y «Hecho cuando»

El Clásico sale de la lista «Estilo». Un personaje guardado con él se abre en Anime, con el acabado del Anime (el guardado era para otro shader).

- **SH.10a, núcleo:** hecho cuando `probar_estilos`, `probar_presets` y `probar_proyecto` dan TODO BIEN.
- **SH.10b, app y pruebas:** hecho cuando las pruebas de §6 dan lo mismo que antes o TODO BIEN.

## 2. Nivel de modelo

Simple: aplicar el parche y lanzar las pruebas. Si un parche no encaja, parar.

## 3. Contexto mínimo

- `godot/addons/creador/style_library.gd`, cabecera y `read()`.
- `godot/addons/creador/preset.gd`, `from_dict()` y `_migrate()`.

## 4. Archivos

| Subpaso | Se cambian | Se borra |
| --- | --- | --- |
| SH.10a | `style_library.gd`, `preset.gd`; `probar_estilos.gd`, `probar_presets.gd`, `probar_proyecto.gd` | `godot/addons/creador/estilos/clasico.json` |
| SH.10b | `body_view.gd`, `finish_panel.gd`, `preset_file.gd`, `studio_cast.gd`; 24 pruebas que citaban el Clásico (pocas líneas cada una) | — |

**No se tocan:** `toon.gdshader`, `BodyMaterial.DEFAULTS` ni `probar_material.gd`. El shader del Clásico se queda sin uso y se borra en la fase 2: quitarlo ahora toca muchas más pruebas. Tampoco `revision-visual.md`.

## 5. Diseño

- `StyleLibrary.RETIRED := {"clasico": "anime"}` y `current(nombre)`: el id que se usa hoy. `read()`, `use()` y `BodyView.set_style_name()` pasan por ahí. Así un `.gmolde`, un preset o un estilo del usuario que diga «clasico» sigue abriendo.
- `Preset.from_dict()`: valida el acabado guardado como siempre y, si el estilo se quitó, pone el del que lo sustituye. Las versiones 1 y 2 (sin estilo) eran del Clásico: ahora abren en Anime. El formato y `VERSION` no cambian.
- `BodyView.set_anime_style(false)` pone ahora el semirrealista. Solo lo usan las pruebas.

## 6. Prueba

Sin ventana: `(ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s <prueba>.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')`

- **SH.10a:** `probar_estilos`, `probar_presets`, `probar_proyecto`.
- **SH.10b:** `probar_acabado`, `probar_deshacer_acabado`, `probar_dientes`, `probar_piezas`, `probar_pintar_piel`, `probar_piercings`, `probar_textura_pelo`, `probar_dibujo_piel_relieve`, `probar_piel_transparente`, `probar_normales_estilo`, `probar_relieve_bump`, `probar_brillo_piel`. Con ventana (sin `--headless`): `probar_contorno_color`, `probar_contorno_zona`, `probar_linea`, `probar_pelo`, `probar_sombra`, `probar_tatuajes`, `probar_piel_transparente_vista`, `probar_contorno_ropa_pegada`.

Que detecta el fallo: en `StyleLibrary.RETIRED`, dejar el diccionario vacío → `probar_estilos` falla en «quitado: «clasico» se lee como el anime» y `probar_presets` en «uno guardado en Clásico se abre en anime».

## 7. Trampas conocidas

- Con el parche a puesto y sin el b, `probar_acabado` y otras fallan: es normal, buscan el Clásico en la lista.
- `BodyMaterial.style_id()` sigue devolviendo "clasico" para una malla con el shader viejo y sin estilo puesto. Es interno y no llega al usuario.

## 8. Juicio visual

`(ulimit -v 8000000; timeout 900 godot --path godot)`

1. Estilo › Sombreado: ¿en la lista «Estilo» solo salen Anime y Semirrealista?
2. Abre un personaje que guardaste en Clásico, si tienes alguno: ¿te vale cómo queda en Anime?

## 9. Documentos

Con el paso b: `ruta/codigo/sh10_luz/SH.10b.docs.patch` (decisión D83).

## 10. Si te atascas

Si un parche no encaja o falla una prueba que no está en §7, para y dilo. No borres `toon.gdshader` ni cambies límites.
