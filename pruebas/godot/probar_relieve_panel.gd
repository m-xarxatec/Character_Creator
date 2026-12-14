extends SceneTree
# Paso M69c (ruta/pasos/M69_definicion_muscular.md §5.4 y §6): el relieve en la ventana (main.gd). Sin ventana.
# - La vista pone relieve.png en el material y le pasa Músculo y Grasa del cuerpo (set_values -> set_build).
# - Las 16 barras del relieve están en Acabado y mueven el material.
# - El preset guarda y vuelve a leer el relieve; uno viejo (sin las claves) se abre sin relieve y con las zonas a 1.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_relieve_panel.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: quitar la línea de set_build en body_view.gd (set_values) -> «el cuerpo llega al material».

const KEYS := ["muscle_definition", "fold_amount", "def_chest", "def_abs", "def_back", "def_shoulders", "def_arms",
	"def_glutes", "def_thighs", "def_calves", "fold_breast", "fold_buttocks", "fold_armpit", "fold_groin", "fold_navel",
	"fold_collar"]

var failures := 0
var BodyMaterial: GDScript
var Preset: GDScript


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	BodyMaterial = load(root_dir.path_join("godot/addons/creador/body_material.gd"))
	Preset = load(root_dir.path_join("godot/addons/creador/preset.gd"))
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	check("la vista carga sin error", main.body_view.error == "", main.body_view.error)
	if main.body_view.error == "":
		_check_view(main.body_view)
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
	check("relieve.png está en el material", _param(view, "skin_relief") != null)
	var values: Dictionary = view.values.duplicate()
	values["muscle"] = 0.9
	values["weight"] = 0.2
	view.set_values(values)
	check("el cuerpo llega al material (Músculo 0,9, Grasa 0,2)",
		is_equal_approx(_param(view, "body_muscle"), 0.9) and is_equal_approx(_param(view, "body_weight"), 0.2),
		"%s %s" % [_param(view, "body_muscle"), _param(view, "body_weight")])


func _check_sliders(panel, view) -> void:
	var missing := KEYS.filter(func(key: String) -> bool: return not panel.skin_sliders.has(key))
	check("una barra por cada clave del relieve", missing.is_empty(), str(missing))
	if not missing.is_empty():
		return
	var slider: HSlider = panel.skin_sliders["muscle_definition"]
	slider.value = 0.6
	check("«Definición muscular» mueve el material", is_equal_approx(_param(view, "muscle_definition"), 0.6),
		str(_param(view, "muscle_definition")))
	slider.value = 0.0


func _check_preset() -> void:
	var skin: Dictionary = BodyMaterial.SKIN_START.duplicate()
	skin["muscle_definition"] = 0.7
	skin["fold_amount"] = 0.4
	skin["def_abs"] = 1.5
	skin["fold_navel"] = 0.0
	var data: Dictionary = Preset.to_dict("prueba", "humana", {}, {"skin_color": Color.WHITE, "garment_color": Color.BLACK},
		true, {}, "anime", skin)
	var read: Dictionary = Preset.from_text(Preset.to_text(data), "humana", [])
	var back: Dictionary = read.get("piel", {})
	var same := ["muscle_definition", "fold_amount", "def_abs", "fold_navel"].all(
		func(key: String) -> bool: return is_equal_approx(back.get(key, -1.0), skin[key]))
	check("el preset guarda y lee el relieve", same, str(read.get("error", back)))
	var old: Dictionary = data.duplicate(true)
	for key: String in KEYS:
		old["piel"].erase(key)
	var old_read: Dictionary = Preset.from_text(Preset.to_text(old), "humana", []).get("piel", {})
	check("un preset viejo se abre sin relieve y con las zonas a 1",
		old_read.get("muscle_definition", -1.0) == 0.0 and old_read.get("fold_amount", -1.0) == 0.0
		and old_read.get("def_abs", -1.0) == 1.0 and old_read.get("fold_collar", -1.0) == 1.0, str(old_read))
