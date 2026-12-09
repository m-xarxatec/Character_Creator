class_name EyeMesh
extends RefCounted
## Pasos AC.3c, AC.4 y AC.6a: las capas del ojo, sobre la bolsa de la cara, y sus líneas, con los datos de ojos.json
## (datos/FORMATO.md). Sin interfaz.
##
## Uso:
##   for eye in EyeMesh.build(species.mesh, species.skeleton, species.eyes):   # cuelgan del esqueleto; [] sin ojos.json
##       updater.pieces.append(eye)
## Cada ojo es una malla con los mismos vértices, huesos, pesos y formas que la bolsa del cuerpo, subida a la membrana
## del lazo (`elevacion`), con una sola normal.
## Una malla por ojo: el blanco es su material y el iris (con los brillos, AC.5), su `next_pass`.
## AC.6a: detrás de los dos ojos, tres tiras por ojo (`linea_*`, `linea_inferior_*` y `pliegue_*`, eye_line.gdshader).
## AC.6c: y la ceja (`ceja_*`, modo 3), si ojos.json trae `ceja`.
## OV.1: las capas con profundidad (DEPTH_VALUES); la mirada la pone EyeGaze.
## F35: UV2.y = distancia de la membrana al plano del iris (_flat); con iris_flat, el iris se dibuja en ese plano y en ¾
## no sigue el cuenco de la membrana (no se curva hacia dentro).
## Cada vértice de una tira es la mezcla baricéntrica de 3 vértices del cuerpo más un desplazamiento fijo (de Blender).

const MeshBaker := preload("mesh_baker.gd")
const BodyPiece := preload("body_piece.gd")
const SHADER := preload("eye_layers.gdshader")
const LINE_SHADER := preload("eye_line.gdshader")
const LINER_ROWS := [0.0016, 0.0020, 0.0025, 0.0030, 0.0036, 0.0043, 0.0050, 0.0057]  # PO.2: m sobre el lazo; filas de más de la línea de arriba (delineado grueso, hasta 3 mm; M42: rabillo, hasta 5 mm), cada una apoyada en la piel
const LOWER_ROWS := [0.0011, 0.0015, 0.0020, 0.0025, 0.0030]  # M42: las de la línea de abajo (delineado de abajo, hasta 2,75 mm)
const LINER_SKIN_RADIUS := 0.025  # PO.2: como en cara_anime.py: SKIN_RADIUS, RAY_FROM, MAX_SNAP y STRIP_LIFT
const LINER_RAY_FROM := 0.005
const LINER_SNAP := 0.0045
const LINER_LIFT := 0.00012
const LINER_MM := 1000.0  # PO.2: el rayo de apoyo, en milímetros (ver _support)
const STRIPS := {"tira_superior": ["linea", 0], "tira_inferior": ["linea_inferior", 2], "pliegue": ["pliegue", 1],
	"ceja": ["ceja", 3]}  # nodo, modo. AC.6c: la ceja, si ojos.json la trae
const LINE_PULL := 0.00018  # metros: las líneas, por delante de las capas
const LINE_PRIORITY := 3  # después del blanco (0), el iris y los brillos (1)
const PULLS: Array[float] = [0.00005, 0.00010, 0.00012]  # metros: cada capa, un poco más cerca de la cámara
const MIN_DELTA := 0.00001  # metros: una forma que mueve menos la bolsa no se copia (como BodyDerived)
const IRIS_A := 0.0061  # metros: semieje horizontal (AC.4a)
const IRIS_LOW := 1.15  # semieje vertical de la mitad de abajo, en unidades de IRIS_A
const IRIS_GAP := 0.0006  # metros: del párpado de abajo al iris
const IRIS_COVER := 0.30  # parte del iris tapada por el párpado de arriba (AC.4a)
const LID_LINE := 0.0018156  # metros: lo que la línea entra en el ojo, 85 % de w = 2,136 mm (AC.4a); no depende de la cobertura

## OV.1 (la A de OV.0): profundidad, reflejo de la luz y sombra del párpado de los ojos del editor (a 0 en el shader).
const DEPTH_VALUES := {"iris_depth": 0.0015, "shine_follow": 1.0, "lid_shade": 0.28, "iris_flat": 1.0}  # PROVISIONAL, por revisar

static var _iris_shader: Shader


static func build(body: MeshInstance3D, skeleton: Skeleton3D, eyes: Dictionary) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if eyes.is_empty():
		return out
	var arrays := body.mesh.surface_get_arrays(0)
	var shapes := MeshBaker.shape_arrays(body.mesh)
	for side: String in ["l", "r"]:
		var mesh := _eye_mesh(body, arrays, shapes, eyes[side])
		var node := MeshInstance3D.new()
		node.name = "ojo_%s" % side
		node.mesh = mesh
		node.skin = body.skin.duplicate()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.material_override = layer_material(0, {})
		var iris := iris_values(eyes[side])
		iris["flat_normal"] = mesh.get_meta("flat_normal")  # F35
		node.material_override.next_pass = layer_material(1, iris)
		BodyPiece.hang(node, skeleton)
		out.append(node)
	for side: String in ["l", "r"]:
		for key: String in STRIPS:
			if eyes[side].has(key):
				var strip := MeshInstance3D.new()
				strip.name = "%s_%s" % [STRIPS[key][0], side]
				var data: Dictionary = eyes[side][key]
				if key == "tira_superior":  # PO.2: sitio para el delineado grueso; M42: y para el rabillo
					data = _with_liner_rows(data, arrays, eyes[side], LINER_ROWS)
				elif key == "tira_inferior":  # M42: sitio para el delineado de abajo
					data = _with_liner_rows(data, arrays, eyes[side], LOWER_ROWS)
				strip.mesh = _strip_mesh(body, arrays, shapes, eyes[side], data)
				strip.skin = body.skin.duplicate()
				strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				strip.material_override = line_material(STRIPS[key][1], eyes[side][key]["largo"])
				BodyPiece.hang(strip, skeleton)
				out.append(strip)
	return out


## Material de una línea: modo 0 línea de arriba con pestañas, 1 pliegue, 2 línea de abajo, 3 ceja (AC.6c); largo del arco
## en metros.
static func line_material(mode: int, arc_length: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = LINE_SHADER
	material.render_priority = LINE_PRIORITY
	material.set_shader_parameter("mode", mode)
	material.set_shader_parameter("depth_pull", LINE_PULL)
	material.set_shader_parameter("arc_length", arc_length)
	return material


static func layer_material(layer: int, values: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER if layer == 0 else _transparent_shader()
	material.render_priority = layer
	material.set_shader_parameter("depth_pull", PULLS[layer])
	for key: String in DEPTH_VALUES:  # OV.1
		material.set_shader_parameter(key, DEPTH_VALUES[key])
	for key: String in values:
		material.set_shader_parameter(key, values[key])
	return material


## Uniforms del iris de un ojo: el borde inferior y la línea no dependen de la cobertura.
static func iris_values(eye: Dictionary, cover: float = IRIS_COVER) -> Dictionary:
	var y_bottom := _arc_y(eye, "arco_inferior") + IRIS_GAP
	var y_line := _arc_y(eye, "arco_superior") - LID_LINE
	var height := (y_line - y_bottom) / (1.0 - cover)
	return {"iris_center": Vector2(0.0, y_bottom + height / 2.0), "iris_axes": Vector2(IRIS_A, height / 2.0),
		"low_b": IRIS_LOW * IRIS_A, "y_bottom": y_bottom, "y_line": y_line}


static func _transparent_shader() -> Shader:
	if _iris_shader == null:
		_iris_shader = Shader.new()
		_iris_shader.code = SHADER.code.replace("shader_type spatial;", "shader_type spatial;\n#define EYE_IRIS")
	return _iris_shader


## Altura del arco (posiciones dentro de `lazo`) en el eje del ojo, x = 0.
static func _arc_y(eye: Dictionary, arc: String) -> float:
	var points := PackedVector2Array()
	for k: float in eye[arc]:
		var uv: Array = eye["uv"][eye["bolsa"].find(eye["lazo"][int(k)])]
		points.append(Vector2(uv[0], uv[1]))
	for n in points.size() - 1:
		if points[n].x * points[n + 1].x <= 0.0 and points[n].x != points[n + 1].x:
			return lerpf(points[n].y, points[n + 1].y, -points[n].x / (points[n + 1].x - points[n].x))
	return 0.0


static func _eye_mesh(body: MeshInstance3D, arrays: Array, shapes: Array, eye: Dictionary) -> ArrayMesh:
	var order := PackedInt32Array()
	var remap := {}
	for v: float in eye["bolsa"]:
		remap[int(v)] = order.size()
		order.append(int(v))
	var lifts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var heights := PackedVector2Array()
	for n in order.size():
		lifts.append(Vector3(0.0, 0.0, eye["elevacion"][n]))
		uvs.append(Vector2(eye["uv"][n][0], eye["uv"][n][1]))
		heights.append(Vector2(eye["altura"][n], 0.0))
	var normal := Vector3(eye["normal"][0], eye["normal"][1], eye["normal"][2])
	var normals := PackedVector3Array()
	normals.resize(order.size())
	normals.fill(normal)
	var flat := _flat(body, arrays, shapes, order, lifts, uvs, iris_values(eye)["iris_center"])
	for n in order.size():
		heights[n] = Vector2(heights[n].x, flat["depth"][n])
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = _moved(arrays[Mesh.ARRAY_VERTEX], order, lifts)
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_TEX_UV] = uvs
	surface[Mesh.ARRAY_TEX_UV2] = heights
	surface[Mesh.ARRAY_BONES] = _per_vertex(arrays[Mesh.ARRAY_BONES], order, 4)
	surface[Mesh.ARRAY_WEIGHTS] = _per_vertex(arrays[Mesh.ARRAY_WEIGHTS], order, 4)
	surface[Mesh.ARRAY_INDEX] = _triangles(arrays[Mesh.ARRAY_INDEX], remap)
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = (body.mesh as ArrayMesh).blend_shape_mode
	var kept := []
	for s in shapes.size():
		if not _moves(shapes[s][Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_VERTEX], order):
			continue  # en Android no llegan las formas de Ojos: solo se copian las que existen
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = _moved(shapes[s][Mesh.ARRAY_VERTEX], order, lifts)
		shape[Mesh.ARRAY_NORMAL] = normals
		kept.append(shape)
		mesh.add_blend_shape(body.mesh.get_blend_shape_name(s))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface, kept)
	mesh.set_meta("flat_normal", flat["normal"])
	return mesh


## F35: plano del iris = el de mínimos cuadrados de la membrana (z = a + b·x + c·y), por el vértice más cercano al
## centro del iris. {"depth": distancia perpendicular de cada vértice al plano (m, + delante), "normal": la del plano}.
## En el espacio de la malla, con las formas que tiene el cuerpo al construir (sin huesos: el UV tampoco los sigue).
static func _flat(body: MeshInstance3D, arrays: Array, shapes: Array, order: PackedInt32Array,
		lifts: PackedVector3Array, uvs: PackedVector2Array, iris_center: Vector2) -> Dictionary:
	var base: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var points := _moved(base, order, lifts)
	for s in shapes.size():
		var weight := body.get_blend_shape_value(s)
		if weight != 0.0:
			var shape: PackedVector3Array = shapes[s][Mesh.ARRAY_VERTEX]
			for n in order.size():
				points[n] += (shape[order[n]] - base[order[n]]) * weight
	var middle := Vector3.ZERO
	for p in points:
		middle += p / points.size()
	var sums := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0])  # xx, xy, yy, xz, yz
	for p in points:
		var d := p - middle
		sums[0] += d.x * d.x
		sums[1] += d.x * d.y
		sums[2] += d.y * d.y
		sums[3] += d.x * d.z
		sums[4] += d.y * d.z
	var det := sums[0] * sums[2] - sums[1] * sums[1]
	var slope := Vector2((sums[3] * sums[2] - sums[4] * sums[1]) / det, (sums[4] * sums[0] - sums[3] * sums[1]) / det)
	var normal := Vector3(-slope.x, -slope.y, 1.0).normalized()
	var depth := PackedFloat32Array()
	var nearest := 0
	for n in points.size():
		var d := points[n] - middle
		depth.append((d.z - slope.x * d.x - slope.y * d.y) * normal.z)
		if uvs[n].distance_to(iris_center) < uvs[nearest].distance_to(iris_center):
			nearest = n
	var at_center := depth[nearest]
	for n in depth.size():
		depth[n] -= at_center
	return {"depth": depth, "normal": normal}


## PO.2: la línea de arriba con LINER_ROWS filas de más por columna, más allá de la última en la dirección del lazo a
## ella, apoyadas en la piel como las de serie (cara_anime.py: rayo por la normal del ojo, STRIP_LIFT por encima;
## sin piel a menos de LINER_SNAP, en el triángulo de la última fila). Transparentes salvo con el delineado grueso.
## M42: también la línea de abajo, con LOWER_ROWS (heights: las alturas de las filas nuevas).
static func _with_liner_rows(strip: Dictionary, arrays: Array, eye: Dictionary, heights: Array) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normal := Vector3(eye["normal"][0], eye["normal"][1], eye["normal"][2]).normalized()
	var skin := _skin_near(arrays, Vector3(eye["centro"][0], eye["centro"][1], eye["centro"][2]))
	var rows := int(strip["filas"])
	var out := {"ids": [], "bary": [], "offset": [], "uv": [], "filas": rows + heights.size(), "largo": strip["largo"]}
	for column: int in strip["ids"].size() / rows:
		for row in rows:
			for key: String in ["ids", "bary", "offset", "uv"]:
				out[key].append(strip[key][column * rows + row])
		var last: int = column * rows + rows - 1
		var zero: int = column * rows + _zero_row(strip, rows)
		var start := _point(strip, last, vertices)
		var along := (start - _point(strip, zero, vertices)).normalized()
		for height: float in heights:
			var target := start + along * (height - float(strip["uv"][last][1]))
			var hit := _support(target, normal, skin, vertices)
			if hit.is_empty():
				var offset := target - _point(strip, last, vertices) + Vector3(strip["offset"][last][0], strip["offset"][last][1], strip["offset"][last][2])
				hit = {"ids": strip["ids"][last], "bary": strip["bary"][last], "offset": [offset.x, offset.y, offset.z]}
			out["ids"].append(hit["ids"])
			out["bary"].append(hit["bary"])
			out["offset"].append(hit["offset"])
			out["uv"].append([strip["uv"][last][0], height])
	return out


## Triángulos del cuerpo a menos de LINER_SKIN_RADIUS del centro del ojo (índices de vértice, de tres en tres).
static func _skin_near(arrays: Array, center: Vector3) -> PackedInt32Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		if vertices[indices[t]].distance_to(center) < LINER_SKIN_RADIUS:
			out.append_array([indices[t], indices[t + 1], indices[t + 2]])
	return out


## El primer triángulo de piel que corta el rayo desde target + normal · RAY_FROM hacia atrás, a menos de LINER_SNAP de
## target: {ids, bary, offset (la normal de la cara · STRIP_LIFT)}; vacío si no hay.
## PO.2: en milímetros (LINER_MM): en metros, ray_intersects_triangle descarta los triángulos de la piel del párpado
## (margen de 1e-5) y ninguna fila se apoyaba: seguían rectas por el plano del lazo y la piel las tapaba desde 1,8 mm.
static func _support(target: Vector3, normal: Vector3, skin: PackedInt32Array, vertices: PackedVector3Array) -> Dictionary:
	var origin := (target + normal * LINER_RAY_FROM) * LINER_MM
	var best := INF
	var found := {}
	for t in range(0, skin.size(), 3):
		var a := vertices[skin[t]] * LINER_MM
		var b := vertices[skin[t + 1]] * LINER_MM
		var c := vertices[skin[t + 2]] * LINER_MM
		var at: Variant = Geometry3D.ray_intersects_triangle(origin, -normal, a, b, c)
		if at == null:
			continue
		var distance := origin.distance_to(at) / LINER_MM
		if distance >= best or absf(distance - LINER_RAY_FROM) > LINER_SNAP:
			continue
		best = distance
		var weights := Geometry3D.get_triangle_barycentric_coords(at, a, b, c)
		var face := (b - a).cross(c - a).normalized()
		if face.dot(normal) < 0.0:
			face = -face
		var lift := face * LINER_LIFT
		found = {"ids": [skin[t], skin[t + 1], skin[t + 2]], "bary": [weights.x, weights.y, weights.z], "offset": [lift.x, lift.y, lift.z]}
	return found


static func _zero_row(strip: Dictionary, rows: int) -> int:
	for r in rows:
		if is_zero_approx(float(strip["uv"][r][1])):
			return r
	return 0


static func _point(strip: Dictionary, n: int, vertices: PackedVector3Array) -> Vector3:
	var point := Vector3(strip["offset"][n][0], strip["offset"][n][1], strip["offset"][n][2])
	for k in 3:
		point += vertices[int(strip["ids"][n][k])] * float(strip["bary"][n][k])
	return point


## Malla de una tira: rejilla de columnas × `filas`, con los huesos y pesos mezclados (los 4 mayores, suman 1) y las
## formas que mueven alguno de sus vértices de origen. Normal única: la del ojo.
static func _strip_mesh(body: MeshInstance3D, arrays: Array, shapes: Array, eye: Dictionary, strip: Dictionary) -> ArrayMesh:
	var ids := PackedInt32Array()
	var bary := PackedVector3Array()
	var offsets := PackedVector3Array()
	var uvs := PackedVector2Array()
	for n in strip["ids"].size():
		for k in 3:
			ids.append(int(strip["ids"][n][k]))
		bary.append(Vector3(strip["bary"][n][0], strip["bary"][n][1], strip["bary"][n][2]))
		offsets.append(Vector3(strip["offset"][n][0], strip["offset"][n][1], strip["offset"][n][2]))
		uvs.append(Vector2(strip["uv"][n][0], strip["uv"][n][1]))
	var normals := PackedVector3Array()
	normals.resize(bary.size())
	normals.fill(Vector3(eye["normal"][0], eye["normal"][1], eye["normal"][2]))
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = _mixed(arrays[Mesh.ARRAY_VERTEX], ids, bary, offsets)
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_TEX_UV] = uvs
	var skinning := _mixed_weights(arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS], ids, bary)
	surface[Mesh.ARRAY_BONES] = skinning[0]
	surface[Mesh.ARRAY_WEIGHTS] = skinning[1]
	surface[Mesh.ARRAY_INDEX] = _grid(bary.size() / int(strip["filas"]), int(strip["filas"]))
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = (body.mesh as ArrayMesh).blend_shape_mode
	var kept := []
	for s in shapes.size():
		if not _moves(shapes[s][Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_VERTEX], ids):
			continue
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = _mixed(shapes[s][Mesh.ARRAY_VERTEX], ids, bary, offsets)  # posiciones absolutas
		shape[Mesh.ARRAY_NORMAL] = normals
		kept.append(shape)
		mesh.add_blend_shape(body.mesh.get_blend_shape_name(s))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface, kept)
	return mesh


static func _mixed(vertices: PackedVector3Array, ids: PackedInt32Array, bary: PackedVector3Array,
		offsets: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(bary.size())
	for n in bary.size():
		var b := bary[n]
		out[n] = vertices[ids[3 * n]] * b.x + vertices[ids[3 * n + 1]] * b.y + vertices[ids[3 * n + 2]] * b.z + offsets[n]
	return out


## [huesos, pesos]: los de los 3 vértices mezclados por sus baricéntricas; los 4 mayores, divididos por su suma.
static func _mixed_weights(bones: PackedInt32Array, weights: PackedFloat32Array, ids: PackedInt32Array,
		bary: PackedVector3Array) -> Array:
	var out_bones := PackedInt32Array()
	var out_weights := PackedFloat32Array()
	for n in bary.size():
		var mixed := {}
		for k in 3:
			for b in 4:
				var bone := bones[ids[3 * n + k] * 4 + b]
				mixed[bone] = mixed.get(bone, 0.0) + bary[n][k] * weights[ids[3 * n + k] * 4 + b]
		var keys := mixed.keys()
		keys.sort_custom(func(x: int, y: int) -> bool: return mixed[x] > mixed[y])
		var total := 0.0
		for b in mini(4, keys.size()):
			total += mixed[keys[b]]
		for b in 4:
			out_bones.append(keys[b] if b < keys.size() else 0)
			out_weights.append(mixed[keys[b]] / total if b < keys.size() else 0.0)
	return [out_bones, out_weights]


## Dos triángulos por celda de la rejilla (vértice = columna × filas + fila).
static func _grid(columns: int, rows: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for k in columns - 1:
		for r in rows - 1:
			var a := k * rows + r
			out.append_array(PackedInt32Array([a, a + rows, a + 1, a + 1, a + rows, a + rows + 1]))
	return out


static func _moved(vertices: PackedVector3Array, order: PackedInt32Array, lifts: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(order.size())
	for n in order.size():
		out[n] = vertices[order[n]] + lifts[n]
	return out


static func _moves(shape: PackedVector3Array, base: PackedVector3Array, order: PackedInt32Array) -> bool:
	for v in order:
		if (shape[v] - base[v]).length() > MIN_DELTA:
			return true
	return false


static func _per_vertex(values: Variant, order: PackedInt32Array, count: int) -> Variant:
	var out: Variant = values.duplicate()
	out.resize(order.size() * count)
	for n in order.size():
		for k in count:
			out[n * count + k] = values[order[n] * count + k]
	return out


## Los triángulos con sus 3 vértices en la bolsa, con los índices de la malla del ojo.
static func _triangles(indices: PackedInt32Array, remap: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		if remap.has(indices[t]) and remap.has(indices[t + 1]) and remap.has(indices[t + 2]):
			out.append(remap[indices[t]])
			out.append(remap[indices[t + 1]])
			out.append(remap[indices[t + 2]])
	return out
