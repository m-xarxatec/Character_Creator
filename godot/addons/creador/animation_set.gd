class_name AnimationSet
extends RefCounted
## Carga un juego de animaciones de datos/animaciones/ (ver datos/FORMATO.md): un .json con los clips y la tabla
## de huesos, y un .glb con el esqueleto animado (la fuente).
##
## Uso:
##   var animations := AnimationSet.new()
##   if animations.load_file("…/datos/animaciones/humanoide.json"): push_error(animations.error)
##   else: add_child(animations.scene)        # el reproductor necesita estar en el árbol; la escena no se ve
##   animations.play("caminar")               # id del clip; siempre en bucle (son animaciones de prueba)
##   animations.seek(0.5)                     # o animations.advance(delta) en cada fotograma
##   animations.pose_turns("sentadilla")      # giros de una pose fija, para StaticPose ({} si no existe)
##   animations.add_clips("mis_clips.glb")    # M31: añade los clips de un .glb/.gltf humanoide; devuelve "" o el error
## La fuente no se muestra (se le quita la malla). Para pasar su pose a un personaje: PoseRetarget.
## Abre el .glb con GLTFDocument (en tiempo de ejecución): vale en el editor y dentro de un juego.

const VERSION := 1
const CORE_BONES := ["Hips", "Spine", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm",
	"RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]  # M31
const REST_DEG := 25.0  # M31, PROVISIONAL: lo que puede apartarse un hueso principal del reposo de la fuente

var error := ""
var scene: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var clips: Array  ## [{id, nombre, animation}], en el orden del archivo
var poses: Array  ## [{id, nombre, bones: {hueso: [x, y, z] en grados}}]: poses fijas (paso 5.2)
var feet: Array  ## huesos del personaje que se apoyan en el suelo
var bones: Dictionary  ## hueso del personaje → hueso de la fuente
var hips: String  ## hueso del personaje que además se desplaza


## Devuelve el error ("" si todo va bien); también queda en error.
func load_file(path: String) -> String:
	error = _load(path)
	if error and scene:
		scene.free()
		scene = null
	return error


func clip_ids() -> Array:
	return clips.map(func(clip: Dictionary) -> String: return clip["id"])


## Clips y poses juntos, en el orden de la lista del editor: [{id, nombre}].
func entries() -> Array:
	return (clips + poses).map(func(entry: Dictionary) -> Dictionary: return {"id": entry["id"], "nombre": entry["nombre"]})


func pose_turns(id: String) -> Dictionary:
	for pose: Dictionary in poses:
		if pose["id"] == id:
			return pose["bones"]
	return {}


## Pone el clip en su primer fotograma. Devuelve false si no existe.
func play(id: String) -> bool:
	for clip: Dictionary in clips:
		if clip["id"] == id:
			player.play(clip["animation"])
			seek(0.0)
			return true
	return false


func length() -> float:
	return player.current_animation_length


func seek(seconds: float) -> void:
	player.seek(fposmod(seconds, length()))
	player.advance(0.0)  # en modo manual, seek no mueve los huesos hasta avanzar


func advance(delta: float) -> void:
	player.advance(delta)


## M31: añade a la lista los clips de otro .glb/.gltf (solo glTF: sin dependencias nuevas). Sus huesos deben llamarse
## como los del personaje (Hips, LeftUpperArm…) o como los de la fuente, y su reposo ser una pose T parecida (si no, los carga con un aviso en warning). Los
## clips se copian aquí con los huesos renombrados y las posiciones a escala; no cambia nada si hay error.
## Devuelve "" o el error; los clips añadidos se cuentan en added.
func add_clips(path: String) -> String:
	added = 0
	warning = ""
	if player == null:
		return "No hay animaciones cargadas"
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return "No se puede abrir %s (solo se admiten .glb y .gltf)" % path
	var other := document.generate_scene(state)
	if other == null:
		return "No se puede leer " + path
	var error := _import_clips(other)
	other.free()
	return error


var added := 0  ## clips que añadió el último add_clips
var warning := ""  ## M31b: aviso del último add_clips que cargó bien ("" si no hay)


func _import_clips(other: Node) -> String:
	var skeletons := other.find_children("*", "Skeleton3D", true, false)
	var players := other.find_children("*", "AnimationPlayer", true, false)
	if skeletons.size() != 1:
		return "No es un personaje humanoide: se esperaba un esqueleto y hay %d" % skeletons.size()
	if players.is_empty():
		return "El archivo no trae animaciones"
	var source: Skeleton3D = skeletons[0]
	var names := {}  # hueso del archivo → hueso de la fuente
	for bone in source.get_bone_count():
		var name := source.get_bone_name(bone)
		if skeleton.find_bone(name) >= 0:
			names[name] = name
		elif bones.has(name):
			names[name] = bones[name]
	var missing := []
	for bone: String in CORE_BONES:
		if not bones.has(bone) or not names.values().has(bones[bone]):
			missing.append(bone)
	if not missing.is_empty():
		return "No es un esqueleto humanoide: faltan huesos como %s (se esperan nombres como Hips, LeftUpperArm…)" % ", ".join(missing.slice(0, 4))
	var bad := _rest_mismatch(source, names)
	if bad != "":  # M31b: avisa, no rechaza
		warning = "El reposo no es una pose T (el hueso %s está girado): puede verse torcido" % bad
	var base := player.get_node(player.root_node)
	var prefix := String(base.get_path_to(skeleton))
	var ratio := 1.0
	var hips_name: String = bones[hips]
	if source.find_bone(hips_name) >= 0 and source.get_bone_rest(source.find_bone(hips_name)).origin.y > 0.0:
		ratio = skeleton.get_bone_rest(skeleton.find_bone(hips_name)).origin.y / source.get_bone_rest(source.find_bone(hips_name)).origin.y
	var library := player.get_animation_library("")
	var found := []
	for other_player: AnimationPlayer in players:
		for animation_name in other_player.get_animation_list():
			if animation_name == "RESET":
				continue
			var animation := _convert(other_player.get_animation(animation_name), names, prefix, ratio)
			if animation != null:
				found.append([String(animation_name), animation])
	if found.is_empty():
		return "El archivo no trae animaciones de esqueleto que se puedan usar"
	for item: Array in found:
		var key := "usuario_" + String(item[0])
		while library.has_animation(key):
			key += "_2"
		library.add_animation(key, item[1])
		clips.append({"id": key, "nombre": String(item[0]).replace("_", " "), "animation": key})
		added += 1
	return ""


## Nombre del primer hueso principal cuyo giro global de reposo se aparta más de REST_DEG del de la fuente, o "".
func _rest_mismatch(other: Skeleton3D, names: Dictionary) -> String:
	for bone: String in CORE_BONES:
		var mine := skeleton.find_bone(bones[bone])
		var theirs := -1
		for name: String in names:
			if names[name] == bones[bone]:
				theirs = other.find_bone(name)
		var a := other.get_bone_global_rest(theirs).basis.get_rotation_quaternion()
		var b := skeleton.get_bone_global_rest(mine).basis.get_rotation_quaternion()
		if rad_to_deg(a.angle_to(b)) > REST_DEG:
			return bone
	return ""


func _convert(from: Animation, names: Dictionary, prefix: String, ratio: float) -> Animation:
	var out: Animation = from.duplicate()
	for track in range(out.get_track_count() - 1, -1, -1):
		var type := out.track_get_type(track)
		var path := out.track_get_path(track)
		var bone := String(path.get_concatenated_subnames())
		if not [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D].has(type) or not names.has(bone):
			out.remove_track(track)
			continue
		out.track_set_path(track, NodePath(prefix + ":" + String(names[bone])))
		if type == Animation.TYPE_POSITION_3D:
			for key in out.track_get_key_count(track):
				out.track_set_key_value(track, key, out.track_get_key_value(track, key) * ratio)
	if out.get_track_count() == 0 or out.length <= 0.0:
		return null
	out.loop_mode = Animation.LOOP_LINEAR
	return out


func _load(path: String) -> String:
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text) if text else null
	if typeof(data) != TYPE_DICTIONARY:
		return "No se puede leer " + path
	if data.get("version") != float(VERSION):
		return "Versión %s de animaciones; se esperaba %d" % [data.get("version"), VERSION]
	var glb := path.get_base_dir().path_join(data["file"])
	if FileAccess.get_sha256(glb) != data["sha256"]:
		return "El sha256 de %s no coincide" % data["file"]
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(glb, state) != OK:
		return "No se puede abrir " + glb
	scene = document.generate_scene(state)
	var skeletons := scene.find_children("*", "Skeleton3D", true, false)
	var players := scene.find_children("*", "AnimationPlayer", true, false)
	if skeletons.size() != 1 or players.size() != 1:
		return "%s debe tener un esqueleto y un reproductor" % data["file"]
	skeleton = skeletons[0]
	player = players[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL  # avanza quien lo usa
	for mesh: Node in scene.find_children("*", "MeshInstance3D", true, false):
		mesh.free()
	clips = data["clips"]
	bones = data["bones"]
	poses = data.get("poses", [])
	feet = data.get("feet", [])
	hips = data["hips"]
	for clip: Dictionary in clips:
		if not player.has_animation(clip["animation"]):
			return "Falta la animación %s en %s" % [clip["animation"], data["file"]]
		player.get_animation(clip["animation"]).loop_mode = Animation.LOOP_LINEAR
	for bone: String in bones:
		if skeleton.find_bone(bones[bone]) < 0:
			return "Falta el hueso %s en %s" % [bones[bone], data["file"]]
	return ""
