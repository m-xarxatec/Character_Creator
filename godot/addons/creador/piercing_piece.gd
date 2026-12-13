extends RefCounted
## Paso PO.4a (ruta/pasos/PO4_piercings.md): la lista de piercings de un personaje (lo que guarda el preset) y sus
## mallas con piel: cada piercing, una MeshInstance3D colgada del esqueleto del cuerpo, con una copia de su Skin, los
## pesos de su punto (PiercingPoints.skin_weights) en todos los vértices y las expresiones que mueven el punto como
## formas (traslación pura). Sigue a poses, formas y expresiones; al exportar sale como una pieza normal.
## Material: el de pieza con una sola zona, «metal» de materiales.json con el color elegido (sale metálico en el .glb).
## Un piercing: {"tipo", "punto", "tamano" (diámetro del aro o de la bolita, o largo de la barra; metros), "grosor"
## (del hilo), "color" [r, g, b], "giro" (grados alrededor de la normal), "espejo" (otra copia en el punto del otro lado,
## con el giro al revés)}. La bolita se apoya en la piel: no usa el giro del punto.
## Uso:
##   var list := PiercingPiece.clean(lista_leida)     # tolerante; tipo o punto desconocidos se conservan
##   var meshes := PiercingPiece.build_all(list, species.mesh, species.skeleton, points, soft)   # ya colgadas
##   PiercingPiece.place_all(meshes, species.mesh)     # tras cambiar las formas: se recolocan (luego BodyPiece.follow)

const PiercingPoints := preload("piercing_points.gd")
const PiercingGenerator := preload("piercing_generator.gd")
const BodyMaterial := preload("body_material.gd")
const PieceShader := preload("piece_shader.gd")
const MaterialLibrary := preload("material_library.gd")
const MeshBaker := preload("mesh_baker.gd")

const MAX_PIERCINGS := 12  # PROVISIONAL (ficha PO4 §1)
const DECIMALS := 0.0001
const METAL := "metal"  # material de materiales.json
const DEFAULT := {"tipo": "aro", "punto": "lobulo_l", "tamano": 0.012, "grosor": 0.0012, "color": [0.75, 0.76, 0.78],
	"giro": 0.0, "espejo": false}
const RANGES := {"tamano": [0.003, 0.03], "grosor": [0.0005, 0.004], "giro": [-180.0, 180.0]}  # PROVISIONAL (§5.5)

static var _metal: Dictionary


## Lista tolerante, como la guarda el preset: cada piercing completo (lo que falta o no vale, de serie; números
## recortados a 4 decimales); lo que no es un objeto se salta y lo que pase de MAX_PIERCINGS, fuera. Tipo y punto
## desconocidos se conservan (no se pintan: build_all avisa).
static func clean(list: Variant) -> Array:
	var out := []
	if not list is Array:
		return out
	for entry: Variant in list:
		if not entry is Dictionary or out.size() >= MAX_PIERCINGS:
			continue
		var one := {}
		for key: String in DEFAULT:
			var value: Variant = entry.get(key)
			if RANGES.has(key):  # también los de serie, redondeados: guardar y abrir da los mismos números
				one[key] = snappedf(clampf(value if _is_number(value) else DEFAULT[key], RANGES[key][0], RANGES[key][1]), DECIMALS)
			elif key == "color":
				one[key] = _color(value)
			else:
				one[key] = value if typeof(value) == typeof(DEFAULT[key]) else DEFAULT[key]
		out.append(one)
	return out


## Las mallas de la lista (con espejo, dos), colgadas de skeleton y con la Skin del cuerpo; las de tipo o punto
## desconocidos se saltan con aviso. points: PiercingPoints.read de la especie. soft: estilo anime.
static func build_all(list: Array, body: MeshInstance3D, skeleton: Skeleton3D, points: Array, soft: bool) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n in list.size():
		var one: Dictionary = list[n]
		var point := PiercingPoints.find(points, one["punto"])
		if point.is_empty() or not one["tipo"] in PiercingGenerator.TYPES:
			push_warning("piercing %d: tipo «%s» o punto «%s» desconocido; no se pinta" % [n + 1, one["tipo"], one["punto"]])
			continue
		out.append(_instance(one, point, "piercing_%d_%s" % [n + 1, one["tipo"]], 1.0, body, skeleton, soft))
		var mirror := PiercingPoints.find(points, point["espejo"])
		if one["espejo"] and not mirror.is_empty():
			out.append(_instance(one, mirror, "piercing_%d_%s_espejo" % [n + 1, one["tipo"]], -1.0, body, skeleton, soft))
	place_all(out, body)
	return out


static func _instance(one: Dictionary, point: Dictionary, name: String, turn_sign: float, body: MeshInstance3D,
		skeleton: Skeleton3D, soft: bool) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = name
	instance.skin = body.skin.duplicate()  # mismos binds y en el mismo orden: los índices de hueso valen
	instance.set_meta("piercing", one)
	instance.set_meta("point", point)
	instance.set_meta("turn_sign", turn_sign)
	skeleton.add_child(instance)
	instance.skeleton = NodePath("..")
	_paint(instance, one, soft)
	return instance


## El material de pieza con la zona 0 de metal y el color elegido (has_zones: así el .glb la saca metálica).
static func _paint(instance: MeshInstance3D, one: Dictionary, soft: bool) -> void:
	var material := BodyMaterial.apply(instance, true, soft)
	var color := Color(one["color"][0], one["color"][1], one["color"][2])
	BodyMaterial.set_color(instance, "skin_color", color)
	BodyMaterial.set_color(instance, "garment_color", color)
	material.set_shader_parameter("has_zones", true)
	PieceShader.set_mesh_zone(instance, 0, color, MaterialLibrary.to_shader(_metal_values()))


static func _metal_values() -> Dictionary:
	if _metal.is_empty():
		var library := MaterialLibrary.new()
		library.load_all()
		_metal = library.values(METAL)
	return _metal


## Rehace la malla de cada piercing sobre el cuerpo de ahora (formas sin expresiones, en reposo). Después hace falta
## BodyPiece.follow para los pesos de las expresiones (la malla nueva sale con ellos a 0).
static func place_all(meshes: Array, body: MeshInstance3D) -> void:
	if meshes.is_empty():
		return
	var arrays := body.mesh.surface_get_arrays(0)
	for instance: MeshInstance3D in meshes:
		instance.mesh = _mesh(instance, body, arrays)


## La malla del piercing en el espacio del cuerpo: la del generador en el marco del punto, con pesos, color de zona 0
## (negro: la zona del material) y las formas de expresión (todos los vértices se mueven lo que se mueve el punto).
static func _mesh(instance: MeshInstance3D, body: MeshInstance3D, body_arrays: Array) -> ArrayMesh:
	var one: Dictionary = instance.get_meta("piercing")
	var point: Dictionary = instance.get_meta("point")
	var base: PackedVector3Array = body_arrays[Mesh.ARRAY_VERTEX]
	var frame := PiercingPoints.frame(point, PiercingPoints.shaped(body, base, point["vertices"]), body_arrays[Mesh.ARRAY_NORMAL])
	instance.set_meta("anchor", frame.origin)
	var place := Transform3D(frame.basis * _turn(one, point, instance.get_meta("turn_sign")), frame.origin)
	var arrays := PiercingGenerator.build(one["tipo"], one["tamano"], one["grosor"]).surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var per := (body_arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size() / base.size()
	var skin := PiercingPoints.skin_weights(point, body_arrays[Mesh.ARRAY_BONES], body_arrays[Mesh.ARRAY_WEIGHTS], per)
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var colors := PackedColorArray()
	for i in vertices.size():
		vertices[i] = place * vertices[i]
		normals[i] = place.basis * normals[i]
		bones.append_array(skin[0])
		weights.append_array(skin[1])
		colors.append(Color.BLACK)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_COLOR] = colors
	var morphs := {}
	var moves := PiercingPoints.expression_moves(body, base, point)
	for expression: String in moves:
		var delta := PackedVector3Array()
		delta.resize(vertices.size())
		delta.fill(moves[expression])
		morphs["expr_" + expression] = delta
	return MeshBaker.with_morphs(arrays, morphs)


## El giro de la pieza en el marco: el del punto y, alrededor de Y, el elegido (al revés en el espejo). La bolita,
## apoyada: solo el elegido.
static func _turn(one: Dictionary, point: Dictionary, turn_sign: float) -> Basis:
	var own := Basis(Vector3.UP, deg_to_rad(one["giro"] * turn_sign))
	if one["tipo"] == "bolita":
		return own
	var start: Vector3 = point["giro"]
	return Basis.from_euler(start * (PI / 180.0)) * own


static func _color(value: Variant) -> Array:
	if value is Color:
		value = [value.r, value.g, value.b]
	if value is Array and value.size() == 3 and value.all(func(v: Variant) -> bool: return _is_number(v)):
		return value.map(func(v: float) -> float: return snappedf(clampf(v, 0.0, 1.0), DECIMALS))
	return _color(DEFAULT["color"])


static func _is_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)
