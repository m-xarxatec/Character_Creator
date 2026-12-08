# M15 — Largo de manga, pernera y falda

> Ficha del 2026-12-08 (nivel: fuerte). Fila M15 del listado. Escrita tras leer `garment_cut.gd` (AB.5, recorte por
> brazo/pierna/torso), `body_derived.gd` (`subset`), `body_view.gd` (`set_piece`, `_update_hide`), `skin_hide.gd`,
> `skin_cull.gd` (M14), `pack_library.gd`, `project_file.gd` / `app/project_io.gd` (bloque «piezas», `parametros`),
> `character_baker.gd` y `app/pieces_panel.gd`.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** un deslizador de largo por prenda (manga, pernera o falda), solo en las que lo declaran.
**Hecho cuando:**
1. Una prenda con `"largos"` en `pack.json` tiene en Ropa «Largo ▸» (solo puesta) con un deslizador por largo (0–1).
2. Bajar el deslizador acorta la prenda (la medida del borde baja con él) con un borde recto, sin estirar la tela; a 1
   la malla es **la misma** de hoy (el mismo objeto).
3. La piel que deja de tapar se ve: la máscara (12.1b) sigue al largo y M14 no borra piel a la vista.
4. Se guarda en el `.gmolde` y al abrir vuelve igual; proyectos viejos abren igual (largo 1).
5. El `.glb` lleva la prenda recortada igual que el editor.

## 2. Qué existe ya (reutilizar)

- `GarmentCut` (AB.5) recorta por triángulos enteros con reglas fijas en `pack.json` («corte»): borde dentado, sin
  deslizador. Se reutiliza la idea (región por hueso principal, medida a lo largo del brazo); no se toca.
- La pieza del `.gmolde` ya tiene `"parametros": {}` (objeto libre, siempre vacío hasta hoy): ahí va el largo.
  **No cambia el formato ni la versión** del proyecto; el preset no lleva piezas (los de serie no cambian).
- `pack.json` admite claves nuevas: un programa viejo ignora `"largos"` (sin versión nueva del pack).

## 3. Archivos

- Nuevo: `godot/addons/creador/garment_length.gd` (núcleo, sin interfaz).
- Tocados: `pack_library.gd` (validar `"largos"`), `app/body_view.gd` (`lengths_of`, `set_piece_length`, máscara),
  `app/project_io.gd` (guardar/abrir `parametros.largos`), `app/pieces_panel.gd` («Largo ▸»).
- Datos: `"largos"` en el `pack.json` de las prendas que lo admiten y en su generador (para que no se pierda al
  regenerar): ver §6.
- Prueba nueva: `pruebas/godot/probar_largo_prendas.gd` (escribe `pruebas/fase_3/salida/largo_prendas/`).
- Documentos: listado, `PLAN.md`, `revision-visual.md`, `ruta/DECISIONES.md` (D75).
- No se tocan: `GarmentCut`, `SkinCull`, `SkinHide`, máscaras PNG, mallas `.glb`, malla base, huesos, presets,
  formato del proyecto, shaders, `CLAUDE.md`.

## 4. Diseño (una frase cada decisión)

1. **Medida** (malla en reposo sin formas, metros): manga = a lo largo del brazo desde el hombro (UpperArm → Hand) en
   los vértices cuyo hueso principal es del brazo; pernera y falda = bajando desde la altura de las caderas en los
   demás (el mismo corte: una falda o una pernera casi vertical se cortan en horizontal). Pernera y falda no van juntas.
2. **Valor 0–1:** 1 = el largo de la prenda (su mayor medida): no se corta nada y se deja la malla original; 0 =
   `SHORTEST` (manga casquillo, pernera/falda justo bajo la entrepierna). Alargar no se puede (aún).
3. **Recorte limpio:** cada triángulo se recorta por la medida (Sutherland–Hodgman); el vértice nuevo de cada arista se
   comparte (borde cerrado, sin agujeros) e interpola posición, normal, UV, tangente, pesos (los 4 mayores, suman 1) y
   cada forma; el color por vértice (zonas) es el del lado que se queda. Los vértices sueltos se quitan (el `.glb` no
   lleva vértices de la parte cortada, y M14 no ve tela que ya no está). Sin dobladillo: la tela tiene una cara.
4. **Rápido:** los arrays se copian por tramos de vértices seguidos (`slice`), no vértice a vértice; se recorta al
   soltar el deslizador.
5. **Piel:** la máscara de la prenda se copia sin los triángulos del cuerpo con un vértice a menos de `SKIN_MARGIN` del
   corte o más allá (en sus UV, con un píxel de más); el resto de la máscara no cambia.
6. **Editor:** `body_view` guarda la malla entera de la pieza y su medida (al primer recorte) y cambia solo `mesh.mesh`
   (material, zonas y contorno se quedan); después `BodyPiece.follow` le vuelve a poner los pesos de forma.
7. **Proyecto:** `"parametros": {"largos": {"manga": 0.4}}` solo con algún largo < 1 (si no, `{}` como hoy: mismo
   texto). Un largo que la pieza no tiene o no es un número → aviso y se ignora.

## 5. Prueba (`probar_largo_prendas.gd`, sin ventana)

- Datos: las prendas de §6 declaran sus largos; `"largos"` mal escrito rechaza el pack; sin él, ningún deslizador.
- Por prenda (manga y bajo): a 1, el mismo `ArrayMesh`; a 0,75 / 0,5 / 0 la medida máxima baja y es el corte (borde
  recto, ±0,1 mm); pesos ≤ 4 que suman 1; mismas formas con los mismos nombres; sin vértices sueltos.
- Piel (`base/tights`): con manga y pernera cortas, ningún vértice del cuerpo más allá del corte queda oculto; los que
  quedan bajo la tela siguen ocultos; exportando con M14, ningún vértice borrado pasa del corte − `SKIN_MARGIN`.
- `.glb`: la prenda exportada tiene los triángulos del editor (menos que entera). Guardar → abrir conserva el largo;
  `parametros: {}` (proyecto viejo) abre con largo 1. Interfaz: «Largo ▸» solo en prendas con largos.
- Borde recto y cerrado medido a 0,5 (a 0, junto al hombro el borde sigue la región del brazo: §7).
- Control negativo: sin dividir por la suma en `_mix_weights` → «pesos»; sin borrar la máscara → «piel» y «M14»;
  `parametros: {}` al guardar → «guardar → abrir».

## 6. Medido y prendas

Cuerpo neutro: hombro → mano 0,447 m (hasta la punta de los dedos 0,616); entrepierna 0,083 m bajo las caderas.
`SHORTEST`: manga 0,06 m (casquillo), pernera/falda 0,13 m (5 cm bajo la entrepierna). `SKIN_MARGIN` 0,02 m.

| Prenda (largo → a 0,5 → a 0) | Medida (m) | Triángulos | Tiempo al soltar |
| --- | --- | --- | --- |
| `base/tights` manga | 0,481 → 0,270 → 0,060 | 5300 → 5060 → 4618 | 270–350 ms |
| `base/tights` pernera | 0,870 → 0,500 → 0,130 | 5300 → 3996 → 3242 | 260–370 ms |
| `vestido_mangas` manga | 0,576 → 0,318 → 0,060 | 58 166 → 51 374 → 39 714 | 610–870 ms |
| `vestido_mangas` falda | 0,777 → 0,453 → 0,130 | 58 166 → 50 880 → 40 729 | 700–880 ms |
| `cargo_futurista` pernera | 0,753 → 0,441 → 0,130 | 75 224 → 61 176 → 42 216 | 470–500 ms |

Piel (`base/tights`, manga y pernera a 0,3): ocultos 4459 → 2505 vértices; M14 borra 940, ninguno a la vista.

**Prendas con `"largos"`** (solo en `pack.json`; los generadores no se tocaron: si se regenera un pack, hay que
volver a ponerlo): manga — `bomber_verde`, `chaqueta_cyber`, `chaqueta_negra`, `chaqueta_tecno`, `jersey_rosa`,
`leotardo_mangas`, `sudadera_capucha`, `chaqueta_capucha`, `vestido_mangas_3`, `toigo_fisherman_sweater`;
pernera — `cargo_futurista`, `cargo_tactico`, `mallas_franja`, `mallas_tecno`, `mono_rosa`, `female_casualsuit01`,
`female_sportsuit01`, `male_casualsuit04`; manga y pernera — `tights`, `mono_largo`, `traje_futurista`,
`traje_plumas`, `male_casualsuit02`; manga y falda — `vestido_mangas`, `vestido_mangas_2`, `vestido_mangas_4`.
Sin largo (por revisar si se quiere): camisetas de manga ya corta, armaduras, `traje_eva`, `kigurumi_conejo`,
`bodysuit_dorado`, `top_arnes`, `top_neos`, `vestido_qipao` y faldas cortas.

## 7. Riesgos

- El corte es por hueso principal: en el hombro y la axila, con largos muy cortos, el borde puede salir algo torcido.
- La tela de una cara: por dentro del borde se ve el brazo o la pierna (como en las prendas de hoy).
- Un peinado o prenda de terceros sin `"largos"` no tiene deslizador (es lo previsto).
- Recortar el vestido tarda ~0,9 s al soltar el deslizador (204 formas). Aún no entra en Deshacer (M16).
