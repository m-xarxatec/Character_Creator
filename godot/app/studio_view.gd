extends RefCounted
# Paso 10.3b: el estudio de poses sobre la vista (body_view.gd). Al entrar hornea el personaje como «Exportar», sin
# escribir archivo, y lo pone en lugar del vivo con la última pose; al salir la guarda (WorldPose) y vuelve el vivo.
# Sin física de pelo ni sombra de suelo. Con el mismo acabado que Cuerpo (_paint). Todavía sin pestaña ni panel.
# Paso F22: límites al posar (JointLimits): al entrar y en apply_limits(), con el interruptor y la tabla de la vista
#   (view.limits_on, view.joint_limits).
# Uso:
#   var studio := StudioView.new()
#   studio.enter(body_view)          # OK o ERR_CANT_CREATE
#   WorldPose.turn(studio.skeleton, studio.skeleton.find_bone("Head"), Vector3.UP, 0.5)
#   studio.apply_limits()            # F22: tras girar, cada articulación a su rango (si view.limits_on)
#   studio.follow_head()             # la banda del pelo sigue a la cabeza
#   studio.leave()                   # studio.pose se queda con la pose, para la próxima vez
# Paso F46: enter_async(body_view) hace lo mismo sin congelar la ventana (compute_bake y compute en un hilo, como al
#   exportar, P.1): vuelve enseguida y emite entered al poner el personaje; busy() mientras trabaja. Un solo hilo a la vez;
#   salir o stop() a mitad descarta el horneado (número de turno). stop() espera al hilo (al cerrar la vista, solo).
# M11 (ficha ruta/pasos/M11_estudio_poses.md): lo que usa la pestaña (studio_panel.gd).
#   studio.own_degrees(bone) / studio.set_own_degrees(bone, Vector3(x, y, z))   # grados propios, dentro de su rango
#   studio.reset_bone(bone); studio.load_pose(datos["huesos"])                 # datos: PoseFile
#   var bone := studio.pick_bone(event.position)     # toque en la vista → índice del hueso más cercano, o -1
#   var error: Error = await studio.save_png("user://imagenes/estudio.png")   # fondo transparente; sin ventana, ERR_UNAVAILABLE

const GlbExporter := preload("../addons/creador/glb_exporter.gd")
const WorldPose := preload("../addons/creador/world_pose.gd")
const BodyView := preload("body_view.gd")
const PieceShader := preload("../addons/creador/piece_shader.gd")  # MZ.7
const JointLimits := preload("../addons/creador/joint_limits.gd")  # F22
const BoneLabels := preload("bone_labels.gd")  # M11: los huesos que se pueden elegir

const PICK_PX := 24.0  # M11: distancia máxima en pantalla del toque al hueso (cómoda con el dedo)
const HEAD_REACH := 1.6  # M11: la cabeza no tiene un hijo arriba: su segmento sigue al cuello × esto

signal entered(error: Error)  # F46: enter_async puso el personaje (o no pudo: ERR_CANT_CREATE)

var view: SubViewportContainer  # BodyView
var character: Node3D  # horneado, o null fuera del estudio
var skeleton: Skeleton3D  # el del horneado
var hair: Array[MeshInstance3D] = []  # las mallas de pelo del horneado (banda)
var head_axes := Basis.IDENTITY  # _head_axes(), al entrar
var pose := {"huesos": {}, "cadera": [0, 0, 0]}  # lo que se guarda; sobrevive a salir
var threads_started := 0  # F46: hilos lanzados (para las pruebas)
var _thread: Thread  # F46: el hilo del horneado mientras trabaja
var _job := {}  # F46: el trabajo en marcha (stop() libera su personaje)
var _turn := 0  # F46: sube al salir o con stop(); un horneado de otro turno se descarta
var _wanted := false  # F46: hay una entrada pedida que aún no está en la vista
var reference: Array[Quaternion] = []  # M11: la pose T del horneado (JointLimits.t_reference), al entrar


func enter(body_view: SubViewportContainer) -> Error:
	if character != null:
		return OK
	stop()
	view = body_view
	var job := _start_job()
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	GlbExporter.compute(job)
	return _place(GlbExporter.finish(job))


## F46: como enter, sin congelar la ventana. Si ya trabaja, no lanza otro hilo: la petición queda apuntada.
func enter_async(body_view: SubViewportContainer) -> void:
	_wanted = true
	view = body_view
	if character != null or _thread != null:
		return
	if not view.is_inside_tree():  # sin árbol no hay fotogramas que esperar: como enter
		entered.emit(enter(view))
		return
	if not view.tree_exiting.is_connected(stop):
		view.tree_exiting.connect(stop)
	_bake_async()


func busy() -> bool:
	return _thread != null


## F46: espera al hilo y descarta su horneado. Bloquea como mucho lo que le quede (al cerrar la vista y en enter).
func stop() -> void:
	_turn += 1
	_wanted = false
	if _thread != null:
		while _thread.is_alive():  # el hilo puede pedir algo al RenderingServer (formas del cuerpo, _morphs): sin
			RenderingServer.force_sync()  # vaciar su cola desde aquí, los dos se esperan para siempre
			OS.delay_msec(1)
		_thread.wait_to_finish()
		_thread = null
	_drop(_job)
	_job = {}


## F46: hornea por partes hasta poner un personaje del turno de ahora (o hasta que ya nadie lo pida).
func _bake_async() -> void:
	while _wanted and character == null:
		var turn := _turn
		_job = _start_job()
		if not await _in_thread(GlbExporter.compute_bake.bind(_job)):
			return  # stop() ya descartó
		if turn != _turn:
			continue
		GlbExporter.after_bake(_job)
		if not await _in_thread(GlbExporter.compute.bind(_job)):
			return
		if turn != _turn:
			_drop(_job)
			continue
		var job := _job
		_job = {}
		entered.emit(_place(GlbExporter.finish(job)))
	_job = {}


## F46: una parte en el hilo, dibujando mientras tanto (patrón de body_actions.gd). false si stop() lo recogió antes.
func _in_thread(work: Callable) -> bool:
	var tree := view.get_tree()
	var thread := Thread.new()
	_thread = thread
	threads_started += 1
	thread.start(work)
	while _thread == thread and thread.is_alive():
		await tree.process_frame
	if _thread != thread:
		return false
	thread.wait_to_finish()
	_thread = null
	return true


static func _drop(job: Dictionary) -> void:
	var baked: Node = job.get("character")
	if baked != null:
		baked.free()
	job.erase("character")


func _start_job() -> Dictionary:
	var job: Dictionary = view.start_export()
	job.erase("paint")  # el cuerpo lleva encima el toon de la vista: sin su textura del .glb (de 1,7 s a 0,8 s, medido)
	job["garment_visible"] = false
	return job


## El horneado, a la vista en lugar del vivo, con la última pose.
func _place(baked: Node3D) -> Error:
	_wanted = false
	character = baked
	if character == null:
		return ERR_CANT_CREATE
	skeleton = character.find_children("*", "Skeleton3D", true, false)[0]
	_paint()
	view.viewport.add_child(character)
	head_axes = _head_axes()
	reference = JointLimits.t_reference(skeleton)
	_show_live(false)
	WorldPose.apply(skeleton, WorldPose.from_data(pose["huesos"]))
	apply_limits()
	follow_head()
	return OK


## F22: recorta la pose actual a los rangos de la especie (el reposo del horneado es la pose T). Nada si están apagados.
func apply_limits() -> void:
	if view.limits_on and skeleton != null and not view.joint_limits.is_empty():
		JointLimits.apply(skeleton, JointLimits.t_reference(skeleton), view.joint_limits)


func leave() -> void:
	_turn += 1  # F46: un horneado en marcha se descarta
	_wanted = false
	if character == null:
		return
	pose["huesos"] = WorldPose.to_data(WorldPose.capture(skeleton))
	character.free()
	character = null
	skeleton = null
	hair.clear()
	_show_live(true)


## Vuelve a la pose T.
func reset_pose() -> void:
	pose["huesos"] = {}
	if skeleton != null:
		for bone in skeleton.get_bone_count():
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
		follow_head()


## M11: la fila con la que se mueve el hueso (su rango con los límites encendidos; si no, ±180°).
func bone_limit(bone: int) -> Dictionary:
	return JointLimits.dial_limit(view.joint_limits, skeleton.get_bone_name(bone), view.limits_on)


## M11: grados propios del hueso (ejes del personaje, respecto a su padre, desde la pose T).
func own_degrees(bone: int) -> Vector3:
	return JointLimits.own_degrees(skeleton, reference, bone, bone_limit(bone))


## M11: gira el hueso a esos grados, recortados a su rango; los hijos le siguen. Devuelve los que quedan.
func set_own_degrees(bone: int, angles: Vector3) -> Vector3:
	var result := JointLimits.set_own_degrees(skeleton, reference, bone, angles, bone_limit(bone))
	follow_head()
	return result


func reset_bone(bone: int) -> void:
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
	follow_head()


## M11: pone una pose guardada ({hueso: [x, y, z, w]}, la de PoseFile o la del .gmolde), con los límites.
func load_pose(bones: Dictionary) -> void:
	pose["huesos"] = bones.duplicate(true)
	if skeleton != null:
		WorldPose.apply(skeleton, WorldPose.from_data(bones))
		apply_limits()
		follow_head()


## M11: hueso elegible → [cabeza, cola] en píxeles de la vista (lo que se ve, con el espejo). La cola es la cabeza de su
## primer hijo; sin hijo, un punto. Las posiciones se encadenan desde la pose (no get_bone_global_pose: trampa de 10.3).
func segments() -> Dictionary:
	var heads := _posed_heads()
	var result := {}
	for name: String in BoneLabels.BONES:
		var bone := skeleton.find_bone(name)
		if bone < 0 or view.camera.is_position_behind(heads[bone]):
			continue
		var tail := heads[bone]
		var children := skeleton.get_bone_children(bone)
		if name == "Head" and skeleton.get_bone_parent(bone) >= 0:
			tail = heads[bone] + (heads[bone] - heads[skeleton.get_bone_parent(bone)]) * HEAD_REACH
		elif not children.is_empty():
			tail = heads[children[0]]
		result[bone] = PackedVector2Array([_on_screen(heads[bone]), _on_screen(tail)])
	return result


## M11: el hueso cuyo segmento queda más cerca del toque (a ≤ PICK_PX), o -1.
func pick_bone(at: Vector2) -> int:
	var best := -1
	var best_distance := PICK_PX
	var all := segments()
	for bone: int in all:
		var ends: PackedVector2Array = all[bone]
		var distance := at.distance_to(Geometry2D.get_closest_point_to_segment(at, ends[0], ends[1]))
		if distance <= best_distance:
			best = bone
			best_distance = distance
	return best


## M11: guarda lo que se ve en la vista como PNG con fondo transparente (transparent_bg de la vista; en el estudio no
## hay sombra de suelo). Espera dos fotogramas dibujados. Sin ventana no hay imagen: ERR_UNAVAILABLE.
func save_png(path: String) -> Error:
	if DisplayServer.get_name() == "headless" or character == null:
		return ERR_UNAVAILABLE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = view.viewport.get_texture().get_image()
	if image == null or image.is_empty():
		return ERR_UNAVAILABLE
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return image.save_png(path)


## Origen de cada hueso en el mundo, en la pose de ahora.
func _posed_heads() -> PackedVector3Array:
	var globals: Array[Transform3D] = []
	var heads := PackedVector3Array()
	for bone in skeleton.get_bone_count():  # el padre siempre va antes que el hijo
		var parent := skeleton.get_bone_parent(bone)
		globals.append(skeleton.get_bone_pose(bone) if parent < 0 else globals[parent] * skeleton.get_bone_pose(bone))
		heads.append(skeleton.global_transform * globals[bone].origin)
	return heads


func _on_screen(point: Vector3) -> Vector2:
	var at: Vector2 = view.camera.unproject_position(point)
	if view.camera.mirrored:  # como BodyView.zone_at: lo que ve el usuario
		at.x = view.size.x - at.x
	return at


## La banda del pelo, a la cabeza del horneado (como hace la vista con la suya en cada fotograma). Tras girar huesos.
func follow_head() -> void:
	var head := BodyView.head_of(skeleton, head_axes)
	for mesh: MeshInstance3D in hair:
		(mesh.material_override as ShaderMaterial).set_shader_parameter("hair_head", head)


## Los ejes del hueso Head del vivo (con la escala de sus Proporciones) respecto a los del horneado, en reposo y en el
## mundo: con ellos la banda cae donde en Cuerpo. En reposo, para que no dependa de la animación del vivo.
func _head_axes() -> Basis:
	var live: Skeleton3D = view.species.skeleton
	var basis := Basis.IDENTITY
	var bone := live.find_bone("Head")
	while bone >= 0:
		basis = live.get_bone_rest(bone).basis.scaled_local(live.get_bone_pose_scale(bone)) * basis
		bone = live.get_bone_parent(bone)
	var baked := skeleton.global_basis * skeleton.get_bone_global_rest(skeleton.find_bone("Head")).basis
	return baked.inverse() * live.global_basis * basis


func _show_live(on: bool) -> void:
	view.species.scene.visible = on
	view.floor_shadow.visible = on


## El acabado de Cuerpo sobre el horneado: cada malla lleva una copia del material de la vista (cuerpo, piezas y
## accesorios), con su máscara de piel oculta, contorno, adelanto por capa, línea teñida y banda del pelo. Copia y no el
## mismo: la vista pone en el suyo la cabeza del vivo (hair_head). Los ojos se quedan con el material del .glb.
func _paint() -> void:
	var meshes := character.find_children("*", "MeshInstance3D", true, false)
	(meshes[0] as MeshInstance3D).material_override = _copy(view.species.mesh.material_override)
	for key: String in view.pieces.keys() + view.accessories.keys():
		for live: MeshInstance3D in view.meshes_of(key):
			var baked := character.find_child(live.name, true, false) as MeshInstance3D
			baked.material_override = _copy(live.material_override)
			if live in view.hair.values():
				hair.append(baked)


## El material con su contorno (next_pass y la meta «outline» de BodyMaterial), los dos copiados.
static func _copy(material: ShaderMaterial) -> ShaderMaterial:
	var copy := _clone(material)
	var outline := _clone(material.get_meta("outline"))
	copy.set_meta("outline", outline)
	copy.next_pass = outline if material.next_pass != null else null
	if material.has_meta("glass"):  # MZ.2: la pasada transparente de la pieza, entre el material y el contorno
		copy.set_meta("glass", _clone(material.get_meta("glass")))
	if material.has_meta("fur"):  # MZ.7: las capas de pelaje
		copy.set_meta("fur", material.get_meta("fur").map(func(shell: ShaderMaterial) -> ShaderMaterial: return _clone(shell)))
	if PieceShader.is_piece_shader(material.shader):
		PieceShader.link(copy)
	return copy


## Shader y parámetros en un material nuevo. Sin duplicate(): recorre get_property_list(), y ahí Godot borra del
## ORIGINAL hair_head (Transform3D en un mat4).
static func _clone(material: ShaderMaterial) -> ShaderMaterial:
	var copy := ShaderMaterial.new()
	copy.shader = material.shader
	for uniform: Dictionary in material.shader.get_shader_uniform_list():
		var value: Variant = material.get_shader_parameter(uniform["name"])
		if value != null:
			copy.set_shader_parameter(uniform["name"], value)
	return copy
