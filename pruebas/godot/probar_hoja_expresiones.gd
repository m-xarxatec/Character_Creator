extends SceneTree
# M54d (ficha ruta/pasos/M54d_hoja_expresiones.md): hoja de expresiones del Estudio. Núcleo (grid) y Estudio real:
# 11 celdas, tamaño de la hoja, cada celda distinta de la neutra, y al acabar formas, pose y parpadeo automático como antes.
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_hoja_expresiones.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: no poner la expresión en _put_expression -> fallan «celda X distinta de la neutra».

const ENTER_FRAMES := 1200
const PATH := "user://m54d.png"
var failures := 0
var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
var StudioPhoto: GDScript
var main: Control


func _initialize() -> void:
	StudioPhoto = load(godot_dir.path_join("addons/creador/studio_photo.gd"))
	_core()
	main = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	if DisplayServer.get_name() == "headless":
		print("ERROR: esta prueba necesita ventana")
		quit(1)
		return
	main.select_tool("pose")  # IB.3: la herramienta Pose (antes, la pestaña Estudio)
	var frames := 0
	while not main.studio_panel.is_open() and frames < ENTER_FRAMES:
		await process_frame
		frames += 1
	check("entrar en el estudio", main.studio_panel.is_open())
	if main.studio_panel.is_open():
		for f in 3:
			await process_frame
		await _studio(main.studio_panel)
	main.select_tool("cuerpo")  # IB.3: salir de Pose
	DirAccess.remove_absolute(PATH)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _core() -> void:
	check("11 celdas, la primera neutra", StudioPhoto.EXPRESSION_CELLS.size() == 11 and StudioPhoto.EXPRESSION_CELLS[0] == "")
	var views: Array[Image] = []
	for i in 5:
		var image := Image.create(20, 30, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		views.append(image)
	var grid: Image = StudioPhoto.grid(views, 2)
	var gap: int = StudioPhoto.SHEET_GAP
	check("rejilla 2×3", grid.get_size() == Vector2i(40 + gap, 90 + 2 * gap), str(grid.get_size()))
	check("hueco de la última fila transparente", grid.get_pixel(30 + gap, 70 + 2 * gap).a == 0.0)
	var row: Image = StudioPhoto.sheet(views.slice(0, 3))
	check("la hoja de giro sigue en fila", row.get_size() == Vector2i(60 + 2 * gap, 30), str(row.get_size()))


func _studio(panel) -> void:
	var studio = panel.studio
	var view = panel.view
	view.life_on = true
	var meshes: Array = studio._expression_meshes()
	check("el horneado tiene formas de expresión", not meshes.is_empty())
	var mesh: MeshInstance3D = meshes[0]
	var happy := mesh.find_blend_shape_by_name("happy")
	check("hay «happy»", happy >= 0)
	mesh.set_blend_shape_value(happy, 0.5)
	var before := _weights(meshes)
	var pose_before := _pose(studio.skeleton)
	check("save_expressions", await studio.save_expressions(PATH, 1.0) == OK)
	check("el parpadeo automático vuelve", view.life_on == true)
	check("las formas vuelven", _weights(meshes) == before)
	check("la pose vuelve", _pose(studio.skeleton) == pose_before)
	mesh.set_blend_shape_value(happy, 0.0)
	var sheet := Image.load_from_file(PATH)
	if sheet == null:
		check("se lee la hoja", false)
		return
	var gap: int = StudioPhoto.SHEET_GAP
	var columns: int = StudioPhoto.EXPRESSION_COLUMNS
	var rows := ceili(11.0 / columns)
	var cell := Vector2i((sheet.get_width() - gap * (columns - 1)) / columns, (sheet.get_height() - gap * (rows - 1)) / rows)
	var side: int = StudioPhoto.sheet_side(view.viewport.size.y, 1.0, 11)
	print("MEDIDA hoja ", sheet.get_size(), " celda ", cell, " lado ", side)
	check("tamaño de la hoja: 4×3 celdas iguales", cell.x > 0 and cell.y > 0
		and sheet.get_size() == Vector2i(cell.x * columns + gap * (columns - 1), cell.y * rows + gap * (rows - 1))
		and cell.x <= side and cell.y <= side, str(sheet.get_size()))
	var neutral := _cell(sheet, 0, cell)
	check("la neutra no está vacía", neutral.get_used_rect().has_area())
	for i in range(1, 11):
		var diff := _diff(_cell(sheet, i, cell), neutral)
		check("celda %s distinta de la neutra" % StudioPhoto.EXPRESSION_CELLS[i], diff > 0, str(diff))
	check("el hueco de la celda 12 está vacío", not _cell(sheet, 11, cell).get_used_rect().has_area())


func _cell(sheet: Image, i: int, cell: Vector2i) -> Image:
	var at := Vector2i(i % StudioPhoto.EXPRESSION_COLUMNS, i / StudioPhoto.EXPRESSION_COLUMNS)
	return sheet.get_region(Rect2i(at * (cell + Vector2i(StudioPhoto.SHEET_GAP, StudioPhoto.SHEET_GAP)), cell))


func _diff(a: Image, b: Image) -> int:
	var count := 0
	for y in a.get_height():
		for x in a.get_width():
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				count += 1
	return count


func _weights(meshes: Array) -> Array:
	return meshes.map(func(mesh: MeshInstance3D) -> Array:
		return range(mesh.get_blend_shape_count()).map(mesh.get_blend_shape_value))


func _pose(skeleton: Skeleton3D) -> Array:
	return range(skeleton.get_bone_count()).map(skeleton.get_bone_pose)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1
