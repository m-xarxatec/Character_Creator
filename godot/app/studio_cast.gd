extends RefCounted
# M53 (ficha ruta/pasos/M53_escena_estudio.md): otros personajes en el estudio, traídos de un proyecto .gmolde.
# Para hornearlo, el personaje vivo pasa un momento a ser el del archivo y vuelve igual (preset, valores y piezas,
# como Deshacer, M16), todo seguido: la ventana no llega a enseñarlo. No toca el editor ni el archivo.
# Viven solo mientras se está en el estudio: clear() al salir (son pesados).
# D2c (ficha ruta/pasos/D2c_piercings_estudio.md): el traído lleva sus piercings; el vivo vuelve con los suyos.
# Uso (studio_view.gd y studio_panel.gd):
#   var cast := StudioCast.new()
#   var result := cast.add("user://proyectos/amiga.gmolde", body_view, studio.skeleton)   # {error, avisos}; pose del principal
#   cast.move(0, 1.2, 0.0); cast.turn(0, -30.0)       # metros (x, z) y grados alrededor de Y
#   cast.copy_pose(0, studio.skeleton)                # la pose del principal
#   cast.remove(0); cast.clear()

const ProjectIO := preload("project_io.gd")
const PresetFile := preload("preset_file.gd")
const Preset := preload("../addons/creador/preset.gd")
const EyeStyle := preload("../addons/creador/eye_style.gd")
const GlbExporter := preload("../addons/creador/glb_exporter.gd")
const WorldPose := preload("../addons/creador/world_pose.gd")
const Platform := preload("platform.gd")
const MAX_EXTRA := {Platform.PC: 3, Platform.ANDROID: 1}  # PROVISIONAL (M53): además del principal; ver MEDIDA de la prueba
const SPACING := 0.9  # metros entre un personaje y el siguiente, alternando lados

var entries: Array[Dictionary] = []  # {"name", "node", "skeleton", "hair", "axes", "x", "z", "turn"}
var holder: Node3D


static func max_extra() -> int:
	return MAX_EXTRA.get(Platform.current(), MAX_EXTRA[Platform.ANDROID])


## Trae el primer personaje del proyecto, horneado y pintado como el principal, con la pose de pose_from. Avisos de
## lo que no se pudo poner (piezas que faltan…).
func add(path: String, view: SubViewportContainer, pose_from: Skeleton3D) -> Dictionary:
	if entries.size() >= max_extra():
		return {"error": "como mucho %d personajes más" % max_extra(), "avisos": []}
	var loaded := ProjectIO.read(path, view)
	if loaded["error"] != "":
		return {"error": loaded["error"], "avisos": []}
	var before := _snapshot(view)
	var project: Dictionary = loaded["proyecto"]
	_put(view, loaded["preset"], loaded["preset"]["valores"])
	var warnings: Array[String] = []
	warnings.assign(loaded["avisos"])
	warnings.append_array(ProjectIO.wear_pieces(view, project["personajes"][0]["piezas"], project.get("materiales", []),
		loaded["preset"].get("material_piel", "")))  # M75
	var entry := _bake(view)
	_restore(view, before)
	if entry.is_empty():
		return {"error": "no se pudo preparar el personaje", "avisos": warnings}
	var n := entries.size()
	entry["name"] = String(project.get("nombre", "")).strip_edges()
	if entry["name"] == "":
		entry["name"] = path.get_file().get_basename()
	entries.append(entry)
	move(n, SPACING * (floorf(n / 2.0) + 1.0) * (1.0 if n % 2 == 0 else -1.0), 0.0)
	copy_pose(n, pose_from)
	return {"error": "", "avisos": warnings}


func remove(i: int) -> void:
	if i < 0 or i >= entries.size():
		return
	entries[i]["node"].free()
	entries.remove_at(i)


func clear() -> void:
	if holder != null:
		holder.free()
	holder = null
	entries.clear()


func move(i: int, x: float, z: float) -> void:
	entries[i]["x"] = x
	entries[i]["z"] = z
	_place(entries[i])


func turn(i: int, degrees: float) -> void:
	entries[i]["turn"] = degrees
	_place(entries[i])


## La pose de source (el principal), con WorldPose.copy: mismos huesos y reposo en T.
func copy_pose(i: int, source: Skeleton3D) -> void:
	if source != null:
		WorldPose.copy(source, entries[i]["skeleton"])
	_follow(entries[i])


func _place(entry: Dictionary) -> void:
	var node: Node3D = entry["node"]
	node.position = Vector3(entry["x"], 0.0, entry["z"])
	node.rotation_degrees = Vector3(0.0, entry["turn"], 0.0)
	_follow(entry)


static func _follow(entry: Dictionary) -> void:
	preload("studio_view.gd").follow(entry["hair"], entry["skeleton"], entry["axes"])


## Hornea el personaje que tiene ahora la vista (como el estudio, sin la caché de estilo del principal) y lo pinta con
## su acabado. Va a la vista antes de volver al principal: los materiales y los ejes de la cabeza son los suyos.
func _bake(view: SubViewportContainer) -> Dictionary:
	var StudioView := preload("studio_view.gd")
	var job: Dictionary = StudioView.start_job(view, false)
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	GlbExporter.compute(job)
	var baked: Node3D = GlbExporter.finish(job)
	if baked == null:
		return {}
	if holder == null:
		holder = Node3D.new()
		holder.name = "personajes_estudio"
		view.viewport.add_child(holder)
	var hair := StudioView.paint(view, baked)
	holder.add_child(baked)
	var skeleton: Skeleton3D = baked.find_children("*", "Skeleton3D", true, false)[0]
	return {"node": baked, "skeleton": skeleton, "hair": hair, "x": 0.0, "z": 0.0, "turn": 0.0,
		"axes": StudioView.head_axes_of(view.species.skeleton, skeleton)}


## Lo justo para dejar la vista como estaba: el preset (aspecto y ojos), los valores (la misma referencia) y las piezas.
static func _snapshot(view: SubViewportContainer) -> Dictionary:
	var preset := Preset.from_dict(PresetFile.to_dict("", view, view.values), view.SPECIES, view.species.sliders)
	return {"preset": preset, "values": view.values, "pieces": ProjectIO.undo_state(view),
		"unbuilt": view.get_meta("unbuilt_pieces") if view.has_meta("unbuilt_pieces") else null}


static func _restore(view: SubViewportContainer, before: Dictionary) -> void:
	_put(view, before["preset"], before["values"])
	ProjectIO.wear_state(view, before["pieces"])
	if before["unbuilt"] == null:
		view.remove_meta("unbuilt_pieces")
	else:
		view.set_meta("unbuilt_pieces", before["unbuilt"])


## Lo que hace PresetFile.apply, sin el editor (sus valores no cambian): estilo, aspecto, ojos, piercings, líneas y
## valores.
static func _put(view: SubViewportContainer, preset: Dictionary, values: Dictionary) -> void:
	view.set_style_name(preset.get("estilo", "clasico"))
	Preset.apply_look(view.species.mesh, preset)
	EyeStyle.apply_style(view.eyes, preset.get("ojos", {}))
	view.set_piercings(preset.get("piercings", []))  # D2c: antes de set_values, que los recoloca
	view.sync_lines()
	view.set_values(values)
