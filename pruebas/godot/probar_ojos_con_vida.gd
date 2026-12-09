extends SceneTree
# Paso M34 (ruta/pasos/M34_vida_en_la_vista.md): parpadeo automático y micro-movimientos de ojos en la vista. Sin ventana.
# Con tiempo simulado (life_step + _update_gaze a 1/60 s, sin _process): parpadea (blinkLeft y blinkRight suben y vuelven
# a 0), los ojos se apartan poco (SACCADE_MAX), apagado no hace nada, una expresión puesta a mano no se pisa, una pose con
# huesos de ojos no se toca, y el .glb exportado en pleno parpadeo lleva los parpadeos a 0 y los ojos en reposo.
# Salida (ignorada por git): pruebas/godot/salida/ojos_con_vida/ojos.glb
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_ojos_con_vida.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en EyeLife.step, multiplicar el radio del azar (* SACCADE_MAX * 4.0) -> «los ojos se apartan poco»;
# en BodyView.life_step quitar «and expression == ""» -> «no pisa la expresión».

const OUTPUT := "res://salida/ojos_con_vida/ojos.glb"
const SECONDS := 60.0
const DT := 1.0 / 60.0
const BLINKS_MIN := 5  # PROVISIONAL: parpadeos en 60 s simulados (cada 2,5 a 6 s, algunos dobles)
const BLINKS_MAX := 30  # PROVISIONAL
const EYE_EXPORT_TOL := 0.01  # PROVISIONAL: el reposo del .glb difiere ~0,04° del del editor aun sin vida (medido)
const EYE_MIN := 0.3  # PROVISIONAL: grados que sí se mueve el ojo, como poco, en 60 s

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	for i in 5:
		await process_frame
	var view = main.body_view
	view.set_process(false)  # el tiempo lo pongo yo
	view.gaze_mode = "frente"
	view.life = view.life.get_script().new(7)
	var run := _run(view, SECONDS)
	print("MEDIDA parpadeos: %d en %d s; cierre máximo L %.2f R %.2f; ojo máximo %.2f°" % [run.blinks, SECONDS, run.max_l, run.max_r, run.max_deg])
	check("parpadea (entre %d y %d veces)" % [BLINKS_MIN, BLINKS_MAX], run.blinks >= BLINKS_MIN and run.blinks <= BLINKS_MAX, str(run.blinks))
	check("los dos párpados llegan a cerrarse", run.max_l > 0.95 and run.max_r > 0.95, "%s %s" % [run.max_l, run.max_r])
	check("al final de cada parpadeo vuelve a 0", run.stuck == 0, str(run.stuck))
	check("los ojos se mueven un poco (> %.1f°)" % EYE_MIN, run.max_deg > EYE_MIN, str(run.max_deg))
	check("los ojos se apartan poco (≤ %.1f°)" % view.life.SACCADE_MAX, run.max_deg <= view.life.SACCADE_MAX + 0.05, str(run.max_deg))
	# apagado
	view.life_on = false
	var off := _run(view, SECONDS)
	check("apagado: no parpadea ni mueve los ojos", off.blinks == 0 and off.max_l == 0.0 and off.max_deg < 0.001, str(off))
	view.life_on = true
	# expresión a mano
	view.set_expression("blinkLeft", 0.5)
	var hand := _run(view, SECONDS)
	check("no pisa una expresión puesta a mano (L = 0,5 fijo, R = 0)", absf(hand.min_l - 0.5) < 0.01 and absf(hand.max_l - 0.5) < 0.01
		and hand.max_r < 0.001 and hand.max_deg < 0.001, str(hand))
	view.set_expression("")
	# pose con los huesos de los ojos
	view.pose_turns = {"LeftEye": Vector3.ZERO}
	var posed := _run(view, 20.0)
	check("una pose con huesos de ojos no recibe micro-movimientos", posed.max_deg < 0.001, str(posed.max_deg))
	view.pose_turns = {}
	# exportar en pleno parpadeo y con el ojo desviado
	view.life = view.life.get_script().new(7)
	var seen := false
	for i in int(SECONDS / DT):
		view.life_step(DT)
		if view.life.blink > 0.9 and view.life.eye.length() > 0.5:
			seen = true
			break
	view._update_gaze()
	check("preparado: parpadeo cerrado y ojo desviado en la vista", seen and _blink_value(view.species.mesh, "expr_blinkLeft") > 0.9
		and _eye_deg(view) > 0.5, "%s %s" % [seen, _eye_deg(view)])
	var path := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	check("exporta", view.export_glb(path) == OK)
	var with_life := _check_glb(path)
	var path_off := path.replace("ojos.glb", "ojos_apagado.glb")
	view.life_on = false
	view.life_step(DT)
	view._update_gaze()
	check("exporta con la vida apagada", view.export_glb(path_off) == OK)
	var without := _check_glb(path_off)
	main.free()
	print("MEDIDA ojo en el .glb: %.4f° con vida, %.4f° sin ella" % [with_life, without])
	check("el .glb lleva los ojos como sin la vida (±%.2f°)" % EYE_EXPORT_TOL, absf(with_life - without) < EYE_EXPORT_TOL, "%s %s" % [with_life, without])
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(0 if failures == 0 else 1)


## Simula `seconds` s. Devuelve parpadeos (subidas de 0), cierre máximo/mínimo de blinkLeft y blinkRight en la malla del
## cuerpo, ángulo máximo del ojo izquierdo respecto a su reposo y las veces que un parpadeo acabó sin volver a 0.
func _run(view, seconds: float) -> Dictionary:
	var out := {"blinks": 0, "max_l": 0.0, "min_l": 9.0, "max_r": 0.0, "max_deg": 0.0, "stuck": 0}
	var was := 0.0
	for i in int(seconds / DT):
		view.life_step(DT)
		view._update_gaze()
		var l := _blink_value(view.species.mesh, "expr_blinkLeft")
		var r := _blink_value(view.species.mesh, "expr_blinkRight")
		if l > 0.0 and was == 0.0:
			out.blinks += 1
		was = l
		out.max_l = maxf(out.max_l, l)
		out.min_l = minf(out.min_l, l)
		out.max_r = maxf(out.max_r, r)
		out.max_deg = maxf(out.max_deg, _eye_deg(view))
	if view.life_on and view.expression == "":  # al acabar, si no parpadea ahora, todo a 0
		if view.life.blink == 0.0 and _blink_value(view.species.mesh, "expr_blinkLeft") != 0.0:
			out.stuck += 1
	return out


func _blink_value(mesh: MeshInstance3D, name: String) -> float:
	var i := mesh.find_blend_shape_by_name(name)
	return mesh.get_blend_shape_value(i) if i >= 0 else -1.0


func _eye_deg(view) -> float:
	var skeleton: Skeleton3D = view.species.skeleton
	var bone := skeleton.find_bone("LeftEye")
	var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
	return rad_to_deg(skeleton.get_bone_pose_rotation(bone).angle_to(rest))


func _check_glb(path: String) -> float:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	check("relee el .glb", doc.append_from_file(path, state) == OK)
	var scene := doc.generate_scene(state)
	var worst := 0.0
	var shapes := 0
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for i in mesh.mesh.get_blend_shape_count():
			if String(mesh.mesh.get_blend_shape_name(i)).begins_with("blink"):
				shapes += 1
				worst = maxf(worst, absf(mesh.get_blend_shape_value(i)))
	check("el .glb tiene formas de parpadeo y todas a 0", shapes > 0 and worst == 0.0, "%d formas, peor %s" % [shapes, worst])
	var skeleton := scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var bone := skeleton.find_bone("LeftEye")
	var diff := 99.0
	if bone >= 0:
		diff = rad_to_deg(skeleton.get_bone_pose_rotation(bone).angle_to(skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()))
	check("el .glb tiene el hueso del ojo", bone >= 0)
	scene.free()
	return diff


func check(what: String, ok: bool, detail := "") -> void:
	if ok:
		print("  bien  ", what)
	else:
		failures += 1
		print("  FALLO ", what, "  ", detail)
