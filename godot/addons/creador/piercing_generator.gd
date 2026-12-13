extends RefCounted
## Paso PO.4a (ruta/pasos/PO4_piercings.md §5.6): las 4 mallas de piercing por parámetros, sin assets (D78 P2-A).
## Espacio de la pieza (metros): el punto de la piel en el origen; +Y = por donde atraviesa la piel (la normal, salvo
## que el giro del punto diga otra cosa); +Z = hacia donde cuelga (el aro) o va la barra.
## - aro: toro (RingGenerator) en el plano YZ que pasa por el origen; diámetro = tamano, grosor = el del hilo.
## - bolita: esfera de diámetro tamano apoyada en la piel (centro en +Y·radio); el grosor no cuenta.
## - barra: cilindro de largo tamano por el origen, a lo largo de Z, con una bolita (3 × grosor) en cada punta, apoyadas.
## - aro_bolita: el aro con una esfera (3 × grosor) en el lado opuesto al punto (la que lo cierra).
## Uso:
##   var mesh := PiercingGenerator.build("aro", 0.012, 0.0012)   # ArrayMesh (una superficie), o null si el tipo no existe

const RingGenerator := preload("ring_generator.gd")
const TYPES := ["aro", "bolita", "barra", "aro_bolita"]
const RING_SCALE := 10.0  # RingGenerator no baja de 5 mm de radio ni de 1 mm de grosor: se hace a ×10 y se reduce
const RING_PARAMS := {"segmentos": 24, "lados": 8}
const SPHERE := Vector2i(12, 8)  # meridianos y paralelos
const BAR_SIDES := 10
const BEAD := 3.0  # diámetro de la bolita de la barra y del aro con bolita, en grosores


static func build(kind: String, size: float, thickness: float) -> ArrayMesh:
	var parts: Array = []
	match kind:
		"aro":
			parts.append(_ring(size, thickness))
		"bolita":
			parts.append(_sphere(Vector3(0.0, size * 0.5, 0.0), size * 0.5))
		"barra":
			var bead := BEAD * thickness * 0.5
			parts.append(_bar(size, thickness * 0.5))
			parts.append(_sphere(Vector3(0.0, bead, -size * 0.5), bead))
			parts.append(_sphere(Vector3(0.0, bead, size * 0.5), bead))
		"aro_bolita":
			parts.append(_ring(size, thickness))
			parts.append(_sphere(Vector3(0.0, 0.0, size), BEAD * thickness * 0.5))
		_:
			return null
	return _join(parts)


## [vértices, normales, índices] del aro: el de RingGenerator (plano XZ) girado al plano YZ, centro en +Z·radio.
static func _ring(size: float, thickness: float) -> Array:
	var params := RING_PARAMS.merged({"radio": size * 0.5 * RING_SCALE, "grosor": thickness * 0.5 * RING_SCALE})
	var arrays := RingGenerator.build(params).surface_get_arrays(0)
	var turn := Basis(Vector3.BACK, PI * 0.5)  # el eje del aro (+Y) pasa a ser X
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var center := Vector3(0.0, 0.0, size * 0.5)
	for i in vertices.size():
		vertices[i] = turn * vertices[i] / RING_SCALE + center
		normals[i] = turn * normals[i]
	return [vertices, normals, arrays[Mesh.ARRAY_INDEX]]


static func _sphere(center: Vector3, radius: float) -> Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for ring in SPHERE.y + 1:
		var polar := PI * ring / SPHERE.y
		for k in SPHERE.x + 1:
			var around := TAU * k / SPHERE.x
			var normal := Vector3(sin(polar) * cos(around), cos(polar), sin(polar) * sin(around))
			vertices.append(center + normal * radius)
			normals.append(normal)
	var indices := PackedInt32Array()
	var row := SPHERE.x + 1
	for ring in SPHERE.y:
		for k in SPHERE.x:
			var a := ring * row + k
			if ring > 0:
				indices.append_array([a, a + 1, a + row])
			if ring < SPHERE.y - 1:
				indices.append_array([a + 1, a + row + 1, a + row])
	return [vertices, normals, indices]


## Cilindro de radio radius a lo largo de Z, de −length/2 a length/2, sin tapas (las tapan las bolitas).
static func _bar(length: float, radius: float) -> Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for end in 2:
		for k in BAR_SIDES:
			var around := TAU * k / BAR_SIDES
			var normal := Vector3(cos(around), sin(around), 0.0)
			vertices.append(normal * radius + Vector3(0.0, 0.0, (end - 0.5) * length))
			normals.append(normal)
	var indices := PackedInt32Array()
	for k in BAR_SIDES:
		var next := (k + 1) % BAR_SIDES
		indices.append_array([k, next, k + BAR_SIDES, next, next + BAR_SIDES, k + BAR_SIDES])
	return [vertices, normals, indices]


## Una ArrayMesh con todas las partes; cada triángulo, con la cara hacia fuera (Godot: horario visto desde fuera).
static func _join(parts: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for part: Array in parts:
		var offset := vertices.size()
		vertices.append_array(part[0])
		normals.append_array(part[1])
		for i: int in part[2]:
			indices.append(i + offset)
	for t in range(0, indices.size(), 3):
		var face := (vertices[indices[t + 2]] - vertices[indices[t]]).cross(vertices[indices[t + 1]] - vertices[indices[t]])
		var out := normals[indices[t]] + normals[indices[t + 1]] + normals[indices[t + 2]]
		if face.dot(out) < 0.0:
			var keep := indices[t + 1]
			indices[t + 1] = indices[t + 2]
			indices[t + 2] = keep
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
