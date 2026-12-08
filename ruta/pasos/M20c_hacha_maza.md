# M20c — Hacha y maza de muestra

> Ficha del 2026-12-08 (nivel: simple). Fila M20c del listado. Sigue la receta de M20a (`M20a_objetos_en_agarre.md`) y M20b (`M20b_escudos.md`): objeto rígido de pack con zonas en `COLOR_0`, sin campos nuevos.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** solo un hacha y una maza genéricas, en `claude_objetos` junto al bastón, para probar el agarre. El resto de armas lo hace el usuario.
**Hecho cuando:**
1. `claude_objetos` trae `hacha` y `maza`, rígidas (`sigue_al_cuerpo: false`), en `socket_hand_r`.
2. En el editor y en el `.glb`, sus 3 zonas (madera, metal, cuero).
3. `probar_objetos_agarre`, `probar_packs`, `probar_zonas_packs.py` y `probar_licencias` en verde; sin campos nuevos en `pack.json`; presets, malla y huesos sin cambios.

## 2. Archivos

- `assets_3d_codex/claude_objetos/generar_objetos.py` (reutiliza `lathe`, `write_glb`, `card`; añade `prism` para la hoja) → `godot/packs/claude_objetos/` (`pack.json`, `hacha.glb`, `maza.glb`).
- `assets_3d_codex/plan_assets.md` (fila), `CREDITOS.md` y `godot/CREDITOS.txt` (fila del pack lista sus piezas), `CLAUDE_MAX_BYTES` en `pruebas/godot/probar_packs.gd`.
- Prueba: ampliar `pruebas/godot/probar_objetos_agarre.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: núcleo, `app/`, formato de `pack.json`, presets, malla, huesos, otros límites.

## 3. Diseño

1. Agarre (cuero, 22 cm) en el origen, largo por +Y; la hoja del hacha sale por +Z.
2. Hacha de 66 cm (y −0,26 a 0,40): mango de madera, contera y collar de metal, hoja de metal (prisma convexo de 1,4 cm).
3. Maza de 64 cm (y −0,21 a 0,43): mango de madera, pomo, collar y cabeza facetada de metal.
4. Zonas: (0,0,0) madera, r = 1 metal, g = 1 cuero.

## 4. Prueba

Hacha y maza en `socket_hand_r` con `COLOR_0` 0, 1 y 2 y 3 zonas de `pack.json`; en el `.glb`, `hacha_m0_zona0..2` y `maza_m0_zona0..2`. Control negativo: hacha sin cuero -> falla.

## 5. Riesgos

Como M20a: en reposo el objeto no queda «embrazado»; se ajusta con «Colocar» o en el juego.
