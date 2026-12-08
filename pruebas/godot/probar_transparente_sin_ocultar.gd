extends SceneTree
# F70 (ruta/pasos/F70_transparente_sin_ocultar.md): una pieza transparente («Cristal») no oculta la piel que tapa, igual
# que no la borra al exportar (M14). Al cambiar su material, la piel se oculta o se muestra de nuevo. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_transparente_sin_ocultar.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en BodyView._update_hide, sin el filtro de SkinCull.see_through -> «cristal: no oculta»; sin la
# llamada a _update_hide en set_zone_material -> «vuelve a tela: oculta» o «cristal: no oculta».

const PIECE := "base/tights"

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	check("se pone la pieza", view.set_piece(PIECE.get_base_dir(), PIECE.get_file(), true))
	check("opaca: oculta piel", _hidden(view) > 0, str(_hidden(view)))
	check("cambiar a Cristal", view.set_zone_material(PIECE, 0, "cristal"))
	check("cristal: no oculta", _hidden(view) == 0, str(_hidden(view)))
	check("vuelve a tela: oculta", view.set_zone_material(PIECE, 0, "tela") and _hidden(view) > 0, str(_hidden(view)))
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Vértices del cuerpo con la piel oculta ahora mismo.
func _hidden(view) -> int:
	var mask: Texture2D = view.species.mesh.material_override.get_shader_parameter("hide_mask")
	if mask == null:
		return 0
	var total := 0
	var uvs: PackedVector2Array = view.species.mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	for flag: int in preload("res://../../godot/addons/creador/skin_hide.gd").hidden_uvs(uvs, mask.get_image()):
		total += flag
	return total
