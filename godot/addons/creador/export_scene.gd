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
## jugar, el cuerpo se ve sin el toon (no es @tool). Solo giros: la cadera no se desplaza (con BoneMap, Godot
## multiplicaría la posición por motion_scale).
## D29 (ficha `ruta/pasos/D29_cabeza_en_el_juego.md`): si el .tres tiene la sombra de cara limpia (face_sdf > 0), SETUP
## pone cada fotograma hair_head desde el hueso Head, con la cuenta de BodyView.head_of copiada y los ejes de la cabeza
## del editor (head_axes, de read con el esqueleto del editor).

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

var _skeleton: Skeleton3D
var _head := -1


func _ready() -> void:
	var mesh := get_parent().find_child(body, true, false) as MeshInstance3D
	if mesh != null:
		mesh.material_override = material
	var skeletons := get_parent().find_children('*', 'Skeleton3D', true, false)
	if not skeletons.is_empty():
		root_node = get_path_to(skeletons[0])
		_skeleton = skeletons[0]
		_head = _skeleton.find_bone('Head')


## D29: la sombra de cara limpia sigue a la cabeza (como en el editor): mundo → cabeza, con origen en su centro.
func _process(_delta: float) -> void:
	var shader := material as ShaderMaterial
	if _head < 0 or shader == null or not shader.get_shader_parameter('face_sdf') is float \
			or shader.get_shader_parameter('face_sdf') <= 0.0:
		return
	var pose := _skeleton.global_transform * _skeleton.get_bone_global_pose(_head) * Transform3D(head_axes)
	shader.set_shader_parameter('hair_head', pose.translated_local(Vector3(0, head_up, 0)).affine_inverse())
"""


## Lo que la escena necesita del personaje exportado: el nombre del cuerpo (primer hijo del esqueleto), el del esqueleto
## y el primer clip horneado (null sin juego de animaciones). No toca el personaje; el juego de animaciones queda como estaba.
## D29: live, el esqueleto del editor (sus ejes de la cabeza van en la escena; sin él, la identidad); head_up, el centro.
static func read(character: Node3D, animations, limits: Dictionary, live: Skeleton3D = null, head_up := 0.075) -> Dictionary:
	var skeleton: Skeleton3D = character.find_children("*", "Skeleton3D", true, false)[0]
	var scene := {"body": String(skeleton.get_child(0).name), "skeleton": String(skeleton.name), "animation": null,
		"head_axes": head_axes(live, skeleton, character) if live != null else Basis(), "head_up": head_up}
	if animations != null and not animations.clips.is_empty():
		var copy := skeleton.duplicate() as Skeleton3D  # el personaje no entra en el árbol: si entra, el .glb cambia
		for child in copy.get_children():
			copy.remove_child(child)
			child.free()
		# la copia no entra en el árbol (F66: en plena _ready de la ventana la raíz está ocupada y add_child falla)
		scene["animation"] = _bake(copy, animations, limits)
		copy.free()
	return scene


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


## El primer clip, pasado al esqueleto (una copia, en pose T) fotograma a fotograma: una pista de giro por hueso con pareja.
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
	var frames := ceili(animation.length * FPS)
	for frame in frames + 1:
		var time := minf(frame / FPS, animation.length)
		animations.seek(time)  # en animation.length vuelve al primero: el bucle cierra
		retarget.apply()
		for bone: int in tracks:
			animation.rotation_track_insert_key(tracks[bone], time, skeleton.get_bone_pose_rotation(bone))
	if playing != &"":
		animations.player.play(playing)
		animations.seek(at)
	else:
		animations.player.stop()
	return animation


## Escribe <glb sin extensión>.tscn: hereda del .glb y lleva, en la raíz, el simulador del pelo (si hay) y, si scene
## no está vacío, «Animacion» con el .tres y el clip. Rutas relativas, sin «\» ni unique_id.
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
		body = body.replace("\nmaterial = null", "")  # Godot guarda la variable vacía; va la del .tres
		var at := body.find("\n", body.find("\nscript = ", body.find("[node name=\"%s\"" % PLAYER)) + 1)
		body = body.insert(at if at >= 0 else body.length(), "\nmaterial = ExtResource(\"2_tres\")")  # tras script: es una variable suya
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
	return player


static func _own(node: Node, owner: Node) -> void:
	for child in node.get_children():
		child.owner = owner
		_own(child, owner)
