# M17 — Assets con deslizadores

> Ficha del 2026-12-08 (nivel: medio). Fila M17 del listado. Escrita tras leer `app/pieces_panel.gd` («Largo ▸» de M15,
> «Colocar» de 13.1b), `app/body_view.gd` (`set_piece`, `lengths_of`, `set_piece_length`, `_set_accessory`),
> `app/project_io.gd` («parametros»), `pack_library.gd` (`TYPES`, `SLOTS`) y los `pack.json` de los accesorios.
> **Propuesta aprobada por el usuario el 2026-12-08 (D76).** Hecho: ver §6.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** deslizadores de tamaño y posición para alas, colas, tentáculos y cola de tiburón, por categoría: un asset
nuevo de esa categoría (alas de ángel, garras…) los tiene sin tocar código.
**Hecho cuando:**
1. Una pieza puesta de una categoría con ajustes tiene en Accesorios «Ajustar ▸» con Tamaño, Altura y Delante / detrás
   (la separación de las alas se dejó fuera: partiría la malla por el centro de la espalda).
2. Mover un deslizador cambia el tamaño o el sitio de la pieza, que sigue al cuerpo y se anima igual.
3. Cada cambio entra en Deshacer (M16); se guarda en el `.gmolde` y vuelve al abrir; el `.glb` lleva la pieza igual.
4. Ningún id de asset en el código; proyectos viejos abren igual (sin ajuste).

## 2. Qué falta (motivo de la parada)

- Las 4 piezas son `"tipo": "accesorio"`, `"ranura": "accesorio"`, `"sigue_al_cuerpo": true`, igual que gorras,
  máscaras, orejas, armaduras o faldas. **No hay ningún dato que diga «esto es un ala o una cola».**
- «Colocar» (13.1b) solo sirve a los accesorios rígidos (`accessories`); estas piezas tienen pesos (`pieces`).
- Sin un dato nuevo, la única salida genérica sería dar deslizadores a **todos** los accesorios con pesos (también a
  gorras y máscaras, que se saldrían de la cabeza) o adivinar por la forma (frágil). Ninguna se aplica sin aprobar.

## 3. Propuesta de formato (sin aplicar)

1. **`pack.json`**, en la ficha de la pieza: clave opcional `"categoria": "alas"` (texto). Un programa viejo la ignora;
   `PackLibrary` la valida (texto o nada). Se pone en los 4 `pack.json` y en sus generadores (para no perderla).
2. **Núcleo, archivo de datos** `godot/addons/creador/categorias.json` (como `materiales.json`): qué ajustes da cada
   categoría y sus límites, p. ej. `{"alas": {"tamano": [0.5, 1.6], "posicion": 0.15, "separacion": 0.1},
   "cola": {...}, "tentaculos": {...}}`. Una categoría nueva (garras) = una línea aquí, sin código.
   Alternativa más simple: sin archivo, todas las categorías dan Tamaño y Posición con los mismos límites.
3. **Proyecto:** el ajuste va en `"parametros": {"ajuste": {"tamano": 1.2, "alto": 0.03, ...}}` (objeto libre que ya
   existe, como los largos de M15): sin versión nueva. Solo si algo no está en su valor neutro.
4. Las 4 piezas: `alas_demonio` → alas, `colas_kitsune` y `cola_tiburon` → cola, `tentaculos_espalda` → tentaculos.

## 4. Diseño (si se aprueba)

1. **Cómo se ajusta:** se transforman los vértices de la malla entera guardada (como `entera` en M15) alrededor de su
   punto de unión (la raíz: el vértice medio de los que más pesan en su hueso principal); posiciones, normales y formas
   escaladas. Así sale igual en el editor y en el `.glb` sin tocar el exportador.
2. **Núcleo nuevo** `godot/addons/creador/piece_adjust.gd`: leer los ajustes de una categoría y transformar la malla.
3. **Tocados:** `pack_library.gd` (validar `categoria`), `app/body_view.gd` (`adjust_of`, `set_piece_adjust`),
   `app/project_io.gd` (guardar/abrir/Deshacer `parametros.ajuste`), `app/pieces_panel.gd` («Ajustar ▸», como «Largo ▸»).
4. **Prueba** `pruebas/godot/probar_ajuste_piezas.gd`: una pieza de cada categoría tiene sus deslizadores; el tamaño y
   la raíz cambian lo pedido; Deshacer, guardar → abrir; `.glb`; una pieza sin categoría no tiene ninguno.
   Control negativo: no guardar el ajuste → falla «guardar → abrir».
5. **No se tocan:** malla base, huesos, presets, exportador, `GarmentLength`, «Colocar».

## 6. Hecho y medido

- Además de §4.3: `export_presets.cfg` (`categorias.json` dentro del `.pck`), `herramientas/categorias_piezas.py` y el
  gancho en `zonas_pack.ficha` (como F68), `ruta/DECISIONES.md` (D76). `categorias.json` se lee con `preload` (JSON).
- Raíz (m): alas (0; 1,212; −0,072), nueve colas (−0,009; 0,909; −0,053), tiburón (0; 0,891; −0,067), tentáculos
  (0,003; 1,100; −0,030). Error de vértices y formas frente a lo pedido ≤ 0,0000001 m.
- `.glb`: ancho de las alas 0,687 → 0,962 m con tamaño 1,4 (×1,400).
- Límites (aprobados por el usuario el 2026-12-08): tamaño 0,5–1,6; altura ±0,15 m; delante/detrás ±0,10 m.
- Control negativo: sin `shift` en `apply` → «mueve lo pedido» (4 fallos); sin `params["ajuste"]` → «guardar → abrir».

## 5. Riesgos

- Con mucho tamaño, la raíz se mete en el cuerpo o se separa: los límites se miden con las 4 piezas.
- Los pesos no cambian: un ala muy grande dobla con los mismos huesos (puede verse rara al animar).
- Una pieza con «largos» y «categoria» a la vez: cada ajuste parte de su propia malla entera (hoy ninguna lleva las dos).
