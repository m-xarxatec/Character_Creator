extends HBoxContainer
# Paso F13: vistas rápidas (Frente, ¾, Perfil, Espalda) y el interruptor del espejo, arriba a la izquierda de la vista.
# Llevan la cámara de orbit_camera.gd (look_view, mirrored); las teclas 1-4 y M hacen lo mismo.
# Uso: view.add_child(ViewBar.new(camera))

const LABELS := {"frente": "Frente", "tres_cuartos": "¾", "perfil": "Perfil", "espalda": "Espalda"}

var mirror_button: Button
var spin_button: Button  # paso F38


func _init(camera: Camera3D) -> void:
	name = "BarraDeVistas"
	position = Vector2(12, 12)
	for id: String in LABELS:
		var button := _chip(LABELS[id], "Vista de %s (tecla %d)" % [LABELS[id].to_lower(), LABELS.keys().find(id) + 1])
		button.pressed.connect(camera.look_view.bind(id))
	mirror_button = _chip("Espejo", "Voltea la imagen para ver errores de proporción (tecla M). No cambia el personaje.")
	mirror_button.toggle_mode = true
	mirror_button.toggled.connect(func(on: bool) -> void: camera.mirrored = on)
	camera.mirror_changed.connect(func(on: bool) -> void: mirror_button.set_pressed_no_signal(on))
	spin_button = _chip("Girar", "Modo presentación: el personaje gira solo (tecla P). Arrastrar lo apaga.")
	spin_button.toggle_mode = true
	spin_button.toggled.connect(func(on: bool) -> void: camera.spinning = on)
	camera.spin_changed.connect(func(on: bool) -> void: spin_button.set_pressed_no_signal(on))


func _chip(text: String, tip: String) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.theme_type_variation = "Chip"
	button.focus_mode = Control.FOCUS_NONE  # que las teclas 1-4 sigan llegando a la cámara
	add_child(button)
	return button
