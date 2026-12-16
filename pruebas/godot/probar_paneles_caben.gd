extends SceneTree
# IB.9 (ruta/pasos/IB.9_paneles_caben.md): ningún panel de herramienta se sale de su ancho (Tokens.PANEL_HERRAMIENTA).
# Abre cada herramienta, cada parte y cada sección (con un dibujo de piel puesto, para que salga todo D19) y mide el
# ancho mínimo del panel. Sin ventana, a 1280 × 720.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_paneles_caben.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: GridContainer de 3 columnas en pattern_panel.gd (zonas) → «Cuerpo › Piel › Manchas y rayas».

const Tools := preload("res://../../godot/app/herramientas.gd")
const Tokens := preload("res://../../godot/app/tema/tokens.gd")
const VIEW := Vector2i(1280, 720)

var failures := 0


func _initialize() -> void:
	var sub := SubViewport.new()
	sub.size = VIEW
	sub.gui_embed_subwindows = true
	root.add_child(sub)
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	sub.add_child(main)
	await process_frame
	main.finish_panel.patterns._set_type("leopardo")  # con dibujo sale la parte de zonas (D19)
	var panel: Control = main.capa.panel
	var measured := 0
	for tool: Dictionary in Tools.TOOLS:
		if tool["tipo"] != "panel" or not "pc" in tool["plataformas"]:
			continue
		main.select_tool(tool["id"])
		for part: String in Tools.parts(tool["id"]):
			panel.show_part(part)
			await process_frame
			for section: Node in panel.sections:
				section.set_open(true)
				await process_frame
				var width: float = panel.card.get_combined_minimum_size().x
				measured += 1
				check("%s › %s › %s: ancho %.0f ≤ %d" % [tool["nombre"], part, Tools.title(section.key.get_slice("/", 2)),
					width, Tokens.PANEL_HERRAMIENTA], width <= Tokens.PANEL_HERRAMIENTA + 0.5)
				section.set_open(false)
	check("se han medido secciones (%d)" % measured, measured > 30)
	sub.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool) -> void:
	if not ok:
		failures += 1
		print("FALLO: ", label)
