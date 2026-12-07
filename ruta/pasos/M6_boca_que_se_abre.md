# M6 — Boca que se abre

> Ficha del 2026-12-07 (nivel: fuerte). Fila M6 del listado. Decidido por el responsable (2026-12-07): pesos al hueso
> `Jaw` (como VRoid), de lo normal a lo extremo; dientes y lengua, pieza aparte más adelante. Escrita tras leer
> `poner_rig.py`, `exportar_datos.build_base`, `cara_anime.py` (EyeFit, mouth_bag, head_triangles),
> `probar_boca.py`, `rom.gd`/`rom.json`/`probar_rom.gd` y los lectores de pesos de `Head` (abajo).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que girar `Jaw` abra la boca: baja la barbilla, el labio inferior y la mitad baja de la bolsa; el labio
superior y el cráneo no se mueven.
**Hecho cuando:**
1. `Jaw` tiene pesos en `cuerpo.glb` (máx. 4 influencias, suman 1) y gira desde la articulación de la mandíbula.
2. Con la cara anime y con cuerpos de edad, altura y peso distintos, de 0° a `JAW_MAX` grados: 0 cruces nuevos en la
   cabeza, labio superior quieto (< 1 mm), cráneo quieto (0 mm), y la boca se abre.
3. Todo lo que leía «peso de `Head`» para saber qué es cabeza (normales de estilo, casquete, colisiones del pelo,
   medidas, zona al pinchar) cuenta también `Jaw`: el personaje en reposo se ve y se mide igual que antes.
4. El rango de movimiento del editor incluye «Mandíbula: abrir» (así se prueba a mano).

## 2. Medido antes de diseñar (neutro, Blender)

- `Jaw` está hoy en `joint-jaw` = **la punta de la barbilla** (0; −0,132; 1,461 m): girar ahí no abre la boca.
- `joint-mouth` (0; −0,057; 1,521 m) es donde MakeHuman pone su hueso `jaw` (rig `default`): la articulación. La
  dirección de la cola de hoy (−0,8; −0,6) ya es la de `joint-mouth` → barbilla (−0,78; −0,62).
- Pesos de mandíbula del rig `default` de MakeHuman (`weights.default.json`, **CC0**): `jaw` y sus hijos (labio
  inferior `oris01`, `oris07.*`, `special04`, lengua) tocan 1032 vértices de piel.

## 3. Archivos

- Tocados: `blender/poner_rig.py` (pivote y pesos), `blender/cara_anime.py` (`head_triangles` y la caja de
  `_style_normals` de `ojos.json`, con `Jaw`),
  `blender/generar_zonas_piel.py` y `blender/exportar_overscore.py` (cabeza = `Head` + `Jaw`, por si se relanzan),
  `godot/addons/creador/style_normals.gd`, `body_derived.gd`, `hair_physics.gd`, `godot/app/measures.gd`,
  `godot/app/zone_ray.gd` (cabeza = `Head` + `Jaw`), `godot/datos/animaciones/rom.json` (movimiento nuevo).
- Regenerados: `godot/datos/humana/` con `exportar_datos.py` (`cuerpo.glb`, `articulaciones.json`, manifiesto).
- Prueba nueva: `pruebas/fase_3/probar_mandibula.py`.
- Documentos: listado, `PLAN.md`, `revision-visual.md`, `ruta/DECISIONES.md`, `CREDITOS.md`, `godot/datos/FORMATO.md`.
- No se tocan: los demás huesos (número, nombres, sitio), presets, shaders, interfaz (salvo la etiqueta de zona),
  `CLAUDE.md` (el texto nuevo se propone).

## 4. Diseño

1. `FACE_JOINTS["Jaw"]` pasa de `joint-jaw` a `joint-mouth`; misma dirección y largo de cola. Motivo: es el pivote
   de MakeHuman y el cubo sigue a los targets, así `articulaciones.json` lo mide igual que antes.
2. `add_jaw_weights(basemesh)`, **después** de quitar cruzados y limitar a 4 (sobre pesos ya limpios; luego se
   vuelve a limitar): `w` = suma de pesos de `jaw` y sus descendientes del rig `default` (recortada a 1), leída una
   vez de MPFB (`jaw_source`); 0 donde no hay `head`. En la piel por debajo de la barbilla (cubo `joint-jaw`), `w` se
   alisa con la media de sus vecinos 30 veces (`JAW_SMOOTH_STEPS`); el resto queda fijo. Por vértice,
   `Jaw = w · head` y `head = head − Jaw` (si queda 0, se quita del grupo). Si el vértice ya tiene 4 huesos y `Jaw`
   sería el menor, no se toca. Motivo: solo se reparte lo que era de la cabeza; el cuello y el resto no cambian.
   Medido: sin alisar, la papada se cruza a 30° (y a 20° con 90 años); reescalar o redondear a 1 el núcleo, peor.
3. Lectores de «cabeza»: `Head` + `Jaw` (suma de pesos o hueso dominante). Con eso, en reposo todo sale igual.
4. `rom.json`: `{"id": "mandibula", "nombre": "Mandíbula: abrir", "hueso": "Jaw", "lados": 1, "eje": [1, 0, 0],
   "desde": 0, "hasta": JAW_MAX}` (+X del personaje: la barbilla baja).

## 5. Prueba (`probar_mandibula.py`, Blender)

- Pesos: `Jaw` con pesos; máx. 4 y suman 1; `Head` de antes = `Head` + `Jaw` de ahora salvo los recortados (MEDIDA).
- Labios (borde de la bolsa en la línea media): `Jaw` ≈ 0 arriba y ≈ 1 abajo.
- Giro con skinning lineal en numpy (pesos del neutro, como Godot) a 10°, 20°, 25° y `JAW_MAX` (30°): 0 cruces
  nuevos (los triángulos que ya cruzaban en reposo no cuentan) con la cara anime y 5 cuerpos (60 años, fuerte, baja,
  alto, delgada; no hay niños en Blender: la edad baja es Altura en Godot); con cada forma de cara, hasta
  `SHAPES_MAX` (20°). Labio de arriba < 1 mm, cráneo (2 cm sobre los ojos) 0 mm, labio de abajo ≥ ×0,8 de la
  mandíbula rígida, labios separados ≥ 30 mm a 30°. Cuerpos + cara anime: cruces solo MEDIDA (su bolsa ya cruza
  el labio en reposo: es de `cara_anime`, no de M6).
- Datos: `cuerpo.glb` lleva pesos de `Jaw` y `articulaciones.json` lo pone en `joint-mouth`.
- Control negativo: sin restar de `head`, pivote en `joint-jaw` o `JAW_SMOOTH_STEPS = 0` → FALLO.
- Además: `probar_rom.gd` (el movimiento nuevo), `probar_rig_y_prenda.py`, `probar_boca.py`, `probar_comprobaciones.gd`
  y las de normales/casquete/pelo que toquen.

## 6. Trampas

- `head_triangles` y los lectores de `Head` dejaban fuera la barbilla en cuanto pesa a `Jaw`: la bolsa de la boca, las
  normales de cara y el casquete cambiarían sin avisar.
- `ojos.json` usa la caja de la cabeza (peso de `Head` > 0,5) para las tiras del ojo: sin `Jaw` cambia (medido: 7470
  valores distintos al regenerar); con `Jaw`, debe salir idéntico.
- `probar_rig_y_prenda.py` exige «`Jaw` sin pesos» (paso 9.3): fallará; no se cambia el límite, se informa.
- `probar_forma_ojo.py` guarda sha256 fijos de `cuerpo.glb` y `articulaciones.json`: fallará al regenerar.
- `exportar_datos.py` tarda unos 13 min: lanzarlo con `timeout 1800`.
- `limit_weights` cuenta un peso 0 como hueso: al dejar `head` a 0, quitar el vértice del grupo.

## 7. Juicio visual

En el editor, animación «Rango de movimiento»: la boca abre y cierra con «Mandíbula: abrir». Exportar el `.glb` y
girar `Jaw` en Blender. Lo juzga el responsable.

## 8. Si te atascas

Si los pesos de MakeHuman cruzan la bolsa con la cuenca del cuello a mucho ángulo, bajar `JAW_MAX` al mayor ángulo
sin cruces (se mide) antes que inventar pesos.
