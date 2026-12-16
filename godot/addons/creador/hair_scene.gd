class_name HairScene
extends RefCounted
## Paso PE.5 (ficha `ruta/pasos/PE.5_exportar_pelo.md`): la física del pelo para un juego. Junto a heroe.glb, heroe.tscn
## hereda del .glb (ruta relativa) y lleva el simulador de HairPhysics, puesto otra vez sobre el personaje exportado (en
## pose T los huesos tienen otros ejes y los anclajes ya no son huesos) con las escalas del editor.
## F33b: el simulador va en la raíz con un script incrustado (MOUNT, viaja dentro de la .tscn, sin el addon) que al
## empezar se cuelga del esqueleto que tiene sus huesos: con BoneMap, Godot renombra el esqueleto a GeneralSkeleton.
## En el editor de Godot (sin jugar) se ve en la raíz y no se mueve; al jugar, sí.
## F52 (ficha `ruta/pasos/F52_tiras_pelo_pose_a.md`): las tiras se miden con el personaje exportado en la pose A del
## editor («pose_a»: con los brazos en T la piel de la espalda cambia y long01 se quedaba atrás 30 mm menos); los
## choques, en pose T (todo en pose A dejaba un peinado largo quieto a 33 mm).
## Uso (body_view.gd):
##   var hair := HairScene.read(simulator)                  # al empezar a exportar: cadenas, escalas y ajustes (F12)
##   var copy := HairScene.measure(hair, character)          # tras GlbExporter.finish y antes de GlbExporter.write
##   ExportScene.save("…/heroe.glb", scene, HairScene.prepare(copy))   # tras write (F40: export_scene.gd escribe)
##   copy.free()
## Comprobado en Godot 4.7.2: una copia (duplicate) del simulador no rehace sus articulaciones al cambiar de esqueleto;
## al cargar la .tscn, Godot las rehace con valores de serie (el .glb leído ordena los huesos de otra forma), así que lo
## de cada articulación va en curvas del ajuste; un choque solo guarda su posición si su `bone` está resuelto.

const HairPhysics := preload("hair_physics.gd")
const MeshBaker := preload("mesh_baker.gd")  # F52
const TPose := preload("t_pose.gd")  # F52
## F33b: el script del simulador en la .tscn (texto: el programa exportado no guarda el código de sus .gd). Comillas
## simples: con dobles, la .tscn llevaría «\"» y la prueba de rutas (sin «\») fallaría.
const MOUNT := """extends SpringBoneSimulator3D
## GameMolde (MIT): se cuelga del esqueleto que lleva los huesos del pelo, se llame como se llame (BoneMap).


func _ready() -> void:
	if get_parent() is Skeleton3D:
		return
	for skeleton: Skeleton3D in get_parent().find_children('*', 'Skeleton3D', true, false):
		if skeleton.find_bone(get_root_bone_name(0)) >= 0:
			reparent.call_deferred(skeleton, false)  # ahora no: el padre aún prepara a sus hijos
			return
	push_warning('FisicaPelo: ningún esqueleto tiene el hueso ' + get_root_bone_name(0))
"""


## Lo que hace falta del editor: las cadenas (nombres de la raíz a la punta) y la escala de cada hueso.
static func read(simulator: SpringBoneSimulator3D) -> Dictionary:
	var skeleton := simulator.get_parent() as Skeleton3D
	var scales := {}
	for bone in skeleton.get_bone_count():
		scales[skeleton.get_bone_name(bone)] = skeleton.get_bone_global_pose(bone).basis.get_scale().x
	var chains: Array[PackedStringArray] = []
	for i in simulator.setting_count:
		var chain := PackedStringArray()
		var bone := skeleton.find_bone(simulator.get_end_bone_name(i))
		while bone >= 0 and chain.find(simulator.get_root_bone_name(i)) < 0:
			chain.insert(0, skeleton.get_bone_name(bone))
			bone = skeleton.get_bone_parent(bone)
		chains.append(chain)
	return {"chains": chains, "escalas": scales, "ajustes": simulator.get_meta("ajustes", {}),  # F12: los del peinado
		"pose_a": _pose_a(skeleton)}


## F52: por hueso, el giro del mundo de su pose T a su pose A (el reposo del editor, como CharacterBaker). Pone el
## esqueleto en las dos poses y lo deja como estaba, en la misma llamada.
static func _pose_a(skeleton: Skeleton3D) -> Dictionary:
	var saved := []
	for bone in skeleton.get_bone_count():
		saved.append([skeleton.get_bone_pose_position(bone), skeleton.get_bone_pose_rotation(bone)])
		var rest := skeleton.get_bone_rest(bone)
		skeleton.set_bone_pose_position(bone, rest.origin)
		skeleton.set_bone_pose_rotation(bone, rest.basis.get_rotation_quaternion())
	var a := MeshBaker.global_poses(skeleton)
	TPose.apply(skeleton)
	var t := MeshBaker.global_poses(skeleton)
	var turns := {}
	for bone in skeleton.get_bone_count():
		turns[skeleton.get_bone_name(bone)] = a[bone].basis.orthonormalized() * t[bone].basis.orthonormalized().inverse()
		skeleton.set_bone_pose_position(bone, saved[bone][0])
		skeleton.set_bone_pose_rotation(bone, saved[bone][1])
	return turns


## El simulador puesto y medido en el personaje que se exporta (su cuerpo es el primer hijo del esqueleto), fuera de él.
## Mientras, el personaje entra en el árbol: fuera de él, Godot no crea las articulaciones.
static func measure(hair: Dictionary, character: Node3D) -> SpringBoneSimulator3D:
	var skeleton: Skeleton3D = character.find_children("*", "Skeleton3D", true, false)[0]
	var tree := (Engine.get_main_loop() as SceneTree).root if not character.is_inside_tree() else null
	if tree:
		tree.add_child(character)
	var settings: Dictionary = hair.get("ajustes", {}).duplicate()
	settings["escalas"] = hair["escalas"]
	settings["pose_a"] = hair.get("pose_a", {})  # F52: las tiras, en la pose A del editor
	var simulator := HairPhysics.attach(skeleton, hair["chains"], skeleton.get_child(0) as MeshInstance3D, settings)
	for shape in simulator.get_children():
		shape.bone = skeleton.find_bone(shape.bone_name)
	for i in simulator.setting_count:
		_to_curves(simulator, i)
	skeleton.remove_child(simulator)
	if tree:
		tree.remove_child(character)
	return simulator


## Lo de cada articulación, en curvas del ajuste (las curvas sí se aplican cuando Godot rehace las articulaciones).
static func _to_curves(simulator: SpringBoneSimulator3D, i: int) -> void:
	var n := simulator.get_joint_count(i)
	var radius := 0.0
	for j in n:
		radius = maxf(radius, simulator.get_joint_radius(i, j))
	var radii := Curve.new()
	var stiffness := Curve.new()
	for j in n:
		var at := float(j) / maxf(n - 1, 1)
		radii.add_point(Vector2(at, simulator.get_joint_radius(i, j) / radius), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
		stiffness.add_point(Vector2(at, simulator.get_joint_stiffness(i, j) / simulator.get_joint_stiffness(i, 0)), 0.0, 0.0,
			Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	var values := [simulator.get_joint_stiffness(i, 0), simulator.get_joint_drag(i, 0), simulator.get_joint_gravity(i, 0)]
	simulator.set_individual_config(i, false)
	simulator.set_radius(i, radius)
	simulator.set_radius_damping_curve(i, radii)
	simulator.set_stiffness(i, values[0])
	simulator.set_stiffness_damping_curve(i, stiffness)
	simulator.set_drag(i, values[1])
	simulator.set_gravity(i, values[2])


## F40: el simulador listo para la .tscn (ExportScene.save la escribe): con MOUNT incrustado y sin los meta.
static func prepare(simulator: SpringBoneSimulator3D) -> SpringBoneSimulator3D:
	for node: Node in [simulator] + simulator.get_children():
		for key in node.get_meta_list():
			node.remove_meta(key)
	var mount := GDScript.new()
	mount.source_code = MOUNT
	mount.reload()
	simulator.set_script(mount)
	return simulator
