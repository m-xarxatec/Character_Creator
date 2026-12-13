extends SceneTree
# Paso PO.4a (ruta/pasos/PO4_piercings.md §6): piercings (PiercingPoints, PiercingGenerator, PiercingPiece) en la vista,
# el guardado (preset y .gmolde) y el .glb. Sin ventana (carga main.gd: también PresetFile.apply).
# - Puntos: los 11 de la humana, con 3 vértices válidos y baricéntricas que suman 1; los espejos, reflejados en X.
# - Piezas: los 4 tipos, con pocos triángulos.
# - Sigue a la piel: en 5 cuerpos extremos, en reposo, con una pose y con «happy» y «aa» a 1, el punto de cada pieza
#   deformada (ajuste afín de 4 de sus vértices) está junto al de la piel deformada; la bolita no se hunde en la piel.
# - Pesos: 4 como mucho y suman 1. Guardar y abrir: preset, .gmolde y la vista; sin piercings, el texto de antes.
# - Exportar: el .glb lleva las mallas piercing_* con piel, expresiones y metal; sin piercings, el mismo .glb.
# - Otra especie sin piercings.json: sin puntos y sin errores.
# Uso: (ulimit -v 4000000; timeout 400 godot --headless --path pruebas/godot -s probar_piercings.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo (ficha §6): en piercing_points.gd skin_weights, solo los pesos del vértice A → «sigue a la piel»;
# en piercing_piece.gd _mesh, sin morphs (expresiones) → «happy/aa»; en body_view.gd set_values, sin _place_piercings →
# «sigue a la piel» en los cuerpos extremos.

const MIRROR_MM := 2.0  # PROVISIONAL: un punto y su espejo reflejado en X
const FOLLOW_MM := 0.5  # PROVISIONAL: punto de la pieza deformada frente al de la piel deformada
const SINK_MM := 0.5  # PROVISIONAL: lo que puede hundirse la bolita bajo el plano de la piel
const MAX_TRIANGLES := 600  # PROVISIONAL: triángulos de cada pieza
const POINTS := ["lobulo_l", "helix_l", "lobulo_r", "helix_r", "ceja_l", "ceja_r", "nariz_l", "nariz_r", "septum", "labio",
	"ombligo"]
const BODIES := {
	"cabeza x2,5": {"head_size": 1.0},
	"nariz al máximo": {"nose_width": 1.0, "nose_tall": 1.0, "nose_depth": 1.0, "nose_position": 1.0, "nariz_anime": 1.0},
	"altura x0,65": {"height": 0.0},
	"cara al máximo": {"head_width": 1.0, "head_height": 1.0, "mouth_width": 1.0, "lip_lower": 1.0, "ear_size": 1.0,
		"ear_wing": 1.0, "chin_forward": 1.0, "boca_anime": 1.0, "mandibula_anime": 1.0},
	"vientre al máximo": {"weight": 1.0, "torso_depth": 1.0, "waist_width": 1.0},
}
const POSE := {"Head": [Vector3.RIGHT, 25.0], "Neck": [Vector3.BACK, 15.0], "Spine": [Vector3.UP, 20.0], "Jaw": [Vector3.RIGHT, 12.0]}
const DIR := "user://prueba_piercings"

var failures := 0
var godot_dir: String
var main: Control
var view: SubViewportContainer
var Points: GDScript
var Generator: GDScript
var Piece: GDScript
var Baker: GDScript
var worst_follow := 0.0
var worst_sink := INF


func _initialize() -> void:
	godot_dir = ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	Points = load(godot_dir.path_join("addons/creador/piercing_points.gd"))
	Generator = load(godot_dir.path_join("addons/creador/piercing_generator.gd"))
	Piece = load(godot_dir.path_join("addons/creador/piercing_piece.gd"))
	Baker = load(godot_dir.path_join("addons/creador/mesh_baker.gd"))
	main = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	view = main.body_view
	view.life_on = false
	DirAccess.make_dir_recursive_absolute(DIR)
	_check_points()
	_check_generator()
	_check_follow()
	_check_save()
	_check_export()
	_check_other_species()
	view.set_piercings([])
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_points() -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(godot_dir.path_join("datos/humana/piercings.json")))
	var count: int = view.species.mesh.mesh.surface_get_array_len(0)
	var points: Array = view.piercing_points
	check("puntos: los 11 de la humana", points.map(func(p: Dictionary) -> String: return p["id"]) == POINTS,
		str(points.map(func(p: Dictionary) -> String: return p["id"])))
	var sums_ok: bool = raw is Dictionary and raw["puntos"].size() == POINTS.size()
	for entry: Dictionary in (raw["puntos"] if raw is Dictionary else []):
		var bary: Array = entry["baricentricas"]
		sums_ok = sums_ok and absf(bary[0] + bary[1] + bary[2] - 1.0) < 1e-5 and entry["vertices"].size() == 3 \
			and entry["vertices"].all(func(v: float) -> bool: return v >= 0 and v < count)
	check("puntos: 3 vértices de la malla y baricéntricas que suman 1", sums_ok)
	var base: PackedVector3Array = view.species.mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var worst := 0.0
	var pairs := 0
	for point: Dictionary in points:
		var mirror: Dictionary = Points.find(points, point["espejo"])
		if point["espejo"] == "":
			continue
		pairs += 1
		var reflected := _rest_point(mirror, base) * Vector3(-1.0, 1.0, 1.0)
		worst = maxf(worst, _rest_point(point, base).distance_to(reflected) * 1000.0 if not mirror.is_empty() else INF)
	print("MEDIDA espejo: %.3f mm el peor punto reflejado (%d puntos con espejo)" % [worst, pairs])
	check("puntos: los espejos se corresponden (< %.1f mm)" % MIRROR_MM, pairs == 8 and worst < MIRROR_MM, "%.3f mm" % worst)


func _rest_point(point: Dictionary, base: PackedVector3Array) -> Vector3:
	var ids: PackedInt32Array = point["vertices"]
	var bary: Vector3 = point["baricentricas"]
	return base[ids[0]] * bary.x + base[ids[1]] * bary.y + base[ids[2]] * bary.z


func _check_generator() -> void:
	var most := 0
	var all_ok := true
	for kind: String in Generator.TYPES:
		var mesh: ArrayMesh = Generator.build(kind, 0.012, 0.0012)
		var triangles: int = (mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if mesh else 0
		most = maxi(most, triangles)
		all_ok = all_ok and triangles > 0 and triangles <= MAX_TRIANGLES
	print("MEDIDA triángulos: %d la pieza más pesada" % most)
	check("piezas: los 4 tipos, con %d triángulos como mucho" % MAX_TRIANGLES, all_ok and Generator.build("cadena", 0.01, 0.001) == null)


## Una bolita en cada punto y un aro con bolita con espejo: 12 piercings, 13 mallas.
func _test_list() -> Array:
	var list := []
	for id: String in POINTS:
		list.append({"tipo": "bolita", "punto": id, "tamano": 0.004, "color": [0.9, 0.75, 0.3]})
	list.append({"tipo": "aro_bolita", "punto": "lobulo_l", "tamano": 0.01, "grosor": 0.0012, "giro": 20.0, "espejo": true})
	return list


func _check_follow() -> void:
	view.set_piercings(_test_list())
	check("vista: 12 piercings, 13 mallas colgadas del esqueleto", view.piercings.size() == 12 and view.piercing_meshes.size() == 13
		and view.piercing_meshes.all(func(m: MeshInstance3D) -> bool: return m.get_parent() == view.species.skeleton))
	_check_weights(view.piercing_meshes)
	var start := Time.get_ticks_usec()
	view.set_values(view.values)
	print("MEDIDA set_values con 13 piercings: %.1f ms" % ((Time.get_ticks_usec() - start) / 1000.0))
	var neutral: Dictionary = view.values.duplicate()
	for body: String in BODIES:
		var values := neutral.duplicate()
		values.merge(BODIES[body], true)
		view.set_expression("")
		view.set_values(values)
		_measure(body + ", reposo")
		_pose()
		_measure(body + ", con pose")
		for expression: String in ["happy", "aa"]:
			view.set_expression(expression, 1.0)
			_measure(body + ", " + expression)
	view.set_expression("")
	view.set_values(neutral)
	print("MEDIDA sigue a la piel: %.4f mm el peor; la bolita se hunde como mucho %.4f mm" % [worst_follow, maxf(0.0, -worst_sink)])
	check("sigue a la piel en todos los casos (< %.1f mm)" % FOLLOW_MM, worst_follow < FOLLOW_MM, "%.4f mm" % worst_follow)
	check("la bolita no se hunde (>= -%.1f mm)" % SINK_MM, worst_sink >= -SINK_MM, "%.4f mm" % worst_sink)
	var lip: MeshInstance3D = view.piercing_meshes[POINTS.find("labio")]
	check("el piercing del labio lleva sus expresiones (aa)", lip.mesh.get_blend_shape_count() > 0
		and _has_shape(lip.mesh, "expr_aa"))


func _has_shape(mesh: Mesh, name: String) -> bool:
	for i in mesh.get_blend_shape_count():
		if String(mesh.get_blend_shape_name(i)) == name:
			return true
	return false


func _pose() -> void:
	var skeleton: Skeleton3D = view.species.skeleton
	for bone: String in POSE:
		var index := skeleton.find_bone(bone)
		var turn := Quaternion(POSE[bone][0], deg_to_rad(POSE[bone][1]))
		skeleton.set_bone_pose_rotation(index, skeleton.get_bone_pose_rotation(index) * turn)


func _measure(label: String) -> void:
	var skeleton: Skeleton3D = view.species.skeleton
	var baked_body: Dictionary = Baker.bake(view.species.mesh, skeleton)
	var body: PackedVector3Array = baked_body["vertices"]
	var worst := 0.0
	var where := ""
	for mesh: MeshInstance3D in view.piercing_meshes:
		var point: Dictionary = mesh.get_meta("point")
		var ids: PackedInt32Array = point["vertices"]
		var bary: Vector3 = point["baricentricas"]
		var skin := body[ids[0]] * bary.x + body[ids[1]] * bary.y + body[ids[2]] * bary.z
		var rest: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var baked: PackedVector3Array = Baker.bake(mesh, skeleton)["vertices"]
		var fit := _affine(rest, baked)
		var anchor: Vector3 = fit * (mesh.get_meta("anchor") as Vector3)
		var distance := anchor.distance_to(skin) * 1000.0
		if distance > worst:
			worst = distance
			where = mesh.name
		if mesh.get_meta("piercing")["tipo"] == "bolita":
			_sink(mesh, body, baked_body["normals"], baked, skin)
	worst_follow = maxf(worst_follow, worst)
	if worst >= FOLLOW_MM:
		print("  (%s: %.3f mm en %s)" % [label, worst, where])


## El ajuste afín rest → baked con 4 vértices bien repartidos (la pieza es rígida: todos llevan los mismos pesos).
func _affine(rest: PackedVector3Array, baked: PackedVector3Array) -> Transform3D:
	var a := 0
	var b := 0
	for i in rest.size():
		if rest[i].distance_to(rest[a]) > rest[b].distance_to(rest[a]):
			b = i
	var axis := (rest[b] - rest[a]).normalized()
	var c := 0
	for i in rest.size():
		if _off_line(rest[i] - rest[a], axis) > _off_line(rest[c] - rest[a], axis):
			c = i
	var normal := (rest[b] - rest[a]).cross(rest[c] - rest[a]).normalized()
	var d := 0
	for i in rest.size():
		if absf((rest[i] - rest[a]).dot(normal)) > absf((rest[d] - rest[a]).dot(normal)):
			d = i
	var from := Basis(rest[b] - rest[a], rest[c] - rest[a], rest[d] - rest[a])
	var to := Basis(baked[b] - baked[a], baked[c] - baked[a], baked[d] - baked[a])
	var basis := to * from.inverse()
	return Transform3D(basis, baked[a] - basis * rest[a])


func _off_line(v: Vector3, axis: Vector3) -> float:
	return (v - axis * v.dot(axis)).length()


## La distancia firmada de los vértices de la bolita al plano de la piel deformada (normal hacia fuera: como las
## normales horneadas de sus 3 vértices).
func _sink(mesh: MeshInstance3D, body: PackedVector3Array, normals: PackedVector3Array, baked: PackedVector3Array,
		skin: Vector3) -> void:
	var ids: PackedInt32Array = (mesh.get_meta("point") as Dictionary)["vertices"]
	var normal := (body[ids[1]] - body[ids[0]]).cross(body[ids[2]] - body[ids[0]]).normalized()
	if normal.dot(normals[ids[0]] + normals[ids[1]] + normals[ids[2]]) < 0.0:
		normal = -normal
	for v in baked:
		worst_sink = minf(worst_sink, (v - skin).dot(normal) * 1000.0)


func _check_weights(meshes: Array) -> void:
	var ok := not meshes.is_empty()
	for mesh: MeshInstance3D in meshes:
		var arrays: Array = mesh.mesh.surface_get_arrays(0)
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		ok = ok and weights.size() == 4 * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() and bones.size() == weights.size()
		for i in range(0, weights.size(), 4):
			var total := weights[i] + weights[i + 1] + weights[i + 2] + weights[i + 3]
			ok = ok and absf(total - 1.0) < 1e-4 and bones[i] < mesh.skin.get_bind_count()
	check("pesos: 4 como mucho y suman 1 en todas las piezas", ok)


func _check_save() -> void:
	var Preset: GDScript = load(godot_dir.path_join("addons/creador/preset.gd"))
	var Project: GDScript = load(godot_dir.path_join("addons/creador/project_file.gd"))
	var PresetFile: GDScript = load(godot_dir.path_join("app/preset_file.gd"))
	var sliders: Array = view.species.sliders
	var values: Dictionary = view.values
	var colors := {"skin_color": Color(0.9, 0.8, 0.7), "garment_color": Color(0.1, 0.2, 0.3)}
	var list: Array = Piece.clean(_test_list())
	var plain: String = Preset.to_text(Preset.to_dict("P", "humana", values, colors, true))
	check("sin piercings: el preset no lleva «piercings» (el texto de antes)", not plain.contains("piercings")
		and plain == Preset.to_text(Preset.to_dict("P", "humana", values, colors, true, {}, "clasico", {}, {}, [], {}, [])))
	var data: Dictionary = Preset.to_dict("P", "humana", values, colors, true, {}, "clasico", {}, {}, [], {}, list)
	var loaded: Dictionary = Preset.from_text(Preset.to_text(data), "humana", sliders)
	check("preset: los piercings vuelven igual", loaded["error"] == "" and loaded["piercings"] == list, str(loaded["error"]))
	check("preset sin el campo: lista vacía", Preset.from_text(plain, "humana", sliders)["piercings"] == [])
	var messy := data.duplicate(true)
	messy["piercings"] = [{"tipo": "cadena", "punto": "rodilla", "tamano": 9.0, "color": "rojo"}, 3, {"punto": "labio", "giro": 500}]
	var tolerant: Dictionary = Preset.from_dict(messy, "humana", sliders)
	check("lectura tolerante: desconocidos se conservan, números recortados, lo que no es objeto fuera", tolerant["error"] == ""
		and tolerant["piercings"].size() == 2 and tolerant["piercings"][0]["tipo"] == "cadena"
		and is_equal_approx(tolerant["piercings"][0]["tamano"], 0.03) and tolerant["piercings"][1]["giro"] == 180.0, str(tolerant.get("piercings")))
	var many := []
	for k in 15:
		many.append({"punto": "labio"})
	check("más de %d: se cortan" % Piece.MAX_PIERCINGS, Piece.clean(many).size() == Piece.MAX_PIERCINGS)
	var opened: Dictionary = Project.from_text(Project.to_text(Project.new_project("T", data)))
	var inside: Dictionary = Preset.from_dict(opened["proyecto"]["personajes"][0]["preset"], "humana", sliders) \
		if opened["error"] == "" else {"error": opened["error"]}
	check(".gmolde: los piercings vuelven igual", inside["error"] == "" and inside["piercings"] == list, str(inside["error"]))
	view.set_piercings(list)
	var text: String = PresetFile.to_text("", view, view.values)
	view.set_piercings([])
	check("quitar los piercings: sin mallas", view.piercing_meshes.is_empty()
		and view.species.skeleton.find_children("piercing_*", "", false, false).is_empty())
	var again: Dictionary = Preset.from_text(text, view.SPECIES, sliders)
	PresetFile.apply(again, view, main.editor)
	check("vista: guardar y abrir (PresetFile.apply) devuelve los piercings y sus mallas", view.piercings == list
		and view.piercing_meshes.size() == 13)
	view.set_piercings([{"tipo": "aro", "punto": "rodilla"}])
	check("punto desconocido: se guarda pero no se pinta", view.piercings.size() == 1 and view.piercing_meshes.is_empty())
	view.set_piercings([])


func _check_export() -> void:
	var plain := DIR.path_join("sin.glb")
	check("exportar sin piercings", view.export_glb(plain) == OK)
	view.set_piercings([{"tipo": "aro", "punto": "labio"}, {"tipo": "barra", "punto": "ceja_l", "espejo": true}])
	var made := DIR.path_join("con.glb")
	check("exportar con piercings", view.export_glb(made) == OK)
	view.set_piercings([])
	var again := DIR.path_join("sin_otra_vez.glb")
	view.export_glb(again)
	check("sin piercings, el .glb sale igual (tras poner y quitar)",
		FileAccess.get_file_as_bytes(plain) == FileAccess.get_file_as_bytes(again))
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var scene: Node = document.generate_scene(state) if document.append_from_file(made, state) == OK else null
	var found := {}
	for mesh: MeshInstance3D in (scene.find_children("piercing_*", "MeshInstance3D", true, false) if scene else []):
		var material := mesh.mesh.surface_get_material(0) as StandardMaterial3D
		found[String(mesh.name)] = {"skin": mesh.skin != null, "shapes": mesh.mesh.get_blend_shape_count(),
			"metal": material.metallic if material else 0.0}
	print("MEDIDA .glb: ", found)
	check("el .glb lleva piercing_1_aro, piercing_2_barra y su espejo", found.has("piercing_1_aro")
		and found.has("piercing_2_barra") and found.has("piercing_2_barra_espejo"), str(found.keys()))
	var metal := func(f: Dictionary) -> bool: return f["skin"] and f["metal"] > 0.5
	check("con piel y metálicos", not found.is_empty() and found.values().all(metal))
	check("el del labio lleva expresiones (las que mueven su punto)", found.get("piercing_1_aro", {}).get("shapes", 0) > 0)
	_check_glb_weights(scene)
	if scene:
		scene.free()


func _check_glb_weights(scene: Node) -> void:
	var ok := scene != null
	for mesh: MeshInstance3D in (scene.find_children("piercing_*", "MeshInstance3D", true, false) if scene else []):
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			ok = ok and weights.size() == 4 * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			for i in range(0, weights.size(), 4):
				ok = ok and absf(weights[i] + weights[i + 1] + weights[i + 2] + weights[i + 3] - 1.0) < 1e-3
	check(".glb: piercings con 4 influencias que suman 1", ok)


func _check_other_species() -> void:
	var source := godot_dir.path_join("datos/humana")
	var copy := OS.get_user_data_dir().path_join("prueba_piercings/otra")
	DirAccess.make_dir_recursive_absolute(copy)
	for sub in ["", "presets"]:  # como probar_carga: el manifiesto lista también los presets
		DirAccess.make_dir_recursive_absolute(copy.path_join(sub))
		for file in DirAccess.get_files_at(source.path_join(sub)):
			if file != "piercings.json" and not file.ends_with(".import"):
				DirAccess.copy_absolute(source.path_join(sub).path_join(file), copy.path_join(sub).path_join(file))
	var species = load(godot_dir.path_join("addons/creador/species_data.gd")).new()
	var error: String = species.load_folder(copy)
	var points: Array = Points.read(species.piercing_points, species.mesh.mesh.surface_get_array_len(0)) if error == "" else [null]
	var meshes: Array = Piece.build_all([{"tipo": "aro", "punto": "lobulo_l"}], species.mesh, species.skeleton, points, false) \
		if error == "" else [null]
	check("otra especie sin piercings.json: carga, sin puntos y sin mallas", error == "" and species.piercing_points.is_empty()
		and points.is_empty() and meshes.is_empty(), error)
	if species.scene:
		species.scene.free()
	for sub in ["presets", ""]:
		for file in DirAccess.get_files_at(copy.path_join(sub)):
			DirAccess.remove_absolute(copy.path_join(sub).path_join(file))
		DirAccess.remove_absolute(copy.path_join(sub))
