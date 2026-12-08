# M20b — Escudos

> Ficha del 2026-12-08 (nivel: medio). Fila M20b del listado. Usa lo que dejó M20a
> (`ruta/pasos/M20a_objetos_en_agarre.md`): objeto rígido de pack con zonas en `COLOR_0`, sin campos nuevos.
> Escrita tras leer `generar_objetos.py`, `probar_objetos_agarre.gd`, `body_view.gd` (`_set_accessory`),
> `blender/anclajes.py` y `recursos_externos/armas_cc0/` (licencias y `DESCARTADOS.txt`).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** primera familia de objetos: 3 escudos de pack que se cuelgan de la mano izquierda (de serie) y, con
«Colocar», de la espalda, con zonas madera, metal y cuero.
**Hecho cuando:**
1. Pack `claude_escudos` con rodela, escudo de cometa y escudo rectangular, rígidos (`sigue_al_cuerpo: false`),
   colgados de `socket_hand_l`.
2. En el editor y en el `.glb`, sus 3 zonas; «Colocar» lo lleva a `socket_back`.
3. `probar_objetos_agarre`, `probar_packs`, `probar_zonas_packs.py`, `probar_licencias` y `probar_exportar_zonas` en
   verde; sin campos nuevos en `pack.json`; presets, malla base y huesos sin cambios.

## 2. Origen (decisión)

**Se generan, no se convierten:** KayKit Mini-Game no trae escudos, y los de Quaternius Medieval Weapons sí, pero su zip
no trae archivo de licencia (solo la línea de la página, ver su `LICENCIA.txt`), así que la licencia no se comprueba en
su archivo. Formas genéricas (redonda, de cometa, rectangular), sin copiar el diseño de ningún juego.

## 3. Archivos

- Generador: `assets_3d_codex/claude_escudos/generar_escudos.py` (reutiliza `write_glb`, `card` y `lathe` de
  `claude_objetos/generar_objetos.py`) → `godot/packs/claude_escudos/` (`pack.json` y 3 `.glb`).
- Registro: su fila en `assets_3d_codex/plan_assets.md`; créditos en `CREDITOS.md` y `godot/CREDITOS.txt` (iguales);
  su entrada en `CLAUDE_MAX_BYTES` de `pruebas/godot/probar_packs.gd`.
- Prueba: ampliar `pruebas/godot/probar_objetos_agarre.gd` (escudo en la mano izquierda y en la espalda, zonas, `.glb`).
- Documentos: listado, `PLAN.md`, `revision-visual.md`.
- No se tocan: núcleo, `app/`, formato de `pack.json`, presets, malla, huesos, `anclajes.py`, límites existentes.

## 4. Diseño

1. **Ejes:** agarre (asa de cuero) en el origen; la cara del escudo mira a +Z (delante) y su placa queda delante del
   asa (de z ≈ 0,03 a 0,10). En la espalda, el escudo se gira con «Colocar» (giro 180° en Y) para que mire hacia atrás.
2. **Placa:** contorno convexo en XY, abombado hacia +Z, con grosor; caras planas (estilo low poly).
3. **Piezas cerradas, una por zona:** placa (madera), ribete del borde y umbo (metal), asa con dos soportes (cuero).
4. **Zonas en `COLOR_0`:** (0,0,0) madera, r = 1 metal, g = 1 cuero (como el bastón).
5. **Medidas (con el ribete):** rodela de 62 cm; cometa de 52 × 98 cm (punta abajo); rectangular de 52 × 82 cm con esquinas redondeadas.

## 5. Prueba (ampliar `probar_objetos_agarre.gd`)

- La rodela se pone colgada de `socket_hand_l`, con `COLOR_0` 0, 1 y 2 y sus 3 zonas de `pack.json`.
- «Colocar» la lleva a `socket_back` y sigue al hueso.
- En el `.glb`, una superficie por zona (`escudo_redondo_m0_zona0/1/2`).
- Control negativo: generar un escudo sin cuero (zona g) → falla «zonas del escudo».

## 6. Riesgos

- Con la pose de reposo, el escudo en la mano no queda «embrazado»: se ajusta con «Colocar» o en el juego (como M20a).
- En la espalda, sin girarlo, la placa entra en el cuerpo: el giro se da con «Colocar».
