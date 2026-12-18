class_name PieceContain
extends RefCounted
## D7 (ficha `ruta/pasos/D7_pelo_piezas_cruzan.md`): una pieza «contenedor» mete dentro de ella las piezas de otras
## ranuras: el pelo bajo la gorra, el sombrero o una correa; la pernera dentro de la bota. pack.json del contenedor:
##   "contiene": {"ranuras": ["pelo"], "centro": "Head"}        # rayos desde el centro de la cabeza (gorras, correas)
##   "contiene": {"ranuras": ["ropa_piernas"], "eje": "piernas"}  # rayos desde el eje de cada pierna (botas)
## Todo en el espacio de la malla (reposo), con las formas y la X rígida de ahora: el contenedor y lo de dentro cuelgan
## de los mismos huesos (Head, piernas), así vale en cualquier pose. La cara interior del contenedor es, por dirección
## desde el centro o el eje, el choque más cercano con su malla (rejilla de celdas). Lo de dentro que pasa de esa cara
## se comprime por capas: su radio entre la capa más honda y la más alta de la celda va a [honda, interior − MARGIN].
## Donde el contenedor no tapa no cambia nada, y en una franja junto a su borde se mezcla (sin escalón).
## El resultado es un desplazamiento por vértice que se suma a la base y a cada forma (como PieceAdjust): exacto con
## las formas de ahora, aproximado si cambian (se vuelve a calcular al soltar el deslizador).
## Uso:
##   var spec := PieceContain.spec_of(card)                                        # {} si no contiene nada
##   var mesh := PieceContain.apply(original, inner_instance, [[holder_instance, spec], …])   # malla nueva u original

const MeshBaker := preload("mesh_baker.gd")
const RigidShapes := preload("rigid_shapes.gd")

const MARGIN := 0.001  # metros: lo de dentro queda a esto bajo la cara interior
const ROOM := 0.003  # metros: hueco mínimo para las capas si la más honda ya pasa de la cara interior
const PIERCE := 0.01  # metros: hasta esto por fuera de la cara interior, lo de dentro atraviesa la pieza
const WELD := 10000.0  # 1 / metros: vértices a menos de 0,1 mm son el mismo (costuras de UV)
const BAND := 3  # celdas de mezcla junto al borde del contenedor (~2 cm a 10 cm del centro)
const AZ := 96  # celdas alrededor (3,75°)
const EL := 48  # celdas de abajo arriba (modo centro: de −90° a 90°)
const ROWS := 40  # celdas a lo largo del eje (modo eje)
const HEAD_CENTER := Vector3(0.0, 0.040, 0.012)  # metros: del hueso Head al centro de la cabeza (medido, cuerpo neutro)
const LEG_BONES := [["LeftLowerLeg", "LeftFoot"], ["RightLowerLeg", "RightFoot"]]
const LEG_BELOW := 0.12  # metros: el eje de la pierna sigue esto bajo el tobillo (la bota entera)


## {"ranuras": [...], "centro": hueso} o {"ranuras": [...], "eje": "piernas"} si la ficha lo trae bien; si no, {}.
static func spec_of(card: Dictionary) -> Dictionary:
	var spec: Variant = card.get("contiene")
	return spec if check(spec) == "" and spec != null else {}


## "" si «contiene» falta o está bien escrito; si no, el problema.
static func check(spec: Variant) -> String:
	if spec == null:
		return ""
	if typeof(spec) != TYPE_DICTIONARY or typeof(spec.get("ranuras")) != TYPE_ARRAY or spec["ranuras"].is_empty() \
			or spec["ranuras"].any(func(slot: Variant) -> bool: return typeof(slot) != TYPE_STRING):
		return "«contiene» necesita «ranuras» (lista de textos)"
	if (typeof(spec.get("centro")) == TYPE_STRING) == (spec.get("eje") == "piernas"):
		return "«contiene» necesita «centro» (un hueso) o «eje»: \"piernas\", uno de los dos"
	return ""


## Malla de lo de dentro (original: sin meter) metida en los contenedores; la original si no cambia nada.
## inner: la MeshInstance3D puesta (sus formas y su X de ahora); holders: [[MeshInstance3D, spec], …].
static func apply(original: ArrayMesh, inner: MeshInstance3D, holders: Array) -> ArrayMesh:
	var points := current_points(original, inner)
	var moved := points.duplicate()
	var links := neighbors_of(original)
	for pair: Array in holders:
		var holder: MeshInstance3D = pair[0]
		var hull := current_points(holder.mesh, holder)
		var indices: PackedInt32Array = holder.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		if pair[1].has("centro"):
			var center: Variant = _center(holder, pair[1]["centro"])
			if center != null:
				moved = squeeze(moved, links, Grid.around(hull, indices, center))
		else:
			for bones: Array in LEG_BONES:
				var axis := _axis(holder, bones)
				if not axis.is_empty():
					moved = squeeze(moved, links, Grid.along(hull, indices, axis[0], axis[1]), axis[2])
	var basis := RigidShapes.transform_of(inner).basis.inverse()
	var offsets := PackedVector3Array()
	offsets.resize(points.size())
	var any := false
	for i in points.size():
		offsets[i] = basis * (moved[i] - points[i])
		any = any or offsets[i].length_squared() > 1e-12
	return _shifted(original, offsets) if any else original


## Posiciones de la malla con las formas de inst (pesos de ahora) y su X rígida, en el espacio de la malla.
static func current_points(mesh: ArrayMesh, inst: MeshInstance3D) -> PackedVector3Array:
	var base: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var points := base.duplicate()
	var shapes: Array = []
	for s in mesh.get_blend_shape_count():
		var index := inst.find_blend_shape_by_name(mesh.get_blend_shape_name(s))
		var w := inst.get_blend_shape_value(index) if index >= 0 else 0.0
		if absf(w) < 1e-6:
			continue
		if shapes.is_empty():
			shapes = MeshBaker.shape_arrays(mesh)
		var shape: PackedVector3Array = shapes[s][Mesh.ARRAY_VERTEX]
		for i in points.size():
			points[i] += (shape[i] - base[i]) * w
	var x := RigidShapes.transform_of(inst)
	if x != Transform3D.IDENTITY:
		for i in points.size():
			points[i] = x * points[i]
	return points


## Vecinos de cada vértice por las aristas de los triángulos, con los vértices repetidos en la misma posición (costuras
## de UV) unidos: [inicio por vértice (tamaño n + 1), vecinos, el primer vértice en su posición]. Solo los primeros
## tienen vecinos (y son primeros).
static func neighbors_of(mesh: ArrayMesh) -> Array:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var same := PackedInt32Array()  # vértice → el primero en su posición
	same.resize(points.size())
	var seen := {}
	for i in points.size():
		same[i] = seen.get_or_add(Vector3i((points[i] * WELD).round()), i)
	var lists := []
	lists.resize(points.size())
	for i in points.size():
		lists[i] = PackedInt32Array()
	for t in range(0, indices.size(), 3):
		for k in 3:
			var a := same[indices[t + k]]
			var b := same[indices[t + (k + 1) % 3]]
			if a != b:
				lists[a].append(b)
				lists[b].append(a)
	var start := PackedInt32Array()
	var flat := PackedInt32Array()
	for i in points.size():
		start.append(flat.size())
		flat.append_array(lists[i])
	start.append(flat.size())
	return [start, flat, same]


## Mete points en la cara interior de grid (rejilla de Grid). links: neighbors_of. side: solo los puntos de ese lado
## en X (piernas; 0: todos). Modo centro: solo lo que está dentro o atraviesa la pieza (hasta PIERCE más allá de la
## cara interior) y lo unido a eso por la zona tapada: una coleta que sale por debajo del borde no se toca aunque su
## punta caiga en una dirección tapada. Modo eje: todo lo de la zona (la pernera ancha también entra en la bota).
static func squeeze(points: PackedVector3Array, links: Array, grid: Grid, side := 0.0) -> PackedVector3Array:
	var out := points.duplicate()
	var cells := _reached(points, links, grid, side)
	var low := PackedFloat32Array()  # capa más honda y más alta de lo de dentro, por celda
	var high := PackedFloat32Array()
	low.resize(grid.inner.size())
	high.resize(grid.inner.size())
	low.fill(INF)
	high.fill(-INF)
	for i in points.size():
		var cell := cells[i]
		if cell >= 0:
			var r := grid.radius_of(points[i])
			low[cell] = minf(low[cell], r)
			high[cell] = maxf(high[cell], r)
	low = grid.spread(low, true)
	high = grid.spread(high, false)
	for i in points.size():
		var cell := cells[i]
		if cell < 0:
			continue
		var top := grid.inner[cell] - MARGIN
		if high[cell] <= top:
			continue
		var floor_r := minf(low[cell], top - ROOM)
		var r := grid.radius_of(points[i])
		if r <= floor_r:
			continue
		var squeezed := floor_r + (r - floor_r) * (top - floor_r) / maxf(high[cell] - floor_r, 1e-6)
		out[i] = grid.with_radius(points[i], lerpf(r, minf(r, squeezed), grid.weight[cell]))
	return out


## Celda de cada punto que hay que meter (−1 si no): semillas, los de una celda con peso 1 a menos de PIERCE por
## fuera de la cara interior; desde ellas, sus vecinos (links) en celdas con peso 1, o de la franja si están a menos de
## PIERCE (una coleta larga que cuelga por la franja no se dobla hacia la cabeza).
static func _reached(points: PackedVector3Array, links: Array, grid: Grid, side: float) -> PackedInt32Array:
	var cells := PackedInt32Array()
	cells.resize(points.size())
	var reached := PackedInt32Array()
	reached.resize(points.size())
	var queue := PackedInt32Array()
	var same: PackedInt32Array = links[2]
	for i in points.size():
		cells[i] = -1
		if side * points[i].x < 0.0:
			continue
		var cell := grid.cell_of(points[i])
		if cell >= 0 and grid.weight[cell] > 0.0:
			cells[i] = cell
			if grid.weight[cell] == 1.0 and grid.radius_of(points[i]) <= grid.inner[cell] + PIERCE and reached[same[i]] == 0:
				reached[same[i]] = 1
				queue.append(same[i])
	if grid.length > 0.0:  # modo eje: todo lo de la zona
		return cells
	var start: PackedInt32Array = links[0]
	var flat: PackedInt32Array = links[1]
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		for k in range(start[i], start[i + 1]):
			var j := flat[k]
			if reached[j] == 0 and cells[j] >= 0 and (grid.weight[cells[j]] == 1.0
					or grid.radius_of(points[j]) <= grid.inner[cells[j]] + PIERCE):  # en la franja, solo junto a la pieza
				reached[j] = 1
				queue.append(j)
	for i in points.size():
		if reached[same[i]] == 0:
			cells[i] = -1
	return cells


## Centro de la cabeza (o del hueso) en el espacio de la malla del contenedor, o null si no tiene ese hueso.
static func _center(holder: MeshInstance3D, bone_name: String) -> Variant:
	var joint: Variant = _joint(holder, bone_name)
	if joint == null:
		return null
	var x := RigidShapes.transform_of(holder)
	return joint + (x.basis * HEAD_CENTER if bone_name == "Head" else Vector3.ZERO)


## [arriba, abajo, lado] del eje de una pierna (de la rodilla a bajo el tobillo); [] si falta un hueso.
static func _axis(holder: MeshInstance3D, bones: Array) -> Array:
	var knee: Variant = _joint(holder, bones[0])
	var ankle: Variant = _joint(holder, bones[1])
	if knee == null or ankle == null:
		return []
	var down: Vector3 = (ankle - knee).normalized()
	return [knee, ankle + down * LEG_BELOW, signf(knee.x)]


## Posición de reposo de ahora de un hueso, en el espacio de la malla (bind pose de la pieza, sin su X).
static func _joint(holder: MeshInstance3D, bone_name: String) -> Variant:
	var skeleton := holder.get_node_or_null(holder.skeleton) as Skeleton3D
	for i in holder.skin.get_bind_count():
		var bone := holder.skin.get_bind_bone(i)
		var name := String(holder.skin.get_bind_name(i)) if skeleton == null or bone < 0 else skeleton.get_bone_name(bone)
		if name == bone_name:
			return RigidShapes.transform_of(holder) * holder.skin.get_bind_pose(i).affine_inverse().origin
	return null


## La malla con cada vértice (base y formas) movido su desplazamiento.
static func _shifted(mesh: ArrayMesh, offsets: PackedVector3Array) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var base: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in base.size():
		base[i] += offsets[i]
	arrays[Mesh.ARRAY_VERTEX] = base
	var shapes := []
	for shape: Array in mesh.surface_get_blend_shape_arrays(0):  # absolutas (NORMALIZED): mismo desplazamiento
		var moved: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
		for i in moved.size():
			moved[i] += offsets[i]
		shape[Mesh.ARRAY_VERTEX] = moved
		shapes.append(shape)
	var out := ArrayMesh.new()
	out.blend_shape_mode = mesh.blend_shape_mode
	for s in mesh.get_blend_shape_count():
		out.add_blend_shape(mesh.get_blend_shape_name(s))
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, {},
		mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	out.surface_set_material(0, mesh.surface_get_material(0))
	out.surface_set_name(0, mesh.surface_get_name(0))
	out.resource_name = mesh.resource_name
	for meta in mesh.get_meta_list():  # p. ej. lo que guardan HairColors y PieceChains
		out.set_meta(meta, mesh.get_meta(meta))
	return out


## Rejilla de la cara interior: por celda (dirección desde el centro, o altura y ángulo alrededor del eje), el radio
## del choque más cercano con la malla del contenedor y el peso (1 donde tapa; baja a 0 en BAND celdas fuera).
class Grid:
	extends RefCounted
	var center := Vector3.ZERO
	var top := Vector3.ZERO  # modo eje: arriba y dirección hacia abajo; length 0 en modo centro
	var down := Vector3.ZERO
	var length := 0.0
	var rows := 0
	var inner := PackedFloat32Array()  # radio de la cara interior (INF: no tapa)
	var weight := PackedFloat32Array()

	## Modo centro: rayos desde center en todas las direcciones.
	static func around(points: PackedVector3Array, indices: PackedInt32Array, center: Vector3) -> Grid:
		var grid := Grid.new()
		grid.center = center
		grid.rows = EL
		grid._fill(points, indices)
		return grid

	## Modo eje: rayos perpendiculares al segmento de top a bottom (fuera del segmento no tapa).
	static func along(points: PackedVector3Array, indices: PackedInt32Array, top: Vector3, bottom: Vector3) -> Grid:
		var grid := Grid.new()
		grid.top = top
		grid.length = top.distance_to(bottom)
		grid.down = (bottom - top) / grid.length
		grid.rows = ROWS
		grid._fill(points, indices)
		return grid

	## [fila, columna] (reales) de un punto, o [] si cae fuera (modo eje: fuera del segmento).
	func coords_of(p: Vector3) -> Array:
		if length == 0.0:
			var d := p - center
			if d.length_squared() < 1e-10:
				return []
			var el := asin(clampf(d.normalized().y, -1.0, 1.0))
			return [(el / PI + 0.5) * rows - 0.5, fposmod(atan2(d.x, d.z) / TAU * AZ, AZ)]
		var h := (p - top).dot(down)
		if h < 0.0 or h > length:
			return []
		var side := _side_of(p)
		return [h / length * rows - 0.5, fposmod(atan2(side.x, side.z) / TAU * AZ, AZ)]

	func cell_of(p: Vector3) -> int:
		var rc := coords_of(p)
		if rc.is_empty():
			return -1
		return clampi(roundi(rc[0]), 0, rows - 1) * AZ + roundi(rc[1]) % AZ

	func radius_of(p: Vector3) -> float:
		return (p - center).length() if length == 0.0 else _side_of(p).length()

	func with_radius(p: Vector3, r: float) -> Vector3:
		if length == 0.0:
			return center + (p - center).normalized() * r
		var side := _side_of(p)
		return p - side + side.normalized() * r

	## Lo que el punto se aparta del eje (modo eje), en ejes propios: y = abajo, z = delante.
	func _side_of(p: Vector3) -> Vector3:
		var d := p - top
		return d - down * d.dot(down)

	func _fill(points: PackedVector3Array, indices: PackedInt32Array) -> void:
		inner.resize(rows * AZ)
		inner.fill(INF)
		for p in points:  # cada vértice en su celda (los triángulos menores que una celda)
			var cell := cell_of(p)
			if cell >= 0:
				inner[cell] = minf(inner[cell], radius_of(p))
		for t in range(0, indices.size(), 3):
			_hit(points[indices[t]], points[indices[t + 1]], points[indices[t + 2]])
		_blend()

	## Rayos de las celdas que cubre el triángulo (por su caja de filas y columnas).
	func _hit(a: Vector3, b: Vector3, c: Vector3) -> void:
		var ca := coords_of(a)
		var cb := coords_of(b)
		var cc := coords_of(c)
		if ca.is_empty() or cb.is_empty() or cc.is_empty():
			return
		var cols := [ca[1], cb[1], cc[1]]
		if cols.max() - cols.min() > AZ / 2.0:  # cruza el corte de ±180°: columnas del otro lado, +AZ
			for k in 3:
				if cols[k] < AZ / 2.0:
					cols[k] += AZ
		for row in range(maxi(ceili(minf(ca[0], minf(cb[0], cc[0]))), 0), mini(floori(maxf(ca[0], maxf(cb[0], cc[0]))), rows - 1) + 1):
			for col in range(ceili(cols.min()), floori(cols.max()) + 1):
				var r := _ray(row, col % AZ, a, b, c)
				if r < inner[row * AZ + col % AZ]:
					inner[row * AZ + col % AZ] = r

	## Distancia del centro (o eje) al triángulo por el rayo de la celda; INF si no choca.
	func _ray(row: int, col: int, a: Vector3, b: Vector3, c: Vector3) -> float:
		var az := (col + 0.0) / AZ * TAU
		var origin := center
		var dir: Vector3
		if length == 0.0:
			var el := ((row + 0.5) / rows - 0.5) * PI
			dir = Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))
		else:
			origin = top + down * ((row + 0.5) / rows * length)
			var flat := Vector3(sin(az), 0.0, cos(az))
			dir = (flat - down * flat.dot(down)).normalized()
		var hit: Variant = Geometry3D.ray_intersects_triangle(origin, dir, a, b, c)
		return INF if hit == null else origin.distance_to(hit)

	## Peso 1 donde hay cara interior; en BAND celdas alrededor, baja a 0 y toma el radio vecino más pequeño.
	func _blend() -> void:
		weight.resize(inner.size())
		for i in inner.size():
			weight[i] = 1.0 if inner[i] < INF else 0.0
		for step in range(1, BAND + 1):
			var before := inner.duplicate()
			for i in inner.size():
				if before[i] < INF:
					continue
				var best := INF
				for n in _neighbors(i):
					best = minf(best, before[n])
				if best < INF:
					inner[i] = best
					weight[i] = 1.0 - float(step) / (BAND + 1)

	## Mínimo (o máximo) de cada celda y sus 8 vecinas: la capa honda y la alta, sin saltos de una celda a otra.
	func spread(values: PackedFloat32Array, lowest: bool) -> PackedFloat32Array:
		var out := values.duplicate()
		for i in values.size():
			for n in _neighbors(i):
				out[i] = minf(out[i], values[n]) if lowest else maxf(out[i], values[n])
		return out

	func _neighbors(i: int) -> PackedInt32Array:
		var row := i / AZ
		var col := i % AZ
		var out := PackedInt32Array()
		for dr in [-1, 0, 1]:
			for dc in [-1, 0, 1]:
				if (dr != 0 or dc != 0) and row + dr >= 0 and row + dr < rows:
					out.append((row + dr) * AZ + (col + dc + AZ) % AZ)
		return out
