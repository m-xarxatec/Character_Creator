class_name PieceAdjust
extends RefCounted
## M17 (ruta/pasos/M17_assets_deslizadores.md): tamaño y posición de una pieza que sigue al cuerpo, por su categoría.
## Sin interfaz. La pieza declara en pack.json «categoria» (p. ej. "alas"); categorias.json, junto a este script, dice
## qué ajustes da cada categoría y sus límites. Una pieza nueva de una categoría que ya existe los tiene sin tocar código.
## Ajustes (NEUTRAL: sin cambio): tamano (veces el de serie, desde la raíz), alto y adelante (metros; +Z es delante) y
## largo (M33: veces el de serie; estira solo a lo largo del eje de la pieza, de la raíz a la media de sus vértices:
## cuernos, púas, placas y cristales que salen de un punto; la raíz no se mueve).
## La malla se transforma en sus vértices (el .glb sale igual): posiciones movidas y cada forma con el mismo desplazamiento
## que antes (sigue al cuerpo igual). Escala uniforme: normales y tangentes no cambian. Pesos, UV y colores, tampoco.
## Uso:
##   var sliders := PieceAdjust.sliders_of(card)          # {"tamano": [0.5, 1.6], …} o {} si no tiene
##   var root := PieceAdjust.root_of(whole_mesh, piece.skin)
##   piece.mesh = PieceAdjust.apply(whole_mesh, root, {"tamano": 1.3, "alto": 0.02})  # la misma malla si todo es neutro

const NEUTRAL := {"tamano": 1.0, "alto": 0.0, "adelante": 0.0, "largo": 1.0}
const DATA := preload("categorias.json")  # JSON (recurso): tiene que existir y valer
const ROOT_BAND := 0.02  # metros: la raíz es la media de los vértices hasta esto más lejos que el más cercano al hueso

static var _categories: Variant = null  # categorias.json leído (una vez)


## {ajuste: [min, max]} de la categoría de la ficha (solo ajustes conocidos y límites que contienen el neutro).
static func sliders_of(card: Dictionary) -> Dictionary:
	var found := {}
	var category: Variant = categories().get(card.get("categoria", ""), {})
	if typeof(category) != TYPE_DICTIONARY:
		return found
	for name: Variant in category:
		var limits: Variant = category[name]
		if NEUTRAL.has(name) and limits is Array and limits.size() == 2 and (limits[0] is float or limits[0] is int) \
				and (limits[1] is float or limits[1] is int) and limits[0] <= NEUTRAL[name] and NEUTRAL[name] <= limits[1]:
			found[name] = [float(limits[0]), float(limits[1])]
	return found


## Las categorías de categorias.json ({} si su formato no es el suyo).
static func categories() -> Dictionary:
	if _categories == null:
		var data: Variant = (DATA as JSON).data
		_categories = data.get("categorias", {}) if data is Dictionary and data.get("formato") == "gamemolde-categorias" else {}
	return _categories


## La raíz de la pieza (donde se une al cuerpo): media de sus vértices más cercanos al origen de su hueso principal
## (el que más peso suma), con el hueso tomado de la bind pose de skin.
static func root_of(mesh: ArrayMesh, skin: Skin) -> Vector3:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var totals := {}
	for i in bones.size():
		totals[bones[i]] = totals.get(bones[i], 0.0) + weights[i]
	var main: int = totals.keys().reduce(func(a: int, b: int) -> int: return a if totals[a] >= totals[b] else b)
	var joint := skin.get_bind_pose(main).affine_inverse().origin
	var nearest := INF
	for p in points:
		nearest = minf(nearest, p.distance_to(joint))
	var sum := Vector3.ZERO
	var count := 0
	for p in points:
		if p.distance_to(joint) <= nearest + ROOT_BAND:
			sum += p
			count += 1
	return sum / count


## M33: el eje de la pieza, de su raíz a la media de sus vértices (hacia arriba si coinciden).
static func axis_of(points: PackedVector3Array, root: Vector3) -> Vector3:
	var sum := Vector3.ZERO
	for p in points:
		sum += p
	var axis := sum / maxf(points.size(), 1) - root
	return axis.normalized() if axis.length() > 0.0001 else Vector3.UP


## La malla con los ajustes (los que faltan, neutros; cada uno dentro de lo que admite: llámalo con valores ya
## limitados). Si todos son neutros, la misma malla.
static func apply(mesh: ArrayMesh, root: Vector3, values: Dictionary) -> ArrayMesh:
	var scale: float = values.get("tamano", 1.0)
	var shift := Vector3(0.0, values.get("alto", 0.0), values.get("adelante", 0.0))
	var stretch: float = values.get("largo", 1.0)
	if scale == 1.0 and shift == Vector3.ZERO and stretch == 1.0:
		return mesh
	var arrays := mesh.surface_get_arrays(0)
	var before: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var axis := axis_of(before, root)
	var after := PackedVector3Array()
	after.resize(before.size())
	for i in before.size():
		var offset := before[i] - root
		after[i] = root + (offset + axis * (offset.dot(axis) * (stretch - 1.0))) * scale + shift
	arrays[Mesh.ARRAY_VERTEX] = after
	if stretch != 1.0 and arrays[Mesh.ARRAY_NORMAL] != null:  # estirar no es escala uniforme: n' ∝ n + (1/largo − 1)(n·eje)eje
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in normals.size():
			normals[i] = (normals[i] + axis * (normals[i].dot(axis) * (1.0 / stretch - 1.0))).normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
	var shapes := []
	for shape: Array in mesh.surface_get_blend_shape_arrays(0):  # absolutas (NORMALIZED, como en BodyFit): mismo desplazamiento
		var moved: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
		for i in moved.size():
			moved[i] += after[i] - before[i]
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
	return out
