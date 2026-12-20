extends RefCounted
# Paso 10.3b: el estudio de poses sobre la vista (body_view.gd). Al entrar hornea el personaje como «Exportar», sin
# escribir archivo, y lo pone en lugar del vivo con la última pose; al salir la guarda (WorldPose) y vuelve el vivo.
# Sin física de pelo ni sombra de suelo. Con el mismo acabado que Cuerpo (paint). Todavía sin pestaña ni panel.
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
# M13 (ficha ruta/pasos/M13_foto_estudio.md): la foto. Lente y modo duran mientras el programa está abierto (no se
#   guardan); al salir, la cámara y el resplandor vuelven como estaban. Los cálculos son del núcleo (StudioPhoto, DrawModes).
#   studio.set_lens(85.0, false)          # mm (24-135) y ortográfica
#   studio.set_draw_mode("silueta")       # una clave de DrawModes.MODES; «normal» = el estilo
#   var image: Image = await studio.render_image(2.0)            # 1× = la vista; 2× y 4× aparte, con tope
#   await studio.save_png(ruta, 4.0); await studio.save_sheet(ruta, 1.0)   # last_size: lo que midió el último PNG
# M32 (ficha ruta/pasos/M32_estilos_semirrealista_pixel.md): el modo «pixel» pixela la vista (una capa encima,
#   pixel_view) y las imágenes (StudioPhoto.pixelate). No toca el personaje vivo ni lo exportado.
# M38 (ficha ruta/pasos/M38_mano_agarra_sola.md): la mano que agarra algo (view.grips) cierra los dedos al entrar, al
#   cargar una pose y al volver a la pose T; esos dedos no se guardan en la pose (salen del agarre).
# M52 (ficha ruta/pasos/M52_luces_estudio.md): studio.lights (StudioLights) se pone al entrar y se quita al salir.
# M53 (ficha ruta/pasos/M53_escena_estudio.md): studio.scene (StudioScene: objetos, fondo y efectos) igual que las luces;
#   studio.cast (StudioCast: otros personajes) se vacía al salir. paint, start_job, head_axes_of y follow son estáticas
#   para que StudioCast hornee y pinte igual.
# M39b (ficha ruta/pasos/M39b_luces_en_glb.md): las luces de las piezas ya vienen en el horneado (GlbExporter.after_bake).
# M54a (ficha ruta/pasos/M54a_capas_png.md): await studio.save_layers(carpeta, 2.0)   # una capa por PNG (StudioPhoto.LAYERS)
# M54d (ficha ruta/pasos/M54d_hoja_expresiones.md): await studio.save_expressions(ruta, 1.0)   # la cara con cada expresión
# M54e (ficha ruta/pasos/M54e_referencia_fondo.md): la referencia de studio.scene no sale en las fotos ni en las capas
#   salvo con scene.reference["in_photo"]; entonces las capas llevan «0_referencia.png» debajo de todo.
# D16 (ficha ruta/pasos/D16_niveles_poligonos.md): el horneado con menos polígonos, para ver si sirve antes de exportar.
#   studio.set_poly_ratio(0.25)   # PolyLevels.LEVELS; si ya está puesto, lo vuelve a hornear con la misma pose (luces,
#                                 # escena, lente y personajes extra se quedan) y emite entered; studio.triangles al ponerlo
# M54f (ficha ruta/pasos/M54f_rejilla_perspectiva.md): la rejilla de studio.scene no sale en las fotos salvo con
#   scene.grid["in_photo"]; si está puesta, las capas llevan «7_rejilla.png» encima de todo (en el .ora, oculta).
# M54g (ficha ruta/pasos/M54g_giro_animado.md): await studio.save_turn(carpeta, 1.0)   # carpeta/000.png… y carpeta.png (APNG)
# D10 (ficha ruta/pasos/D10_posar_arrastrando.md): manos y pies que se arrastran (LimbIK, núcleo).
#   studio.handles()                       # extremo → píxel en la vista (con espejo); los círculos
#   var end := studio.pick_handle(event.position)    # −1 si no hay círculo cerca
#   studio.begin_drag(end); studio.drag_end(end, event.position, true)   # en el plano de la pantalla; true = la mano no gira
#   D10c: gizmo.target = studio.end_frame(end)   # ejes del personaje en el extremo
#   studio.move_end(end, eje, metros, true); studio.turn_end(end, eje, radianes)   # eje en el mundo (el del gizmo)

const GlbExporter := preload("../addons/creador/glb_exporter.gd")
const WorldPose := preload("../addons/creador/world_pose.gd")
const BodyView := preload("body_view.gd")
const PieceShader := preload("../addons/creador/piece_shader.gd")  # MZ.7
const JointLimits := preload("../addons/creador/joint_limits.gd")  # F22
const ShoulderCorrectives := preload("../addons/creador/shoulder_correctives.gd")  # D11a
const BoneLabels := preload("bone_labels.gd")  # M11: los huesos que se pueden elegir
const StudioPhoto := preload("../addons/creador/studio_photo.gd")  # M13
const ApngWriter := preload("../addons/creador/apng_writer.gd")  # M54g
const DrawModes := preload("../addons/creador/draw_modes.gd")  # M13
const Platform := preload("platform.gd")  # F90: tope de lado de la imagen
const HandGrip := preload("../addons/creador/hand_grip.gd")  # M38
const StudioLights := preload("../addons/creador/studio_lights.gd")  # M52
const StudioScene := preload("../addons/creador/studio_scene.gd")  # M53
const StudioCast := preload("studio_cast.gd")  # M53
const PolyLevels := preload("../addons/creador/poly_levels.gd")  # D16
const LimbIK := preload("../addons/creador/limb_ik.gd")  # D10

const PICK_PX := 24.0  # M11: distancia máxima en pantalla del toque al hueso (cómoda con el dedo)
const HANDLE_PX := 24.0  # D10: distancia máxima del toque al círculo de una mano o un pie (como PICK_PX)
const HEAD_REACH := 1.6  # M11: la cabeza no tiene un hijo arriba: su segmento sigue al cuello × esto
const MIN_FOCAL := 24.0  # M13: mm
const MAX_FOCAL := 135.0
const LENS_MAX_DISTANCE := 40.0  # M13: metros; con 135 mm el encuadre pide ~12 m (la vista se queda en 8)
const PHOTO_AWAY := 10.0  # m de las cámaras de las hojas (giro y expresiones) al personaje
const PHOTO_REACH := 2.0  # PROVISIONAL (SH.14): m que ven por delante y por detrás de él
const SHEET_TOP := 0.4  # M13: metros sobre el hueso más alto (cabeza, pelo) en la hoja de giro
const SHEET_SIDE := 0.35  # y a los lados (dedos) y bajo los pies
const DEPTH_MARGIN := 0.3  # M13: metros que el gris de profundidad abarca más allá de los huesos
const FACE_SPAN := 6.0  # M54d PROVISIONAL: alto de la celda en distancias entre ojos (~0,39 m en un adulto)

signal entered(error: Error)  # F46: enter_async puso el personaje (o no pudo: ERR_CANT_CREATE)

var view: SubViewportContainer  # BodyView
var character: Node3D  # horneado, o null fuera del estudio
var skeleton: Skeleton3D  # el del horneado
var hair: Array[MeshInstance3D] = []  # las mallas de pelo del horneado (banda)
var head_axes := Basis.IDENTITY  # head_axes_of(), al entrar
var pose := {"huesos": {}, "cadera": [0, 0, 0]}  # lo que se guarda; sobrevive a salir
var threads_started := 0  # F46: hilos lanzados (para las pruebas)
var _thread: Thread  # F46: el hilo del horneado mientras trabaja
var _job := {}  # F46: el trabajo en marcha (stop() libera su personaje)
var _turn := 0  # F46: sube al salir o con stop(); un horneado de otro turno se descarta
var _wanted := false  # F46: hay una entrada pedida que aún no está en la vista
var reference: Array[Quaternion] = []  # M11: la pose T del horneado (JointLimits.t_reference), al entrar
var focal := 0.0  # M13: mm de la lente; 0 = la cámara de la vista, sin tocar
var orthographic := false  # M13
var draw_mode := "normal"  # M13
var modes: DrawModes  # M13: los del horneado
var ratio := 0.0  # M54c: proporción ancho/alto de la viñeta (0 = libre); la foto y las capas se recortan al marco
var last_size := Vector2i.ZERO  # M13: el tamaño del último PNG guardado
var _camera_was := {}  # M13: campo y distancia máxima de la cámara antes de cambiar la lente
var _glow_was := -1.0  # M13: el resplandor antes de un modo de dibujo (−1: sin tocar)
var pixel_view: TextureRect  # M32: la vista en pixel art, encima de la vista (null fuera del modo «pixel»)
var lights := StudioLights.new()  # M52: las luces de color; los datos sobreviven a salir (solo en la sesión)
var scene := StudioScene.new()  # M53: objetos, fondo y efectos; los datos sobreviven a salir (solo en la sesión)
var cast := StudioCast.new()  # M53: los otros personajes; se van al salir
var poly_ratio := 1.0  # D16: fracción de triángulos del horneado (1 = completo); sobrevive a salir (solo en la sesión)
var triangles := 0  # D16: los del horneado puesto (todas sus mallas)
var _drag_plane := Plane()  # D10: el plano de la pantalla por el extremo al empezar a arrastrarlo
var _drag_end := -1  # D10: el extremo de ese plano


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
	return start_job(view, true, poly_ratio)


## M53: el trabajo del horneado del estudio. use_cache false: sin la caché de formas del estilo (otro personaje, M53).
static func start_job(view: SubViewportContainer, use_cache := true, poly_ratio := 1.0) -> Dictionary:
	var job: Dictionary = view.start_export(use_cache, false, false, false, false, poly_ratio)  # D16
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
	hair = paint(view, character)
	view.viewport.add_child(character)
	lights.attach(view.viewport)  # M52
	_attach_scene()  # M53
	head_axes = head_axes_of(view.species.skeleton, skeleton)
	reference = JointLimits.t_reference(skeleton)
	_show_live(false)
	WorldPose.apply(skeleton, WorldPose.from_data(pose["huesos"]))
	apply_limits()
	HandGrip.apply(skeleton, view.grips)  # M38
	follow_head()
	modes = DrawModes.new(character, character.find_children("*", "MeshInstance3D", true, false)[0])  # M13
	triangles = PolyLevels.triangles(character)  # D16
	if focal > 0.0 or orthographic:
		_apply_lens()
	if draw_mode != "normal":
		_apply_mode()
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
	_keep_pose()
	character.free()
	lights.detach()  # M52
	scene.detach()  # M53
	cast.clear()
	character = null
	skeleton = null
	modes = null
	hair.clear()
	_show_live(true)
	_restore_view()  # M13
	_show_pixel(false)  # M32


func _keep_pose() -> void:
	pose["huesos"] = WorldPose.to_data(WorldPose.capture(skeleton))
	for side: String in view.grips:  # M38: los dedos de la mano que agarra los pone el agarre
		for name: String in HandGrip.bones(side):
			pose["huesos"].erase(name)


## D16: otra calidad. Puesto, se cambia solo el horneado (el vivo sigue oculto); a mitad de horneado, se descarta y
## se empieza otro con la calidad nueva (el turno sube).
func set_poly_ratio(value: float) -> void:
	if is_equal_approx(value, poly_ratio):
		return
	poly_ratio = value
	if _thread != null:
		_turn += 1
		return
	if character == null:
		return
	_keep_pose()
	character.free()
	character = null
	skeleton = null
	modes = null
	hair.clear()
	enter_async(view)


## Vuelve a la pose T.
func reset_pose() -> void:
	pose["huesos"] = {}
	if skeleton != null:
		for bone in skeleton.get_bone_count():
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
		HandGrip.apply(skeleton, view.grips)  # M38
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
		HandGrip.apply(skeleton, view.grips)  # M38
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


## D10: mano o pie → [píxel en la vista] (con el espejo); solo los que están delante de la cámara.
func handles() -> Dictionary:
	var heads := _posed_heads()
	var result := {}
	for name: String in LimbIK.ENDS:
		var bone := skeleton.find_bone(name)
		if bone >= 0 and not view.camera.is_position_behind(heads[bone]):
			result[bone] = _on_screen(heads[bone])
	return result


## D10: el extremo cuyo círculo queda más cerca del toque (a ≤ HANDLE_PX), o -1.
func pick_handle(at: Vector2) -> int:
	var best := -1
	var best_distance := HANDLE_PX
	var all := handles()
	for bone: int in all:
		var distance := at.distance_to(all[bone])
		if distance <= best_distance:
			best = bone
			best_distance = distance
	return best


## D10: fija el plano del arrastre: paralelo a la pantalla, por el extremo de ahora.
func begin_drag(end: int) -> void:
	_drag_end = end
	_drag_plane = Plane(view.camera.global_basis.z, _posed_heads()[end])


## D10: lleva el extremo bajo ese píxel de la vista (en el plano del arrastre), con los límites; keep_end = la mano o el
## pie no giran en el mundo.
func drag_end(end: int, at: Vector2, keep_end := true) -> void:
	if end != _drag_end:
		begin_drag(end)
	if view.camera.mirrored:  # como BodyView.zone_at
		at.x = view.size.x - at.x
	var hit: Variant = _drag_plane.intersects_ray(view.camera.project_ray_origin(at), view.camera.project_ray_normal(at))
	if hit == null:
		return
	LimbIK.reach(skeleton, end, skeleton.global_transform.affine_inverse() * (hit as Vector3), keep_end)
	apply_limits()
	follow_head()


## D10c: dónde se dibuja el gizmo del extremo: los ejes del personaje, en el extremo.
func end_frame(end: int) -> Transform3D:
	return Transform3D(skeleton.global_basis.orthonormalized(), _posed_heads()[end])


## D10c: mueve el extremo por un eje del mundo (el brazo o la pierna le siguen), con los límites.
func move_end(end: int, axis: Vector3, meters: float, keep_end := true) -> void:
	var target := _posed_heads()[end] + axis * meters
	LimbIK.reach(skeleton, end, skeleton.global_transform.affine_inverse() * target, keep_end)
	apply_limits()
	follow_head()


## D10c: gira solo el extremo sobre un eje del mundo, con los límites.
func turn_end(end: int, axis: Vector3, radians: float) -> void:
	LimbIK.turn_end(skeleton, end, skeleton.global_basis.orthonormalized().inverse() * axis, radians)
	apply_limits()
	follow_head()


## M11: guarda lo que se ve en la vista como PNG con fondo transparente (transparent_bg de la vista; en el estudio no
## hay sombra de suelo). Espera dos fotogramas dibujados. Sin ventana no hay imagen: ERR_UNAVAILABLE.
## M13: scale 2 o 4 dibuja aparte, más grande (StudioPhoto.photo_size pone el tope); last_size dice lo que salió.
func save_png(path: String, scale := 1.0) -> Error:
	return _save(await render_image(scale), path)


## M13: lo que se ve, como imagen: 1× lee la vista (M11); más, un SubViewport aparte con el contorno × escala.
func render_image(scale := 1.0) -> Image:
	if DisplayServer.get_name() == "headless" or character == null:
		return null
	_update_depth()
	if scale <= 1.0:
		var hidden := _hide_reference()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var shown: Image = view.viewport.get_texture().get_image()
		_show_reference(hidden)
		return StudioPhoto.crop_to_ratio(_pixel(shown, 1.0), ratio)
	var size := StudioPhoto.photo_size(view.viewport.size, scale)
	var outline_scale: float = float(size.y) / view.viewport.size.y
	return StudioPhoto.crop_to_ratio(_pixel(await _render(view.camera, size, outline_scale), outline_scale), ratio)


## M13: hoja de giro (StudioPhoto.SHEET_YAWS), ortográfica y a la altura del personaje, misma escala en todas. Se gira
## el personaje, no la cámara: la luz le da igual en todas las vistas.
func save_sheet(path: String, scale := 1.0) -> Error:
	if DisplayServer.get_name() == "headless" or character == null:
		return ERR_UNAVAILABLE
	var camera := _sheet_camera()
	var side := StudioPhoto.sheet_side(view.viewport.size.y, scale, StudioPhoto.SHEET_YAWS.size())
	var views: Array[Image] = []
	for yaw: float in StudioPhoto.SHEET_YAWS:
		character.rotation.y = deg_to_rad(-yaw)
		follow_head()
		_update_depth()
		var image := await _render(camera, Vector2i(side, side), float(side) / view.viewport.size.y)
		if image == null or character == null:
			break
		views.append(_pixel(image, float(side) / view.viewport.size.y))
	camera.queue_free()
	if character == null:
		return ERR_UNAVAILABLE
	character.rotation.y = 0.0
	follow_head()
	if views.size() < StudioPhoto.SHEET_YAWS.size():
		return ERR_UNAVAILABLE
	return _save(StudioPhoto.sheet(views), path)


## M54g: una vuelta en StudioPhoto.GIRO_FRAMES vistas con la cámara de la hoja, con la proporción del formato (M54c) y
## el tope (F90): folder/000.png, 001.png… y un APNG en folder + ".png" (bucle infinito).
func save_turn(folder: String, scale := 1.0) -> Error:
	if DisplayServer.get_name() == "headless" or character == null:
		return ERR_UNAVAILABLE
	var camera := _sheet_camera()
	var height: int = view.viewport.size.y
	var size := StudioPhoto.photo_size(Vector2i(roundi(height * ratio) if ratio > 0.0 else height, height), scale)
	var frames: Array[Image] = []
	for i in StudioPhoto.GIRO_FRAMES:
		character.rotation.y = deg_to_rad(-360.0 * i / StudioPhoto.GIRO_FRAMES)
		follow_head()
		_update_depth()
		var image := await _render(camera, size, float(size.y) / height)
		if image == null or character == null:
			break
		image = StudioPhoto.crop_to_ratio(_pixel(image, float(size.y) / height), ratio)
		frames.append(StudioPhoto.fit_side(image, Platform.max_image_side()))  # F90
	camera.queue_free()
	if character == null:
		return ERR_UNAVAILABLE
	character.rotation.y = 0.0
	follow_head()
	if frames.size() < StudioPhoto.GIRO_FRAMES:
		return ERR_UNAVAILABLE
	var error := OK
	for i in frames.size():
		if error == OK:
			error = _save(frames[i], folder.path_join("%03d.png" % i))
	var bytes := ApngWriter.encode(frames, StudioPhoto.GIRO_DELAY_MS)
	if error != OK or bytes.is_empty():
		return error if error != OK else ERR_INVALID_DATA
	var file := FileAccess.open(folder + ".png", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(bytes)
	file.close()
	return OK


## M54d: la cara de frente con cada expresión (StudioPhoto.EXPRESSION_CELLS) en una rejilla, sin escena ni otros
## personajes. Sin parpadeo automático mientras tanto; al acabar, formas, parpadeo y escena como estaban.
func save_expressions(path: String, scale := 1.0) -> Error:
	if DisplayServer.get_name() == "headless" or character == null:
		return ERR_UNAVAILABLE
	var life_was: bool = view.life_on
	view.life_on = false
	var meshes := _expression_meshes()
	var weights_was := meshes.map(func(mesh: MeshInstance3D) -> Array:
		return range(mesh.get_blend_shape_count()).map(mesh.get_blend_shape_value))
	scene.detach()
	if cast.holder != null:
		cast.holder.visible = false
	var camera := _face_camera()
	var cells := StudioPhoto.EXPRESSION_CELLS
	var side := StudioPhoto.sheet_side(view.viewport.size.y, scale, cells.size())
	var views: Array[Image] = []
	for cell: String in cells:
		_put_expression(meshes, cell)
		var image := await _render(camera, Vector2i(side, side), float(side) / view.viewport.size.y)
		if image == null or character == null:
			break
		views.append(_pixel(image, float(side) / view.viewport.size.y))
	camera.queue_free()
	view.life_on = life_was
	if character == null:  # se salió a mitad: el horneado y la escena ya no están
		return ERR_UNAVAILABLE
	for m in meshes.size():
		for i in meshes[m].get_blend_shape_count():
			meshes[m].set_blend_shape_value(i, weights_was[m][i])
	_attach_scene()
	if cast.holder != null:
		cast.holder.visible = true
	if views.size() < cells.size():
		return ERR_UNAVAILABLE
	return _save(StudioPhoto.grid(views, StudioPhoto.EXPRESSION_COLUMNS), path)


## M54d: las mallas del horneado con formas (las expresiones VRM llevan su nombre, paso 9.7.3).
func _expression_meshes() -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in character.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_blend_shape_count() > 0:
			meshes.append(mesh)
	return meshes


## M54d: una expresión entera y las demás a 0 («blink» = blinkLeft y blinkRight; "" = neutra).
func _put_expression(meshes: Array[MeshInstance3D], expression: String) -> void:
	var parts := ["blinkLeft", "blinkRight"] if expression == "blink" else [expression]
	for mesh: MeshInstance3D in meshes:
		for i in mesh.get_blend_shape_count():
			mesh.set_blend_shape_value(i, 1.0 if String(mesh.mesh.get_blend_shape_name(i)) in parts else 0.0)


## M54d: ortográfica, de frente (+Z), centrada entre los ojos y FACE_SPAN distancias entre ojos de alto.
func _face_camera() -> Camera3D:
	var heads := _posed_heads()
	var left := heads[skeleton.find_bone("LeftEye")]
	var right := heads[skeleton.find_bone("RightEye")]
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = FACE_SPAN * left.distance_to(right)
	camera.near = PHOTO_AWAY - PHOTO_REACH  # SH.14: la sombra se reparte entre near y far: justos, sale nítida
	camera.far = PHOTO_AWAY + PHOTO_REACH
	view.viewport.add_child(camera)  # current sigue siendo la de la vista
	camera.global_position = (left + right) / 2.0 + Vector3(0.0, 0.0, PHOTO_AWAY)
	return camera


## M54a: el mismo encuadre en una carpeta, una capa por PNG (StudioPhoto.LAYERS: «<n>_<nombre>.png»), solo el
## personaje sobre transparente: sin la escena de M53 ni los otros personajes mientras se dibuja. Vuelve el modo de antes.
func save_layers(folder: String, scale := 1.0) -> Error:
	if DisplayServer.get_name() == "headless" or character == null:
		return ERR_UNAVAILABLE
	var mode_was := draw_mode
	scene.detach()
	if cast.holder != null:
		cast.holder.visible = false
	var error := OK
	for i in StudioPhoto.LAYERS.size():
		var layer: Array = StudioPhoto.LAYERS[i]
		set_draw_mode(layer[1])
		var image: Image = await render_image(scale)
		if character == null:  # se salió a mitad: la escena ya se quitó al salir
			set_draw_mode(mode_was)
			return ERR_UNAVAILABLE
		if layer[1] == "contorno" and image != null:
			image = StudioPhoto.lines_only(image, DrawModes.INK)
		error = _save(image, folder.path_join("%d_%s.png" % [i + 1, layer[0]]))
		if error != OK:
			break
	var full: Vector2i = view.viewport.size if scale <= 1.0 else StudioPhoto.photo_size(view.viewport.size, scale)
	if error == OK and _reference_in_photo():  # M54e: encajada como en la vista y con el mismo recorte
		error = _save(StudioPhoto.crop_to_ratio(scene.reference_layer(full), ratio), folder.path_join("0_referencia.png"))
	if error == OK and scene.grid["on"]:  # M54f: con la cámara de la vista al tamaño de la foto
		var grid := StudioScene.grid_layer(view.camera, full, scene.grid["cell"])
		error = _save(StudioPhoto.crop_to_ratio(grid, ratio), folder.path_join(grid_file()))
	set_draw_mode(mode_was)
	_attach_scene()
	if cast.holder != null:
		cast.holder.visible = true
	return error

## M54b: las mismas capas en un solo OpenRaster (StudioPhoto.pack_ora). Visibles: color y líneas.
func save_layers_ora(path: String, scale := 1.0) -> Error:
	var temp := "user://capas_tmp"
	var error: Error = await save_layers(temp, scale)
	var files := [["referencia", temp.path_join("0_referencia.png")]] if _reference_in_photo() else []  # M54e
	for i in StudioPhoto.LAYERS.size():
		files.append([StudioPhoto.LAYERS[i][0], temp.path_join("%d_%s.png" % [i + 1, StudioPhoto.LAYERS[i][0]])])
	if scene.grid["on"]:  # M54f: arriba del todo y oculta (es una guía)
		files.append(["rejilla", temp.path_join(grid_file())])
	var layers := []
	for file: Array in files:
		var name: String = file[0]
		var png: String = file[1]
		if error == OK:
			var image := Image.load_from_file(png)
			if image == null:
				error = ERR_FILE_CANT_READ
			else:
				layers.append([name, image, name in ["color", "lineas", "referencia"]])
		DirAccess.remove_absolute(png)
	if error == OK:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		error = StudioPhoto.pack_ora(layers, path)
	return error


## M54f: el nombre de la capa de la rejilla, después de las de StudioPhoto.LAYERS.
static func grid_file() -> String:
	return "%d_rejilla.png" % (StudioPhoto.LAYERS.size() + 1)


## M13: mm de la lente (MIN_FOCAL-MAX_FOCAL) y vista ortográfica; se reencuadra.
func set_lens(mm: float, ortho: bool) -> void:
	focal = clampf(mm, MIN_FOCAL, MAX_FOCAL)
	orthographic = ortho
	if character != null:
		_apply_lens()


## M13: un modo de dibujo (DrawModes.MODES); false si no existe.
func set_draw_mode(mode: String) -> bool:
	if not DrawModes.MODES.has(mode):
		return false
	draw_mode = mode
	if character != null:
		_apply_mode()
	return true


func _save(image: Image, path: String) -> Error:
	if image == null or image.is_empty():
		return ERR_UNAVAILABLE
	image = StudioPhoto.fit_side(image, Platform.max_image_side())  # F90
	last_size = image.get_size()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return image.save_png(path)


## M54e: si hay referencia y se eligió que salga en la foto.
func _reference_in_photo() -> bool:
	return scene.reference["image"] != null and scene.reference["in_photo"]


## M54e: oculta la referencia mientras se dibuja una foto, si no se eligió que salga. Devuelve los nodos ocultos.
## M54f: y la rejilla, igual.
func _hide_reference() -> Array:
	var hidden := []
	for pair: Array in [[scene.reference_node, scene.reference["in_photo"]], [scene.grid_node, scene.grid["in_photo"]]]:
		if pair[0] != null and not pair[1]:
			pair[0].visible = false
			hidden.append(pair[0])
	return hidden


func _show_reference(hidden: Array) -> void:
	for node: Variant in hidden:  # sin tipo: si se salió a mitad, ya se liberó
		if is_instance_valid(node):
			node.visible = true


func _attach_scene() -> void:
	scene.attach(view.viewport, view.environment, view.viewport.find_children("*", "WorldEnvironment", false, false)[0])


func _render(camera: Camera3D, size: Vector2i, outline_scale: float) -> Image:
	var drawing := modes
	drawing.set_outline_scale(outline_scale)
	var hidden := _hide_reference()
	var image: Image = await StudioPhoto.render(camera, size, view.viewport)
	_show_reference(hidden)
	if drawing == modes:  # si se salió a mitad, el horneado ya no está
		drawing.set_outline_scale(1.0)
	return image


## M13: la cámara de la hoja: ortográfica, de frente y a media altura, con sitio para el personaje girado entero.
func _sheet_camera() -> Camera3D:
	var heads := _posed_heads()
	var origin := character.global_position
	var low := INF
	var high := -INF
	var reach := 0.0
	for head: Vector3 in heads:
		low = minf(low, head.y)
		high = maxf(high, head.y)
		reach = maxf(reach, Vector2(head.x - origin.x, head.z - origin.z).length())
	low -= SHEET_SIDE
	high += SHEET_TOP
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(high - low, 2.0 * (reach + SHEET_SIDE))
	camera.near = PHOTO_AWAY - maxf(PHOTO_REACH, reach + SHEET_SIDE)  # SH.14: como en _face_camera, con sitio para los brazos
	camera.far = PHOTO_AWAY + maxf(PHOTO_REACH, reach + SHEET_SIDE)
	view.viewport.add_child(camera)  # current sigue siendo la de la vista
	camera.global_position = Vector3(origin.x, (low + high) / 2.0, origin.z + PHOTO_AWAY)
	return camera


func _apply_lens() -> void:
	var camera: Camera3D = view.camera
	if _camera_was.is_empty():
		_camera_was = {"fov": camera.fov, "max_distance": camera.max_distance}
	camera.max_distance = LENS_MAX_DISTANCE
	if focal > 0.0:
		camera.fov = StudioPhoto.fov_for(focal)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL if orthographic else Camera3D.PROJECTION_PERSPECTIVE
	view.frame_character()
	camera.snap()


func _apply_mode() -> void:
	_update_depth()
	modes.apply(draw_mode)
	_show_pixel(draw_mode == "pixel")  # M32
	if draw_mode in DrawModes.KEEP_STYLE:
		_restore_glow()
	elif _glow_was < 0.0:  # el resplandor cambiaría los colores exactos (normales, profundidad, silueta)
		_glow_was = view.get_glow()
		view.set_glow(0.0)


## M13: la profundidad, centrada en los huesos de ahora.
func _update_depth() -> void:
	if modes == null:
		return
	var heads := _posed_heads()
	var box := AABB(heads[0], Vector3.ZERO)
	for head: Vector3 in heads:
		box = box.expand(head)
	modes.set_depth(box.get_center(), box.size.length() / 2.0 + DEPTH_MARGIN)


## M13: al salir, la cámara y el resplandor como estaban.
func _restore_view() -> void:
	_restore_glow()
	if _camera_was.is_empty():
		return
	var camera: Camera3D = view.camera
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = _camera_was["fov"]
	camera.max_distance = _camera_was["max_distance"]
	_camera_was = {}
	view.frame_character()
	camera.snap()


## M32: en el modo «pixel», la imagen pixelada (bloque × scale); en los demás, tal cual.
func _pixel(image: Image, scale: float) -> Image:
	if image == null or draw_mode != "pixel":
		return image
	return StudioPhoto.pixelate(image, roundi(StudioPhoto.PIXEL_BLOCK * scale), StudioPhoto.PIXEL_LEVELS)


## M32: la capa de pixel art encima de la vista. La vista deja de dibujar lo suyo (self_modulate); el fondo y la capa
## son hijos y se ven. Con el espejo puesto (F13), la capa se voltea.
func _show_pixel(on: bool) -> void:
	if on == (pixel_view != null):
		return
	view.self_modulate.a = 0.0 if on else 1.0
	if not on:
		pixel_view.queue_free()
		pixel_view = null
		return
	pixel_view = TextureRect.new()
	pixel_view.texture = view.viewport.get_texture()
	pixel_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pixel_view.stretch_mode = TextureRect.STRETCH_SCALE
	pixel_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pixel_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pixel_view.material = StudioPhoto.pixel_material()
	pixel_view.flip_h = view.camera.mirrored
	view.camera.mirror_changed.connect(pixel_view.set_flip_h)
	view.add_child(pixel_view)
	view.move_child(pixel_view, view.viewport.get_index() + 1)
	pixel_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _restore_glow() -> void:
	if _glow_was >= 0.0:
		view.set_glow(_glow_was)
		_glow_was = -1.0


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
	follow(hair, skeleton, head_axes)


## M53: la banda del pelo de esas mallas, a la cabeza de ese esqueleto. D11a: y las formas correctivas del hombro. D23b: y la sombra de cara limpia de su cuerpo
## (la primera malla del horneado, como en paint).
static func follow(hair_meshes: Array[MeshInstance3D], baked: Skeleton3D, axes: Basis) -> void:
	ShoulderCorrectives.apply(baked)  # D11a: el hombro con la pose de ahora
	var head := BodyView.head_of(baked, axes)
	var root: Node = baked.owner if baked.owner != null else baked
	var body: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if not body.is_empty() and (body[0] as MeshInstance3D).material_override is ShaderMaterial:
		((body[0] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("hair_head", head)
	for mesh: MeshInstance3D in hair_meshes:
		(mesh.material_override as ShaderMaterial).set_shader_parameter("hair_head", head)


## Los ejes del hueso Head del vivo (con la escala de sus Proporciones) respecto a los del horneado, en reposo y en el
## mundo: con ellos la banda cae donde en Cuerpo. En reposo, para que no dependa de la animación del vivo.
static func head_axes_of(live: Skeleton3D, baked_skeleton: Skeleton3D) -> Basis:
	var basis := Basis.IDENTITY
	var bone := live.find_bone("Head")
	while bone >= 0:
		basis = live.get_bone_rest(bone).basis.scaled_local(live.get_bone_pose_scale(bone)) * basis
		bone = live.get_bone_parent(bone)
	var baked := baked_skeleton.global_basis * baked_skeleton.get_bone_global_rest(baked_skeleton.find_bone("Head")).basis
	return baked.inverse() * live.global_basis * basis


func _show_live(on: bool) -> void:
	view.species.scene.visible = on
	view.floor_shadow.visible = on


## El acabado de Cuerpo sobre el horneado: cada malla lleva una copia del material de la vista (cuerpo, piezas y
## accesorios), con su máscara de piel oculta, contorno, adelanto por capa, línea teñida y banda del pelo. Copia y no el
## mismo: la vista pone en el suyo la cabeza del vivo (hair_head). Los ojos se quedan con el material del .glb.
## Devuelve las mallas de pelo del horneado (la banda).
static func paint(view: SubViewportContainer, character: Node3D) -> Array[MeshInstance3D]:
	var hair: Array[MeshInstance3D] = []
	var meshes := character.find_children("*", "MeshInstance3D", true, false)
	(meshes[0] as MeshInstance3D).material_override = _copy(view.species.mesh.material_override)
	for key: String in view.pieces.keys() + view.accessories.keys():
		for live: MeshInstance3D in view.meshes_of(key):
			var baked := character.find_child(live.name, true, false) as MeshInstance3D
			baked.material_override = _copy(live.material_override)
			if live in view.hair.values():
				hair.append(baked)
	return hair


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
