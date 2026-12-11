extends SceneTree
# Paso F35 (ruta/pasos/F35_ojo_tres_cuartos.md): en la vista ¾ el iris no se curva hacia dentro de la cara.
# Curva = mayor separación de la línea vertical del iris (como la dibuja eye_layers.gdshader) a la cuerda entre sus
# extremos, en la imagen de la cámara ¾ de orbit_camera.gd, en % del ancho del iris (+ hacia dentro). El peor ojo.
# De frente, igual: que no empeore. Sin ventana: copia la búsqueda del iris del shader y comprueba que el shader la tiene.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_ojo_tres_cuartos.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# M67: también como en el .glb (sin profundidad ni iris_flat, mirada al frente): la membrana de ojos.json es plana.
# Que detecta el fallo: iris_flat = 0 en EyeMesh.DEPTH_VALUES (la curva de antes vuelve); la elevacion armónica de antes
# en cara_anime.eye_data (sin _ruled_lift), con ojos.json regenerado -> FALLO en el .glb.

const MAX_BOW_34_NEUTRAL := 0.1  # PROVISIONAL: % del ancho del iris en ¾, neutro (medido 0,01; antes del arreglo, 14,46)
const MAX_BOW_34 := 8.7  # PROVISIONAL: % en ¾, el peor estado (medido 8,69, Ojos › Tamaño 0; antes, 22,70)
const MAX_BOW_FRONT := 4.1  # PROVISIONAL: % de frente, el peor estado (medido 3,92; antes, 4,09): que no empeore
const MAX_GLB_34_NEUTRAL := 0.7  # PROVISIONAL: % en ¾ como en el .glb, neutro (M67: medido 0,62; antes, 18,47)
const MAX_GLB_34 := 3.9  # PROVISIONAL: % en ¾ como en el .glb, el peor estado (M67: medido 3,88, Ojos › Tamaño 0; antes, 28,34)
const STATES := [{}, {"eye_size": 0.0}, {"eye_size": 1.0}, {"head_size": 0.0}, {"head_size": 1.0}]
const CAMERA_DISTANCE := 1.0  # metros, OrbitCamera.MIN_DISTANCE
const POINTS := 21
const EDGE := 0.0005  # metros: la línea empieza y acaba tan dentro de los bordes del iris
## La búsqueda del iris de eye_layers.gdshader que copia _lookup (si cambia allí, cambiar aquí).
const SHADER_LOOKUP := "iris_layer(UV - iris_depth * vec2(dot(VIEW, tx), dot(VIEW, ty)) / max(dot(VIEW, n), 0.2) - flat_shift - gaze)"

var repo: String
var species
var updater
var eye_mesh
var mesh_baker
var eye_gaze
var eyes: Array[MeshInstance3D]
var values: Dictionary
var failures := 0
var as_glb := false  # M67: medir como en el .glb (sin profundidad ni iris_flat)


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	eye_mesh = load(repo.path_join("godot/addons/creador/eye_mesh.gd"))
	mesh_baker = load(repo.path_join("godot/addons/creador/mesh_baker.gd"))
	eye_gaze = load(repo.path_join("godot/addons/creador/eye_gaze.gd"))
	species = load(repo.path_join("godot/addons/creador/species_data.gd")).new()
	if species.load_folder(repo.path_join("godot/datos/humana")):
		_check(false, "la especie no carga: " + species.error)
		_finish()
		return
	root.add_child(species.scene)
	await process_frame  # EyeGaze.aim lee la transformación global del esqueleto
	values = load(repo.path_join("godot/addons/creador/preset.gd")).from_text(species.preset_text(), species.manifest["species"], species.sliders)["valores"]
	updater = load(repo.path_join("godot/addons/creador/character_updater.gd")).new(species)
	updater.update(values, false)
	eyes = eye_mesh.build(species.mesh, species.skeleton, species.eyes)
	eyes = eyes.filter(func(n: MeshInstance3D) -> bool: return n.name.begins_with("ojo_"))
	_check(eyes.size() == 2, "dos ojos (%d)" % eyes.size())
	var shader := FileAccess.get_file_as_string(repo.path_join("godot/addons/creador/eye_layers.gdshader"))
	_check(shader.contains(SHADER_LOOKUP), "el shader busca el iris como esta prueba")
	if eyes.size() == 2:
		for eye in eyes:
			updater.pieces.append(eye)
		var views: Dictionary = load(repo.path_join("godot/app/orbit_camera.gd")).get_script_constant_map()
		var pitch: float = views["VIEW_PITCH"]
		var worst := {}
		var neutral := 0.0
		for view: String in ["frente", "tres_cuartos"]:
			worst[view] = 0.0
			for state: Dictionary in STATES:
				var current := values.duplicate()
				current.merge(state, true)
				updater.update(current, false)
				for aim: bool in [false, true]:
					var bow := _bow(views["VIEWS"][view][0], pitch, aim)
					print("MEDIDA curva %s %s mirada %s: %.2f %% (%.3f mm)" % [view, state, "a la cámara" if aim else "al frente", bow[0], bow[1]])
					worst[view] = maxf(worst[view], bow[0])
					if view == "tres_cuartos" and state.is_empty():
						neutral = maxf(neutral, bow[0])
		updater.update(values, false)
		print("MEDIDA curva ¾ neutro: %.2f %%" % neutral)
		print("MEDIDA curva ¾ (peor): %.2f %%" % worst["tres_cuartos"])
		print("MEDIDA curva de frente (peor): %.2f %%" % worst["frente"])
		_check(neutral <= MAX_BOW_34_NEUTRAL, "en ¾, neutro, el iris no se curva hacia dentro (≤ %.1f %%)" % MAX_BOW_34_NEUTRAL)
		_check(worst["tres_cuartos"] <= MAX_BOW_34, "en ¾ el iris no se curva hacia dentro (≤ %.1f %%)" % MAX_BOW_34)
		_check(worst["frente"] <= MAX_BOW_FRONT, "de frente no empeora (≤ %.1f %%)" % MAX_BOW_FRONT)
		_check_glb(views["VIEWS"]["tres_cuartos"][0], pitch)
	_finish()


## M67: la curva ¾ como en el .glb (sin profundidad ni iris_flat; el .glb no lleva mirada).
func _check_glb(yaw: float, pitch: float) -> void:
	as_glb = true
	var neutral := 0.0
	var worst := 0.0
	for state: Dictionary in STATES:
		var current := values.duplicate()
		current.merge(state, true)
		updater.update(current, false)
		var bow := _bow(yaw, pitch, false)
		print("MEDIDA curva ¾ .glb %s: %.2f %% (%.3f mm)" % [state, bow[0], bow[1]])
		worst = maxf(worst, bow[0])
		if state.is_empty():
			neutral = bow[0]
	updater.update(values, false)
	as_glb = false
	_check(neutral <= MAX_GLB_34_NEUTRAL, "en ¾, neutro, como en el .glb (≤ %.1f %%): %.2f %%" % [MAX_GLB_34_NEUTRAL, neutral])
	_check(worst <= MAX_GLB_34, "en ¾ como en el .glb, el peor (≤ %.1f %%): %.2f %%" % [MAX_GLB_34, worst])


func _finish() -> void:
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check(ok: bool, text: String) -> void:
	print(("  bien  " if ok else "  FALLO ") + text)
	if not ok:
		failures += 1


## [curva en % del ancho del iris, en mm a la distancia de los ojos] del peor ojo, con signo (+ hacia dentro).
func _bow(yaw: float, pitch: float, aim: bool) -> Array:
	var bakes := []
	var middle := Vector3.ZERO
	for eye in eyes:
		var baked: Dictionary = mesh_baker.bake(eye, species.skeleton)
		bakes.append(baked)
		for p: Vector3 in baked["vertices"]:
			middle += p / (2.0 * baked["vertices"].size())
	var y := deg_to_rad(yaw)
	var p := deg_to_rad(pitch)
	var camera := middle + Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * CAMERA_DISTANCE
	var basis := Basis.looking_at(middle - camera)
	if aim:
		eye_gaze.aim(species.skeleton, species.eyes, camera)
	else:
		eye_gaze.rest(species.skeleton)
	var out := [-INF, 0.0]
	for n in 2:
		var bow := _eye_bow(n, bakes[n], camera, basis)
		if bow[0] > out[0]:
			out = bow
	eye_gaze.rest(species.skeleton)
	return out


func _eye_bow(n: int, baked: Dictionary, camera: Vector3, basis: Basis) -> Array:
	var side := "lr"[n]
	var arrays: Array = eyes[n].mesh.surface_get_arrays(0)
	var surface := {"pos": baked["vertices"], "nor": baked["normals"], "idx": arrays[Mesh.ARRAY_INDEX],
		"uv": arrays[Mesh.ARRAY_TEX_UV], "uv2": arrays[Mesh.ARRAY_TEX_UV2], "camera": camera}
	var iris: ShaderMaterial = eyes[n].material_override.next_pass
	for key: String in ["iris_depth", "iris_flat", "flat_normal"]:
		surface[key] = iris.get_shader_parameter(key)
	if as_glb:
		surface["iris_depth"] = 0.0
		surface["iris_flat"] = 0.0
	surface["gaze"] = eye_gaze.iris_shift(species.skeleton, species.eyes[side], eye_gaze.BONES[side])
	var info: Dictionary = eye_mesh.iris_values(species.eyes[side])
	var center: Vector2 = info["iris_center"]
	var line: Array[Vector2] = []  # solo la parte que cae dentro del ojo (con la mirada, el iris puede salirse)
	for k in POINTS:
		var t := lerpf(info["y_bottom"] + EDGE, info["y_line"] - EDGE, float(k) / (POINTS - 1))
		var found: Variant = _find(Vector2(center.x, t), surface)
		if found != null:
			line.append(_image(found, camera, basis))
	var gaze: Vector2 = surface["gaze"]
	surface["gaze"] = Vector2.ZERO  # el ancho, con el iris al frente
	var half: float = info["iris_axes"].x
	var ends := [_find(center + Vector2(half - EDGE, 0.0), surface), _find(center - Vector2(half - EDGE, 0.0), surface)]
	surface["gaze"] = gaze
	if line.size() < POINTS / 2 or ends.has(null):
		_check(false, "%s: la línea del iris cae fuera del ojo (%d puntos)" % [eyes[n].name, line.size()])
		return [INF, INF]
	var width := (_image(ends[0], camera, basis) - _image(ends[1], camera, basis)).length()
	var chord := line[line.size() - 1] - line[0]
	var across := Vector2(-chord.y, chord.x).normalized()
	var farthest := 0.0
	for point in line:
		var d := (point - line[0]).dot(across)
		if absf(d) > absf(farthest):
			farthest = d
	var mid: Vector3 = ends[0].lerp(ends[1], 0.5)
	var inward := _image(mid - Vector3(0.0, 0.0, 0.001), camera, basis) - _image(mid, camera, basis)
	if across.dot(inward) < 0.0:
		farthest = -farthest
	return [100.0 * farthest / width, farthest * CAMERA_DISTANCE * 1000.0]


## Punto (m, a 1 m de la cámara) en la imagen.
func _image(point: Vector3, camera: Vector3, basis: Basis) -> Vector2:
	var local := basis.inverse() * (point - camera)
	return Vector2(local.x, local.y) / -local.z


## Punto de la superficie donde el shader dibuja la coordenada q del iris (búsqueda inversa de _lookup); null si cae
## fuera del ojo o no converge.
func _find(q: Vector2, surface: Dictionary) -> Variant:
	var uv := q
	for step in 12:
		var hit := _surface_at(uv, surface)
		if hit.is_empty():
			return null
		var miss: Vector2 = q - _lookup(uv, hit[0], hit[1], hit[2], surface)
		if miss.length() < 0.000001:
			return hit[0]
		uv += miss
	return null


## Copia de SHADER_LOOKUP (la vista va de la superficie a la cámara; el modelo es el mundo).
func _lookup(uv: Vector2, point: Vector3, normal: Vector3, flat: float, surface: Dictionary) -> Vector2:
	var view: Vector3 = (surface["camera"] - point).normalized()
	var tx := (Vector3.RIGHT - normal * normal.dot(Vector3.RIGHT)).normalized()
	var ty := normal.cross(tx)
	var depth: float = surface["iris_depth"] if surface["iris_depth"] != null else 0.0
	var result := uv - depth * Vector2(view.dot(tx), view.dot(ty)) / maxf(view.dot(normal), 0.2)
	if surface["iris_flat"] != null and surface["flat_normal"] != null:
		result -= float(surface["iris_flat"]) * flat * Vector2(view.x, view.y) / maxf(view.dot(surface["flat_normal"]), 0.2)
	return result - surface["gaze"]


## [posición, normal, UV2.y] de la superficie del ojo en la coordenada uv (vacío si cae fuera).
func _surface_at(uv: Vector2, surface: Dictionary) -> Array:
	var idx: PackedInt32Array = surface["idx"]
	var uvs: PackedVector2Array = surface["uv"]
	for t in range(0, idx.size(), 3):
		var a := uvs[idx[t]]
		var b := uvs[idx[t + 1]]
		var c := uvs[idx[t + 2]]
		if not Geometry2D.point_is_inside_triangle(uv, a, b, c):
			continue
		var den := (b - a).cross(c - a)
		var wb := (uv - a).cross(c - a) / den
		var wc := (b - a).cross(uv - a) / den
		var w := Vector3(1.0 - wb - wc, wb, wc)
		var out := []
		for key: String in ["pos", "nor"]:
			out.append(surface[key][idx[t]] * w.x + surface[key][idx[t + 1]] * w.y + surface[key][idx[t + 2]] * w.z)
		out[1] = (out[1] as Vector3).normalized()
		out.append(surface["uv2"][idx[t]].y * w.x + surface["uv2"][idx[t + 1]].y * w.y + surface["uv2"][idx[t + 2]].y * w.z)
		return out
	return []
