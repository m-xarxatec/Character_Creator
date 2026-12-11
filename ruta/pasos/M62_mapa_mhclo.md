# M62 — Pelo y ropa de MakeHuman y OverScore con mapa

> Ficha del 2026-12-11 (nivel: fuerte). **Parada antes de empezar:** el `.mhclo` no cabe en el `.mapa` versión 1
> (§3). Falta la decisión del responsable (§5). Sin código ni packs tocados.

## 1. Objetivo y «Hecho cuando»

Que las 35 piezas de `godot/packs/makehuman/` (43 MB) y las 6 de `godot/packs/overscore/` (1,8 MB) traigan un `.mapa`
(ficha `mp_mapa_cuerpo.md` §5.1) en vez de sus formas, con `comparar_mapa.gd` en `RESULTADO: TODO BIEN`.

## 2. Qué existe (revisado antes de tocar nada)

- Ninguna pieza de `makehuman` ni de `overscore` tiene `.mapa`; sí 45 de los 63 packs `claude_*` (MP.3).
- `blender/exportar_mhclo.py` hace las formas reencajando el asset con MPFB (`fit_clothes_to_human`) sobre neutro +
  forma, y **rehace `pack.json` entero**: hoy el pack lleva campos añadidos después (`nombre`, `cubre`,
  `largos`, `oculta`, `anclaje`, `fisica`) que se perderían.
- `blender/exportar_overscore.py` no usa `.mhclo`: registra el cuerpo de OverScore y saca pesos y formas de la piel
  (como los generadores `claude_*`).
- Fuentes: 14 `.mhclo` en los datos de MPFB (`~/.config/blender/5.2/extensions/.user/blender_org/mpfb/data/`); las
  otras 21 (`cortu_*`, `culturalibre_*`, `faydaen_*`, `toigo_*`, `elvs_*`, `joepal_*`, `namuhekam_*`) **solo están en
  la papelera** (`~/.local/share/Trash/files/juego_demo/recursos_externos/MH01_*`, `MH02_*`).
- Licencias: ya comprobadas en RE.1a/RE.1c (CC0 en cada `.mhclo` y en el `.blend` de OverScore) y en `CREDITOS.md`.

## 3. Por qué el `.mhclo` no cabe en el `.mapa` v1 (medido con 5 assets)

Fórmula de MPFB: `v = Σ w_j·H[ref_j] + offset ⊙ escala`, con `escala` por eje sacada de 2 vértices del cuerpo.

| Asset | Refs a helpers | Pesos < 0 | Offset medio / máx. |
| --- | --- | --- | --- |
| short02 | 0 % | 153 | 7,1 / 22,8 mm |
| toigo_blunt_bob | 0 % | 432 | 16,9 / 55,4 mm |
| long01 | 100 % | 978 | 12,8 / 54,5 mm |
| female_casualsuit01 | 100 % | 18 | 3,7 / 22,9 mm |
| toigo_camisole_top | 100 % | 278 | 10,3 / 48,9 mm |

1. **Pesos negativos:** el v1 exige pesos ≥ 0 (`BodyFit.check` rechaza la pieza).
2. **Helpers:** la ropa y el pelo largo cuelgan de vértices de ayuda (tights, hair) que no están en `cuerpo.glb`.
3. **Offset con escala por eje:** el v1 usa un peso por ancla igual en los 3 ejes; el término `offset ⊙ escala` no se
   puede escribir así. El error que daría no está medido.

## 4. Opciones

- **A. Mapa ajustado (sin cambiar el formato, recomendada).** Para cada vértice, de 4 a 8 anclas de la piel cercanas y
  pesos ≥ 0 por mínimos cuadrados frente a las formas que ya trae su `.glb` (sin `.mhclo`). Las formas que queden a
  más de 0,1 mm, como propias (§5.3 de MP). Sirve igual para OverScore. Riesgo: muchas propias = poco ahorro.
- **B. `.mapa` versión 2.** Pesos con signo, `offset` y 6 índices de escala, y helpers horneados a la piel. Cambia el
  formato y `BodyFit`; sigue sin ser exacto en los helpers.
- **C. No hacerla:** M76 ya prevé quitar estos packs.

## 5. Decisión para el responsable

- P1: ¿A, B o C?
- P2: con A o B, ¿se admite un error mayor de 0,1 mm (que hoy dice `comparar_mapa`) para estas piezas?
- P3: ¿se recuperan de la papelera las 21 fuentes a `recursos_externos/` (no van a git)? Si se vacía, no se podrán
  rehacer esas piezas.

Con la decisión se parte en M62a (medir con 1 pelo y 1 prenda, sin tocar packs), M62b (el pack `makehuman`, sin
perder los campos de `pack.json`) y M62c (`overscore`).
