class_name ExportScene
extends RefCounted
## Paso F40 (ficha `ruta/pasos/F40_escena_godot.md`): junto a heroe.glb y heroe.tres sale siempre heroe.tscn, lista
## para «play» en un proyecto vacío: hereda del .glb (ruta relativa), pone el .tres al cuerpo y lleva el
## AnimationPlayer «Animacion» con el primer clip del juego de animaciones (Reposo en la humana) horneado y en autoplay.
## Con peinado con cadenas, también el simulador del pelo (HairScene, F33b); D6a: y los de las piezas con cadenas
## («more», también de HairScene). El .glb no cambia.
## Uso (body_view.gd):
##   var scene := ExportScene.read(character, animations, limits)   # tras GlbExporter.finish (y HairScene.measure),
##                                                                   # antes de write; animations: AnimationSet o null
##   GlbExporter.write(character, toon, "…/heroe.glb")
##   ExportScene.save("…/heroe.glb", scene, HairScene.prepare(copy) if copy else null)
## Script incrustado SETUP (como MOUNT: viaja en la .tscn, sin el addon): en _ready pone el material al cuerpo y apunta
## la animación al esqueleto que haya (con BoneMap, Godot lo renombra a GeneralSkeleton). En el editor de Godot, sin
## jugar, el cuerpo se ve sin el toon (no es @tool).
## F123 (ficha `ruta/pasos/F123_cadera_exportada.md`): el clip lleva también la posición de `Hips` (en metros, la de
## PoseRetarget con los pies al suelo de D9). Godot multiplica las pistas de posición por Skeleton3D.motion_scale (con
## BoneMap no es 1): SETUP las divide por él al empezar, una sola vez por animación (meta «gm_motion_scale»).
## D29 (ficha `ruta/pasos/D29_cabeza_en_el_juego.md`): si el .tres tiene la sombra de cara limpia (face_sdf > 0), SETUP
## pone cada fotograma hair_head desde el hueso Head, con la cuenta de BodyView.head_of copiada y los ejes de la cabeza
## del editor (head_axes, de read con el esqueleto del editor).
## D29b (ficha `ruta/pasos/D29b_pelo_toon_juego.md`): con peinado, su material toon del editor (hair_of, shaders
## incrustados) sale en <nombre>_pelo.tres; SETUP lo pone a la malla del pelo y le da hair_head cada fotograma (la banda
## sigue a la cabeza). En ese .tres, las mechas (M22) salen del color por vértice del .glb (allí no hay UV2). El .glb no
## cambia; sin peinado, todo como antes.
## D11a (ficha `ruta/pasos/D11_hombro_brazo_arriba.md`): cada fotograma, SETUP pone los pesos de las formas correctivas
## del hombro (corr_shoulder_*) con la cuenta de ShoulderCorrectives.weights_of copiada (deben dar lo mismo).
## M40b2 (ficha `ruta/pasos/M40b2_toon_malla_junta.md`): con «Optimizado para juego», scene["atlas"] = true: el .tres es
## el de GameToon y SETUP le pone (a él y a su contorno) la textura de color del material del .glb en base_tex.

const PoseRetarget := preload("pose_retarget.gd")
const TEMP := "user://escena_exportada.tscn"
const FPS := 30.0
const PLAYER := "Animacion"
const SETUP := """extends AnimationPlayer
## GameMolde (MIT): pone el material toon al cuerpo y anima el esqueleto, se llame como se llame (BoneMap).

@export var material: Material
@export var body := ''
@export var head_axes := Basis()  # D29: ejes de la cabeza del editor respecto al hueso Head
@export var head_up := 0.075  # D29: centro de la cabeza, en metros a lo largo del hueso Head
@export var hair_material: Material  # D29b: el toon del pelo (<nombre>_pelo.tres)
@export var hair := ''  # D29b: la malla del pelo
@export var atlas := false  # M40b2: base_tex = la textura de color del .glb (malla junta)

var _skeleton: Skeleton3D
var _head := -1
var _corrected: Array[MeshInstance3D] = []  # D11a: mallas con formas correctivas del hombro


func _ready() -> void:
	var mesh := get_parent().find_child(body, true, false) as MeshInstance3D
	if mesh != null:
		if atlas:
			_use_atlas(mesh)
		mesh.material_override = material
	var hair_mesh := get_parent().find_child(hair, true, false) as MeshInstance3D if hair != '' else null
	if hair_mesh != null:
		hair_mesh.material_override = hair_material
	var skeletons := get_parent().find_children('*', 'Skeleton3D', true, false)
	if not skeletons.is_empty():
		root_node = get_path_to(skeletons[0])
		_skeleton = skeletons[0]
		_head = _skeleton.find_bone('Head')
		_undo_motion_scale(_skeleton.motion_scale)
		for item in _skeleton.find_children('*', 'MeshInstance3D', true, false):
			if item.mesh != null and item.find_blend_shape_by_name('corr_shoulder_up_r') >= 0:
				_corrected.append(item)


## M40b2: la textura de color del .glb, en el material y en su contorno (antes del override).
func _use_atlas(mesh: MeshInstance3D) -> void:
	var source := mesh.get_active_material(0) as BaseMaterial3D
	var pass_material := material as ShaderMaterial
	while source != null and pass_material != null:
		pass_material.set_shader_parameter('base_tex', source.albedo_texture)
		pass_material = pass_material.next_pass as ShaderMaterial


## F123: la posición de la cadera va en metros; Godot la multiplicará por motion_scale. Una vez por animación (compartida
## entre las copias de la escena).
func _undo_motion_scale(scale: float) -> void:
	if scale <= 0.0:
		return
	for name in get_animation_list():
		var animation := get_animation(name)
		var done: float = animation.get_meta('gm_motion_scale', 1.0)
		if is_equal_approx(done, scale):
			continue
		for track in animation.get_track_count():
			if animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
				for key in animation.track_get_key_count(track):
					animation.track_set_key_value(track, key, animation.track_get_key_value(track, key) * done / scale)
		animation.set_meta('gm_motion_scale', scale)


## D29: la sombra de cara limpia sigue a la cabeza (como en el editor): mundo → cabeza, con origen en su centro.
## D29b: y la banda del pelo.
func _process(_delta: float) -> void:
	if not _corrected.is_empty():  # D11a
		var values := shoulder_weights(_skeleton)
		for item in _corrected:
			for name in values:
				item.set_blend_shape_value(item.find_blend_shape_by_name(name), values[name])
	var shader := material as ShaderMaterial
	var face: bool = shader != null and shader.get_shader_parameter('face_sdf') is float \
			and shader.get_shader_parameter('face_sdf') > 0.0
	var band := hair_material as ShaderMaterial
	if _head < 0 or (not face and band == null):
		return
	var pose := _skeleton.global_transform * _skeleton.get_bone_global_pose(_head) * Transform3D(head_axes)
	var head := pose.translated_local(Vector3(0, head_up, 0)).affine_inverse()
	if face:
		shader.set_shader_parameter('hair_head', head)
	if band != null:
		band.set_shader_parameter('hair_head', head)


## D11a: copia de ShoulderCorrectives.weights_of (pesos de las formas corr_shoulder_*, de 0 a 1).
static func shoulder_weights(skeleton: Skeleton3D) -> Dictionary:
	var out := {}
	var chest := skeleton.find_bone('UpperChest')
	if chest < 0:
		return out
	var chest_rest := skeleton.get_bone_global_rest(chest).basis.orthonormalized()
	var chest_pose := _pose_of(skeleton, chest).basis.orthonormalized()
	var sides := {'r': ['RightUpperArm', 'RightLowerArm'], 'l': ['LeftUpperArm', 'LeftLowerArm']}
	var poses := {'up': Vector3.UP, 'down': Vector3.DOWN, 'forward': Vector3.BACK}
	for side in sides:
		var arm := skeleton.find_bone(sides[side][0])
		var elbow := skeleton.find_bone(sides[side][1])
		if arm < 0 or elbow < 0:
			continue
		var rest_dir: Vector3 = chest_rest.inverse() * (skeleton.get_bone_global_rest(elbow).origin
			- skeleton.get_bone_global_rest(arm).origin).normalized()
		var dir: Vector3 = chest_pose.inverse() * (_pose_of(skeleton, elbow).origin - _pose_of(skeleton, arm).origin).normalized()
		for pose in poses:
			var target: Vector3 = chest_rest.inverse() * (poses[pose] as Vector3)
			var span := minf(rest_dir.angle_to(target), deg_to_rad(90.0))
			var progress := clampf((rest_dir.angle_to(target) - dir.angle_to(target)) / span, 0.0, 1.0) if span > 0.01 else 0.0
			out['corr_shoulder_%s_%s' % [pose, side]] = progress * progress if progress > 0.001 else 0.0
	return out


static func _pose_of(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var pose := skeleton.get_bone_pose(bone)
	var parent := skeleton.get_bone_parent(bone)
	while parent >= 0:
		pose = skeleton.get_bone_pose(parent) * pose
		parent = skeleton.get_bone_parent(parent)
	return pose
"""

## D29b: en el .glb el pelo no lleva UV2; las mechas (M22) van pintadas en su color por vértice (HairColors.paint).
const HAIR_MIX := "mix(color, hair2_color * texture(base_tex, UV).rgb, hair2_amount(UV2))"
const HAIR_PAINTED := "COLOR.rgb * texture(base_tex, UV).rgb"


## Lo que la escena necesita del personaje exportado: el nombre del cuerpo (primer hijo del esqueleto), el del esqueleto
## y el primer clip horneado (null sin juego de animaciones). No toca el personaje; el juego de animaciones queda como estaba.
## D29: live, el esqueleto del editor (sus ejes de la cabeza van en la escena; sin él, la identidad); head_up, el centro.
## D29b: hair, el de hair_of ({} sin peinado).
static func read(character: Node3D, animations, limits: Dictionary, live: Skeleton3D = null, head_up := 0.075,
		hair := {}) -> Dictionary:
	var skeleton: Skeleton3D = character.find_children("*", "Skeleton3D", true, false)[0]
	var scene := {"body": String(skeleton.get_child(0).name), "skeleton": String(skeleton.name), "animation": null,
		"head_axes": head_axes(live, skeleton, character) if live != null else Basis(), "head_up": head_up, "hair": hair}
	if animations != null and not animations.clips.is_empty():
		var copy := skeleton.duplicate() as Skeleton3D  # el personaje no entra en el árbol: si entra, el .glb cambia
		for child in copy.get_children():
			copy.remove_child(child)
			child.free()
		# la copia no entra en el árbol (F66: en plena _ready de la ventana la raíz está ocupada y add_child falla)
		scene["animation"] = _bake(copy, animations, limits)
		copy.free()
	return scene


## D29b: {"name", "material"} del peinado del editor: una copia de su material para un juego sin el addon (shaders
## incrustados, sin unlit ni hair_head, con su contorno). Leerlo al empezar a exportar, como el resto del personaje.
static func hair_of(mesh: MeshInstance3D) -> Dictionary:
	var material := mesh.material_override as ShaderMaterial
	if material == null:
		return {}
	var copy := _standalone(material)
	copy.set_shader_parameter("unlit", false)
	copy.shader.code = copy.shader.code.replace(HAIR_MIX, HAIR_PAINTED)
	if material.has_meta("outline"):
		copy.next_pass = _standalone(material.get_meta("outline"))
	return {"name": String(mesh.name), "material": copy}


## D29b: shader (una copia sin ruta: va dentro del .tres) y parámetros en un material nuevo. Sin duplicate(): borra
## hair_head del original (StudioView._clone).
static func _standalone(material: ShaderMaterial) -> ShaderMaterial:
	var copy := ShaderMaterial.new()
	copy.shader = Shader.new()
	copy.shader.code = material.shader.code
	for uniform: Dictionary in material.shader.get_shader_uniform_list():
		var value: Variant = material.get_shader_parameter(uniform["name"])
		if value != null and uniform["name"] != "hair_head":
			copy.set_shader_parameter(uniform["name"], value)
	return copy


## D29: los ejes del hueso Head del editor (con la escala de sus Proporciones, en el mundo) respecto a los del horneado
## (en reposo, dentro de su personaje top, que no está en el árbol), como StudioView.head_axes_of.
static func head_axes(live: Skeleton3D, baked: Skeleton3D, top: Node3D) -> Basis:
	var basis := Basis.IDENTITY
	var bone := live.find_bone("Head")
	while bone >= 0:
		basis = live.get_bone_rest(bone).basis.scaled_local(live.get_bone_pose_scale(bone)) * basis
		bone = live.get_bone_parent(bone)
	var inside := Basis.IDENTITY  # el esqueleto horneado dentro de su personaje
	var node: Node = baked
	while node != null and node != top:
		inside = (node as Node3D).basis * inside if node is Node3D else inside
		node = node.get_parent()
	var head := inside * baked.get_bone_global_rest(baked.find_bone("Head")).basis
	return head.inverse() * live.global_basis * basis


## El primer clip, pasado al esqueleto (una copia, en pose T) fotograma a fotograma: una pista de giro por hueso con pareja
## y, F123, la de posición de la cadera.
static func _bake(skeleton: Skeleton3D, animations, limits: Dictionary) -> Animation:
	var playing: StringName = animations.player.current_animation
	var at: float = animations.player.current_animation_position if playing != &"" else 0.0
	var retarget := PoseRetarget.new(animations.skeleton, skeleton, animations.bones, animations.hips)
	retarget.limits = limits
	retarget.capture()
	var clip: Dictionary = animations.clips[0]
	animations.play(clip["id"])
	var animation := Animation.new()
	animation.resource_name = clip["id"]
	animation.length = animations.length()
	animation.loop_mode = Animation.LOOP_LINEAR
	var tracks := {}
	for bone in retarget.pairs.size():
		if retarget.pairs[bone] >= 0:
			tracks[bone] = animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(tracks[bone], NodePath(".:" + skeleton.get_bone_name(bone)))
	var hips := -1  # F123: y la posición de la cadera
	if retarget.hips >= 0 and retarget.pairs[retarget.hips] >= 0:
		hips = animation.add_track(Animation.TYPE_POSITION_3D)
		animation.track_set_path(hips, NodePath(".:" + skeleton.get_bone_name(retarget.hips)))
	var frames := ceili(animation.length * FPS)
	for frame in frames + 1:
		var time := minf(frame / FPS, animation.length)
		animations.seek(time)  # en animation.length vuelve al primero: el bucle cierra
		retarget.apply()
		for bone: int in tracks:
			animation.rotation_track_insert_key(tracks[bone], time, skeleton.get_bone_pose_rotation(bone))
		if hips >= 0:
			animation.position_track_insert_key(hips, time, skeleton.get_bone_pose_position(retarget.hips))
	if playing != &"":
		animations.player.play(playing)
		animations.seek(at)
	else:
		animations.player.stop()
	return animation


## Escribe <glb sin extensión>.tscn: hereda del .glb y lleva, en la raíz, el simulador del pelo (si hay) y, si scene
## no está vacío, «Animacion» con el .tres y el clip. Rutas relativas, sin «\» ni unique_id.
## D29b: con peinado (scene["hair"]), también <nombre>_pelo.tres, puesto en «Animacion».
static func save(glb_path: String, scene: Dictionary, hair: SpringBoneSimulator3D, more: Array = []) -> Error:
	var name := glb_path.get_file().get_basename()
	var top := Node3D.new()
	top.name = name
	var simulators := ([hair] if hair else []) + more
	for simulator: SpringBoneSimulator3D in simulators:
		top.add_child(simulator)
	if not scene.is_empty():
		top.add_child(_player(scene))
	_own(top, top)
	var packed := PackedScene.new()
	var error := packed.pack(top)
	if error == OK:
		error = ResourceSaver.save(packed, TEMP)
	for simulator: SpringBoneSimulator3D in simulators:
		top.remove_child(simulator)
	top.free()
	var hair_toon: Dictionary = scene.get("hair", {})
	if error == OK and not hair_toon.is_empty():
		error = ResourceSaver.save(hair_toon["material"], glb_path.get_basename() + "_pelo.tres")
	if error != OK:
		return error
	var text := FileAccess.get_file_as_string(TEMP)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
	var body := text.substr(text.find("\n[")).strip_edges()  # sin la cabecera [gd_scene …]
	# sin unique_id ni índices de hueso: al leer el .glb, Godot ordena los huesos de otra forma (se resuelven por nombre)
	body = RegEx.create_from_string("( unique_id=\\d+|\\n(settings/\\d+/root_|settings/\\d+/end_)?bone = -?\\d+)").sub(body, "", true)
	body = body.replace("[node name=\"%s\" type=\"Node3D\"]" % name, "[node name=\"%s\" instance=ExtResource(\"1_glb\")]" % name)
	var head := "[gd_scene format=3]\n\n[ext_resource type=\"PackedScene\" path=\"%s\" id=\"1_glb\"]\n" % glb_path.get_file()
	if not scene.is_empty():
		head += "[ext_resource type=\"ShaderMaterial\" path=\"%s.tres\" id=\"2_tres\"]\n" % name
		body = body.replace("\nmaterial = null", "").replace("\nhair_material = null", "")  # Godot guarda las vacías; van los .tres
		var at := body.find("\n", body.find("\nscript = ", body.find("[node name=\"%s\"" % PLAYER)) + 1)
		body = body.insert(at if at >= 0 else body.length(), "\nmaterial = ExtResource(\"2_tres\")")  # tras script: es una variable suya
	if not hair_toon.is_empty():  # D29b
		head += "[ext_resource type=\"ShaderMaterial\" path=\"%s_pelo.tres\" id=\"3_pelo\"]\n" % name
		body = body.replace("\nmaterial = ExtResource(\"2_tres\")", "\nmaterial = ExtResource(\"2_tres\")\nhair_material = ExtResource(\"3_pelo\")")
	var file := FileAccess.open(glb_path.get_basename() + ".tscn", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string("%s\n%s\n" % [head, body])
	return OK


static func _player(scene: Dictionary) -> AnimationPlayer:
	var player := AnimationPlayer.new()
	player.name = PLAYER
	var animation: Animation = scene["animation"]
	if animation:
		var library := AnimationLibrary.new()
		library.add_animation(animation.resource_name, animation)
		player.add_animation_library("", library)
		player.autoplay = animation.resource_name
	player.root_node = NodePath("../Armature/" + scene["skeleton"])  # sin BoneMap, también en el editor de Godot
	var setup := GDScript.new()
	setup.source_code = SETUP
	setup.reload()
	player.set_script(setup)
	player.set("body", scene["body"])
	player.set("head_axes", scene.get("head_axes", Basis()))  # D29
	player.set("head_up", scene.get("head_up", 0.075))
	player.set("atlas", scene.get("atlas", false))  # M40b2
	if not scene.get("hair", {}).is_empty():  # D29b: el material lo pone save (ruta relativa)
		player.set("hair", scene["hair"]["name"])
	return player


static func _own(node: Node, owner: Node) -> void:
	for child in node.get_children():
		child.owner = owner
		_own(child, owner)
