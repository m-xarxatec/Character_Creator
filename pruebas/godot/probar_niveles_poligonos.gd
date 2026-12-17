extends SceneTree
# D16 (ruta/pasos/D16_niveles_poligonos.md): niveles de polígonos al exportar (poly_levels.gd).
# Con el programa entero (main.gd), sin ventana: pelo, camiseta y cuernos (rígidos). En Medio, Ligero y Low-poly: el
# cuerpo y el pelo con su fracción de triángulos (±5 puntos); ojos, cuernos y camiseta (420, bajo el mínimo) intactos; pesos (máx. 4,
# suman 1); color por vértice en todos los vértices; formas VRM con su nombre y, en cada vértice que queda, el mismo
# desplazamiento que en Completo; índices dentro de la malla. Completo da el mismo .glb que siempre; Low-poly con
# «Optimizado para juego» da 1 malla. Mide triángulos, tamaño del .glb y tiempo de cada nivel.
# Estudio (vista previa de la calidad): al pasar de Completo a Ligero se vuelve a hornear con los triángulos de Ligero,
# la misma pose de la cabeza y el vivo oculto; al salir vuelve el vivo.
# Uso:
#   (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_niveles_poligonos.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')

const PIECES := [["quaternius", "hair_long"], ["overscore", "os_tank_top"], ["base", "cuernos"]]
const REDUCED := ["hair_long", "os_tank_top"]  # además del cuerpo
const KEPT := ["cuernos"]  # rígidos: no se tocan (y los ojos)
const OUT_PLAIN := "user://prueba_poligonos_normal.glb"
const OUT_FULL := "user://prueba_poligonos_completo.glb"
const OUT_LEVEL := "user://prueba_poligonos_%s.glb"
const VRM := ["happy", "angry", "sad", "surprised", "blinkLeft", "blinkRight", "aa", "ih", "ou", "ee", "oh"]
const RATIO_TOL := 0.05  # PROVISIONAL (D16): ±5 puntos sobre la fracción pedida (ficha §1)
const WEIGHT_TOL := 0.001  # la suma de los pesos (como M40)
const SHAPE_TOL := 0.00001  # metros: desplazamiento de una forma (como M40)

var failures := 0
var repo: String
var exporter
var levels


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	exporter = load(repo.path_join("godot/addons/creador/glb_exporter.gd"))
	levels = load(repo.path_join("godot/addons/creador/poly_levels.gd"))
	var main: Control = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	for piece: Array in PIECES:
		check("se pone " + piece[1], view.set_piece(piece[0], piece[1], true))
	_check_full(view)
	var full: Node3D = exporter.finish(_job(view, 1.0))
	print("  MEDIDA Completo: %d triángulos en total, .glb %d bytes" % [levels.triangles(full),
		FileAccess.get_file_as_bytes(OUT_FULL).size()])
	for level: String in ["Medio", "Ligero", "Low-poly"]:
		_check_level(view, full, level, levels.LEVELS[level])
	var full_triangles: int = levels.triangles(full)
	full.free()
	_check_game(view)
	await _check_studio(view, full_triangles)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _job(view, ratio: float, game := false) -> Dictionary:
	var job: Dictionary = view.start_export(true, false, false, false, game, ratio)
	exporter.compute_bake(job)
	exporter.after_bake(job)
	exporter.compute(job)
	return job


func _check_full(view) -> void:
	check("exportar normal", view.export_glb(OUT_PLAIN) == OK)
	check("exportar en Completo", view.finish_export(_job(view, 1.0), OUT_FULL) == OK)
	var plain := FileAccess.get_file_as_bytes(OUT_PLAIN)
	check("Completo: el mismo .glb que siempre", not plain.is_empty() and plain == FileAccess.get_file_as_bytes(OUT_FULL))


func _check_level(view, full: Node3D, level: String, ratio: float) -> void:
	var start := Time.get_ticks_msec()
	var job := _job(view, ratio)
	var reduced: Node3D = exporter.finish(job)
	var ms := Time.get_ticks_msec() - start
	var body_name: StringName = _meshes(full)[0].name
	for mesh: MeshInstance3D in _meshes(full):
		var other := reduced.find_child(String(mesh.name), true, false) as MeshInstance3D
		var share := float(_tris(other.mesh)) / _tris(mesh.mesh)
		var small: bool = _tris(mesh.mesh) < levels.MIN_TRIANGLES
		if small and REDUCED.has(String(mesh.name)):
			check("%s: %s, con menos de %d triángulos, intacta" % [level, mesh.name, levels.MIN_TRIANGLES], share == 1.0)
		elif mesh.name == body_name or REDUCED.has(String(mesh.name)):
			check("%s: %s con su fracción" % [level, mesh.name], absf(share - ratio) <= RATIO_TOL,
				"%d → %d (%.2f)" % [_tris(mesh.mesh), _tris(other.mesh), share])
		elif KEPT.has(String(mesh.name).get_slice("_", 0)) or String(mesh.name).begins_with("ojo_") or String(mesh.name).begins_with("linea"):
			check("%s: %s intacta" % [level, mesh.name], share == 1.0)
		_check_mesh(level, other)
	_check_shapes(level, _meshes(full)[0], _meshes(reduced)[0])
	var path := OUT_LEVEL % level.to_lower()
	check("%s: se escribe" % level, exporter.write(reduced, null, path) == OK)
	print("  MEDIDA %s: %d triángulos en total, .glb %d bytes, exportar en memoria %d ms" % [level,
		job.get("poly_triangles", -1), FileAccess.get_file_as_bytes(path).size(), ms])


## Índices dentro de la malla, color en todos los vértices, pesos válidos y formas del mismo tamaño.
func _check_mesh(level: String, mesh: MeshInstance3D) -> void:
	for s in mesh.mesh.get_surface_count():
		var arrays: Array = mesh.mesh.surface_get_arrays(s)
		var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var top := 0
		for i in indices:
			top = maxi(top, i)
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var bad := 0
		for v in count:
			var total := 0.0
			for k in 4:
				total += weights[4 * v + k]
			if absf(total - 1.0) > WEIGHT_TOL:
				bad += 1
		var colors: Variant = arrays[Mesh.ARRAY_COLOR]
		var shapes_ok := mesh.mesh.surface_get_blend_shape_arrays(s).all(func(shape: Array) -> bool:
			return (shape[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == count)
		check("%s: %s[%d] índices, 4 pesos que suman 1, color y formas" % [level, mesh.name, s],
			top < count and weights.size() == 4 * count and bad == 0
			and (colors == null or (colors as PackedColorArray).size() == count) and shapes_ok,
			"índice mayor %d de %d, pesos mal %d" % [top, count, bad])


## Cuerpo: formas VRM presentes y, en cada vértice que queda, el mismo desplazamiento que en Completo.
func _check_shapes(level: String, full: MeshInstance3D, reduced: MeshInstance3D) -> void:
	var names := []
	for b in reduced.mesh.get_blend_shape_count():
		names.append(String(reduced.mesh.get_blend_shape_name(b)))
	check("%s: formas VRM en el cuerpo" % level, VRM.all(func(n: String) -> bool: return names.has(n)), str(names))
	var shape := names.find("aa")
	if shape < 0:
		return
	var deltas := {}  # posición y UV del vértice → desplazamiento de «aa», en Completo
	var a := full.mesh.surface_get_arrays(0)
	var a_shape: PackedVector3Array = full.mesh.surface_get_blend_shape_arrays(0)[shape][Mesh.ARRAY_VERTEX]
	for v in a_shape.size():
		deltas[_key(a, v)] = a_shape[v] - a[Mesh.ARRAY_VERTEX][v]
	var b := reduced.mesh.surface_get_arrays(0)
	var b_shape: PackedVector3Array = reduced.mesh.surface_get_blend_shape_arrays(0)[shape][Mesh.ARRAY_VERTEX]
	var wrong := 0
	var moving := 0
	for v in b_shape.size():
		var delta: Vector3 = b_shape[v] - b[Mesh.ARRAY_VERTEX][v]
		moving += 1 if delta.length() > SHAPE_TOL else 0
		if not deltas.has(_key(b, v)) or (deltas[_key(b, v)] - delta).length() > SHAPE_TOL:
			wrong += 1
	check("%s: «aa» mueve lo mismo en cada vértice que queda" % level, wrong == 0 and moving > 0,
		"%d distintos de %d; %d se mueven" % [wrong, b_shape.size(), moving])


func _check_studio(view, full_triangles: int) -> void:
	var studio = load(repo.path_join("godot/app/studio_view.gd")).new()
	check("estudio: entra", studio.enter(view) == OK)
	check("estudio en Completo: todos los triángulos", studio.triangles == full_triangles,
		"%d de %d" % [studio.triangles, full_triangles])
	var head: int = studio.skeleton.find_bone("Head")
	studio.skeleton.set_bone_pose_rotation(head, Quaternion(Vector3.UP, 0.6))
	var before: Basis = studio.skeleton.get_bone_global_pose(head).basis
	var start := Time.get_ticks_msec()
	studio.set_poly_ratio(levels.LEVELS["Ligero"])
	var error: Error = await studio.entered
	print("  MEDIDA estudio: cambiar a Ligero %d ms" % (Time.get_ticks_msec() - start))
	var share := float(studio.triangles) / full_triangles
	check("estudio en Ligero: se vuelve a hornear con menos triángulos", error == OK and studio.character != null
		and share < 0.5, "%d (%.2f)" % [studio.triangles, share])
	var after: Basis = studio.skeleton.get_bone_global_pose(head).basis if studio.skeleton != null else Basis()
	check("estudio en Ligero: la misma pose de la cabeza", (after.x - before.x).length() < 0.001
		and (after.z - before.z).length() < 0.001)
	check("estudio en Ligero: el vivo sigue oculto", not view.species.scene.visible)
	studio.leave()
	check("estudio: al salir vuelve el vivo", view.species.scene.visible)


func _check_game(view) -> void:
	var path := OUT_LEVEL % "juego"
	check("Low-poly y optimizado: se exporta", view.finish_export(_job(view, 0.1, true), path) == OK)
	var gltf: Dictionary = JSON.parse_string(_json_text(path))
	check("Low-poly y optimizado: 1 malla", gltf != null and (gltf["meshes"] as Array).size() == 1)


func _meshes(character: Node3D) -> Array:
	return character.find_children("*", "MeshInstance3D", true, false)


func _tris(mesh: Mesh) -> int:
	var total := 0
	for s in mesh.get_surface_count():
		total += (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return total


func _key(arrays: Array, v: int) -> String:
	return "%s|%s" % [arrays[Mesh.ARRAY_VERTEX][v], arrays[Mesh.ARRAY_TEX_UV][v]]


## El JSON de un .glb (primer bloque).
func _json_text(path: String) -> String:
	var bytes := FileAccess.get_file_as_bytes(path)
	var length := bytes.decode_u32(12)
	return bytes.slice(20, 20 + length).get_string_from_utf8()
