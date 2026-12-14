extends SceneTree
# Paso D23c (ruta/pasos/D23_sombra_cara_limpia.md §5.2, §5.3 y §6): la sombra de cara limpia en la ventana (main.gd).
# Sin ventana.
# - La vista pone cara_sombra.png en el material del cuerpo y, tras un fotograma, hair_head (la cabeza) también en él.
# - Las barras «Sombra de cara limpia» y «Borde de la sombra de cara» están en Acabado (y en estilo/Sombreado/luz) y
#   mueven el material.
# - El preset guarda y vuelve a leer las dos claves; uno viejo (sin ellas) se abre con 0 y 0,02.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_cara_sombra_panel.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: quitar en body_view.gd (_process) la línea que pone hair_head en species.mesh -> «hair_head llega
# al material del cuerpo».

const KEYS := ["face_sdf", "face_sdf_soft"]

var failures := 0
var BodyMaterial: GDScript
var Preset: GDScript
var FinishPanel: GDScript


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	BodyMaterial = load(root_dir.path_join("godot/addons/creador/body_material.gd"))
	Preset = load(root_dir.path_join("godot/addons/creador/preset.gd"))
	FinishPanel = load(root_dir.path_join("godot/app/finish_panel.gd"))
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	check("la vista carga sin error", main.body_view.error == "", main.body_view.error)
	if main.body_view.error == "":
		await _check_view(main.body_view)
		_check_sliders(main.finish_panel, main.body_view)
	_check_preset()
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _param(view, name: String) -> Variant:
	return (view.species.mesh.material_override as ShaderMaterial).get_shader_parameter(name)


func _check_view(view) -> void:
	check("cara_sombra.png está en el material", _param(view, "face_shadow_map") == view.species.face_shadow
		and view.species.face_shadow != null)
	check("el cuerpo está en estilo anime", BodyMaterial.is_soft(view.species.mesh))
	(view.species.mesh.material_override as ShaderMaterial).set_shader_parameter("hair_head", Transform3D.IDENTITY)
	await process_frame
	var head: Transform3D = view.head_transform()
	var got: Variant = _param(view, "hair_head")
	check("hair_head llega al material del cuerpo tras un fotograma", got is Transform3D and got.is_equal_approx(head)
		and not head.is_equal_approx(Transform3D.IDENTITY), str(got))


func _check_sliders(panel, view) -> void:
	var missing := KEYS.filter(func(key: String) -> bool: return not panel.skin_sliders.has(key))
	check("una barra por cada clave de la sombra de cara", missing.is_empty(), str(missing))
	var rows: Array = []
	for part: Array in FinishPanel.PARTS:
		if part[0] == "estilo/Sombreado/luz":
			rows = part[1].map(func(row: Array) -> String: return row[0])
	check("las dos en estilo/Sombreado/luz", KEYS.all(func(key: String) -> bool: return key in rows), str(rows))
	var named := KEYS.all(func(key: String) -> bool: return FinishPanel.SKIN_NAMES.has(key) and FinishPanel.SKIN_HELP.has(key))
	check("con su nombre y su ayuda", named)
	if not missing.is_empty():
		return
	var slider: HSlider = panel.skin_sliders["face_sdf"]
	slider.value = 0.75
	check("«Sombra de cara limpia» mueve el material", is_equal_approx(_param(view, "face_sdf"), 0.75), str(_param(view, "face_sdf")))
	slider.value = 0.0
	var soft: HSlider = panel.skin_sliders["face_sdf_soft"]
	soft.value = 0.1
	check("«Borde de la sombra de cara» mueve el material", is_equal_approx(_param(view, "face_sdf_soft"), 0.1),
		str(_param(view, "face_sdf_soft")))
	soft.value = 0.02


func _check_preset() -> void:
	var skin: Dictionary = BodyMaterial.SKIN_START.duplicate()
	skin["face_sdf"] = 0.6
	skin["face_sdf_soft"] = 0.05
	var data: Dictionary = Preset.to_dict("prueba", "humana", {}, {"skin_color": Color.WHITE, "garment_color": Color.BLACK},
		true, {}, "anime", skin)
	var read: Dictionary = Preset.from_text(Preset.to_text(data), "humana", [])
	var back: Dictionary = read.get("piel", {})
	check("el preset guarda y lee la sombra de cara", is_equal_approx(back.get("face_sdf", -1.0), 0.6)
		and is_equal_approx(back.get("face_sdf_soft", -1.0), 0.05), str(read.get("error", back)))
	var old: Dictionary = data.duplicate(true)
	for key: String in KEYS:
		old["piel"].erase(key)
	var old_read: Dictionary = Preset.from_text(Preset.to_text(old), "humana", []).get("piel", {})
	check("un preset viejo se abre con la sombra de cara apagada (0) y su borde de serie",
		old_read.get("face_sdf", -1.0) == 0.0 and old_read.get("face_sdf_soft", -1.0) == 0.02,
		"%s %s" % [old_read.get("face_sdf"), old_read.get("face_sdf_soft")])
