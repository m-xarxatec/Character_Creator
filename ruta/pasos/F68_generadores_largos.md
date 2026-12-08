# F68 — Los generadores de packs escriben «largos»

> Ficha del 2026-12-08 (nivel: simple). Fila F68 del listado. Aprobada la opción A (más de 3 archivos) por el usuario.

## 1. Objetivo y «Hecho cuando»
**Objetivo:** que al regenerar un pack no se pierdan los `"largos"` (M15, D75) puestos a mano.
**Hecho cuando:** las 20 prendas con `"largos"` de los packs `claude_*` los reciben de los generadores, iguales a los
`pack.json` de hoy (mismo valor, justo tras `"id"`); `probar_largos_packs.py` pasa y falla si se cambia la tabla.

## 2. Diseño
Todos los generadores pasan por `zonas_pack.ficha` (MZ.3) al escribir cada ficha (`poner`, `ficha`, `pack_bomber.save`,
`generar_mono_corto.save`, `cortes.build`). En vez de editar ~25 generadores, un solo gancho: `zonas_pack.ficha` llama
a `largos_prendas.poner(card)`, con la tabla id → largos copiada de los `pack.json`. Prendas fuera de la tabla: sin cambio.
- Sus generadores (todos existen): `claude_trajes` (mono_rosa, chaqueta_capucha) → `claude_traje/generar_traje.py`;
  `traje_plumas` y `jersey_rosa` → `claude_bodysuits/`; `cargo_tactico` → `claude_cargo/`; `vestido_mangas_3` y `_4` → sus carpetas.
- `vestido_mangas_3` sigue solo con `manga` (como en M15); `_4` con manga y falda.
- Formato: `json.dumps(indent=1)` escribe la lista en varias líneas; los pack.json de hoy la llevan en una (a mano). Mismo
  JSON, distinto espacio: no se reescriben los pack.json (la prueba compara el JSON, no el texto).

## 3. Archivos
- Nuevos: `assets_3d_codex/herramientas/largos_prendas.py`, `assets_3d_codex/herramientas/probar_largos_packs.py`.
- Tocado: `assets_3d_codex/herramientas/zonas_pack.py` (import y una llamada).
- Documentos: listado, `PLAN.md`.
- FUERA de F68: `base` y `makehuman` (`blender/exportar_*.py`, GPL): sus «largos» siguen a mano. No se tocan: generadores,
  `pack.json`, .glb, presets, malla base, huesos, formato.

## 4. Prueba
`~/.venvs/gamemolde_assets/bin/python probar_largos_packs.py` (en `herramientas/`, con `ulimit`/`timeout`). Control negativo:
`mallas_franja` pernera → falda: «largos distintos». También sigue pasando `probar_zonas_packs.py`.
