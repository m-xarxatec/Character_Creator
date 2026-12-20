extends SubViewportContainer
# Paso 4.2: vista 3D del maniquí en vivo (pestaña Cuerpo). Carga datos/humana con el preset de personaje nuevo,
# lo pinta con BodyMaterial y lo muestra en pose A (el reposo). El editor (body_editor.gd) llama a set_values().
# Paso 4.5: set_pose_t() (Probar huesos) y export_glb() (los usa body_actions.gd).
# Paso 4.6: se ve con las normales del estilo (style_view.gd); se recalculan al dejar quietas las formas RESTYLE_WAIT s.
# Paso 5.1: set_animation() reproduce un clip de datos/animaciones (AnimationSet) sobre el maniquí (PoseRetarget).
# Paso 5.2: set_animation() también pone las poses fijas del mismo archivo (StaticPose).
# D11a: cada fotograma, la copia del estilo (style_view.gd) pone sus formas correctivas del hombro según la pose.
# Paso 5.4: check_report() revisa el personaje que se exporta (CharacterChecks) y su malla en la pose o el clip en marcha
# (MeshChecks, sobre una copia horneada en pose T; un clip se mide en REPORT_INSTANTS momentos y queda el peor).
# Paso P.8a: con Ctrl pulsado, el cursor sobre la vista es una mano (desplazar la cámara).
# Paso P.3: frame_character() encuadra el personaje entero (al cargar, RESTYLE_WAIT s después de mover un deslizador, al cambiar la pose o
# la animación y al cambiar el tamaño de la vista); no en cada fotograma.
# Paso IU.10a: la primera vez, una pista abajo de la vista (HINT); se oculta al primer giro y no vuelve (settings_file.gd).
# Paso IU.3: fondo degradado del tema detrás (set_dark), sombra de suelo y rejilla (floor_shadow.gd) y luz de vista
# previa (SL.6: set_preview_light, preview_light.gd; no va al personaje ni se exporta).
# Paso IU.7a: con touch_zones, un clic sin arrastrar en el cuerpo emite zone_touched (zone_ray.gd).
# D1c: con skin_click puesto, ese clic va a skin_click (el vértice) y no a zone_touched.
# Paso IU.7b: con touch_zones, al dejar quieto el ratón HOVER_WAIT s sobre el cuerpo, su zona se tiñe (tema/zona.gdshader,
# material_overlay: no va al .glb) y una etiqueta dice «Zona · clic para editar».
# Paso 5.9: set_animation(ROM_ID) recorre el rango de movimiento (rom.gd): cada fotograma vuelve a la pose T y gira.
# Paso F22: set_limits() recorta clips y poses fijas a los rangos de datos/animaciones/limites.json (JointLimits; no el
#   rango de movimiento, que es un banco de deformación). También el estudio (studio_view.gd) y el informe del 5.4.
# Paso AB.4: set_piece() pone o quita una pieza de los packs (library: godot/packs y user://packs) que sigue al cuerpo
#   (BodyPiece; una por ranura, salvo accesorios), con el mismo toon y contorno. Paso AB.7: se exportan con el cuerpo.
# Paso 13.3d: set_piece() pone también las piezas importadas (PieceImport), con el color de cada parte; rescan_packs().
# Paso 13.3g: remove_piece() borra una pieza propia u oculta cualquier otra (SettingsFile); restore_pieces() las devuelve.
# Paso PE.4b: un peinado que cuelga lleva cadenas de huesos (HairChains) y su simulador (HairPhysics); al quitarlo se
#   quitan. Las colisiones se miden otra vez al dejar quietos los deslizadores (frame_timer).
# D6a: una pieza con cadenas en «fisica» (colas, tentáculos) lleva también las suyas (PieceChains) y su simulador; al
#   cambiar su ajuste (M17) se rehacen; salen en el .glb y en la .tscn, como el pelo.
# M22: un peinado puesto lleva coordenadas raíz → punta (HairColors, UV2); hair_colors_of y set_hair_colors.
# PO.4a: set_piercings() pone la lista de piercings (PiercingPiece): mallas con piel que se recolocan al cambiar las
#   formas (set_values) y se exportan como piezas. Sin piercings, el árbol de nodos es el de antes.
# M61c: con zone_brush puesto, arrastrar sobre esa pieza pinta su zona en un mapa de zonas propio (painted_maps;
#   ZonePaint, PieceRay); un trazo empieza y acaba con zone_stroke (Deshacer). Un clic fuera de la pieza gira la cámara.

## Paso IU.7a: clic sin arrastrar en el cuerpo, con touch_zones encendido.
signal zone_touched(zone: String)
signal pieces_changed  # paso AB.13: se puso o se quitó una pieza
signal packs_changed  # paso 13.3d: se volvió a leer la biblioteca (rescan_packs)
signal zone_stroke(started: bool)  # M61c: empieza (true) o acaba (false) un trazo del pincel de zonas
signal style_changed(before: String, now: String)  # SH.15: el cuerpo pasó a otro estilo

const PreviewLight := preload("preview_light.gd")  # SL.6
const Platform := preload("platform.gd")  # M50: packs del usuario, solo donde los hay
const SpeciesData := preload("../addons/creador/species_data.gd")
const CharacterUpdater := preload("../addons/creador/character_updater.gd")
const Preset := preload("../addons/creador/preset.gd")
const GameToon := preload("../addons/creador/game_toon.gd")  # M40b2
const BodyMaterial := preload("../addons/creador/body_material.gd")
const StyleLibrary := preload("../addons/creador/style_library.gd")  # M8
const GlbExporter := preload("../addons/creador/glb_exporter.gd")
const ShapeWeights := preload("../addons/creador/shape_weights.gd")  # paso 9.7.2
const AnimationSet := preload("../addons/creador/animation_set.gd")
const PoseRetarget := preload("../addons/creador/pose_retarget.gd")
const StaticPose := preload("../addons/creador/static_pose.gd")
const JointLimits := preload("../addons/creador/joint_limits.gd")  # F22
const OrbitCamera := preload("orbit_camera.gd")
const StyleView := preload("style_view.gd")
const Rom := preload("rom.gd")
const CharacterBaker := preload("../addons/creador/character_baker.gd")
const Sockets := preload("../addons/creador/sockets.gd")
const CharacterChecks := preload("../addons/creador/character_checks.gd")
const MeshChecks := preload("../addons/creador/mesh_checks.gd")
const CharacterBox := preload("character_box.gd")
const SettingsFile := preload("settings_file.gd")
const FloorShadow := preload("floor_shadow.gd")
const ViewBar := preload("view_bar.gd")  # paso F13
const ZoneRay := preload("zone_ray.gd")
const HairScene := preload("../addons/creador/hair_scene.gd")  # paso PE.5
const ExportScene := preload("../addons/creador/export_scene.gd")  # paso F40
const PackLibrary := preload("../addons/creador/pack_library.gd")  # paso AB.4
const BodyPiece := preload("../addons/creador/body_piece.gd")
const BodyFit := preload("../addons/creador/body_fit.gd")  # paso MP.1b
const HairChains := preload("../addons/creador/hair_chains.gd")  # paso PE.4b
const HairPhysics := preload("../addons/creador/hair_physics.gd")  # paso PE.4b
const PieceChains := preload("../addons/creador/piece_chains.gd")  # D6a
const BodyDerived := preload("../addons/creador/body_derived.gd")  # paso AB.9a
const EyeMesh := preload("../addons/creador/eye_mesh.gd")  # paso AC.3c
const EyeGaze := preload("../addons/creador/eye_gaze.gd")  # OV.1
const EyeLife := preload("../addons/creador/eye_life.gd")  # M34
const HandGrip := preload("../addons/creador/hand_grip.gd")  # M38
const PieceLight := preload("../addons/creador/piece_light.gd")  # M39
const GAZE_MODES := ["camara", "raton", "frente"]  # OV.1: a la cámara, al ratón o al frente
const RigidPiece := preload("../addons/creador/rigid_piece.gd")  # paso AB.11
const GarmentCut := preload("../addons/creador/garment_cut.gd")  # paso AB.5
const SkinHide := preload("../addons/creador/skin_hide.gd")  # paso 12.1b
const PieceImport := preload("../addons/creador/piece_import.gd")  # paso 13.3d
const MaterialLibrary := preload("../addons/creador/material_library.gd")  # MZ.2
const PieceShader := preload("../addons/creador/piece_shader.gd")  # MZ.2
const SkinCull := preload("../addons/creador/skin_cull.gd")  # F70
const GarmentLength := preload("../addons/creador/garment_length.gd")  # M15
const PieceAdjust := preload("../addons/creador/piece_adjust.gd")  # M17
const PieceContain := preload("../addons/creador/piece_contain.gd")  # D7
const HairColors := preload("../addons/creador/hair_colors.gd")  # M22
const PiercingPiece := preload("../addons/creador/piercing_piece.gd")  # PO.4a
const PiercingPoints := preload("../addons/creador/piercing_points.gd")  # PO.4a
const ZonePaint := preload("../addons/creador/zone_paint.gd")  # M61c
const PieceRay := preload("piece_ray.gd")  # M61c
const PAINT_SIZE := 1024  # M61c: lado del mapa de zonas que se crea al pintar una pieza sin textura ni mapa
const FIRST_OWN_ZONE := 8  # M61c: «Zona nueva» toma la primera libre desde aquí (las 0–7 son las del color por vértice)
## Paso AB.6: capa de cada ranura (más alta = más por fuera): se adelanta BodyMaterial.PIECE_PULL × capa.
const LAYERS := {"ropa_interior": 1, "ropa_torso": 2, "ropa_piernas": 2, "pelo": 2, "ropa_pies": 3, "ropa_exterior": 3,
	"cabeza": 3, "accesorio": 4}
const HOVER_WAIT := 0.12  # s quieto antes del rayo: así no hay un rayo por cada movimiento del ratón
const ZONE_SHADER := preload("tema/zona.gdshader")
const CLICK_SLOP := 4.0  # px: más movimiento entre pulsar y soltar es un arrastre (girar), no un clic
const Tokens := preload("tema/tokens.gd")
const HINT := "Arrastra para girar · Rueda para acercar · F1 atajos"  # paso IU.10a

const SPECIES := "humana"
const DATA_RES := "res://datos"
const ANIMATIONS := "humanoide"
const ROM_ID := "rango_de_movimiento"
const GLOW_THRESHOLD := 0.9  # SL.2: provisional, por revisar (con el traje blanco y el casco felino)
const GLOW_MAX := 1.5  # intensidad con el deslizador a 1
const LIGHT_ANGLES := Vector3(-40, 30, 0)  # desde arriba, delante y a un lado; set_light gira la Y
## SH.4: sombra proyectada de la luz del editor, solo en estilo anime (el clásico no la usa). Los de las hojas de SH.2.
const SHADOW := {"bias": 0.03, "normal_bias": 1.0, "blur": 1.0}
const SHADOW_REACH := 1.5  # PROVISIONAL (SH.14): m por detrás del punto mirado hasta donde llega la sombra (brazos, alas)
const SHADOW_STEP := 0.25  # SH.14: m; el alcance va a saltos, para que el borde no tiemble al acercar la cámara
const CAMERA_NEAR := 0.05  # los de serie de Camera3D
const CAMERA_FAR := 4000.0
const ORTHO_REACH := 4.0  # PROVISIONAL (SH.14): m por delante y por detrás que ve la cámara ortográfica
const OCCLUSION := {"radius": 0.14, "intensity": 2.4, "power": 1.5, "light_affect": 0.5, "ao_channel_affect": 1.0}  # SH.15: los de la muestra elegida
const HAIR_SLOT := "pelo"
const HEAD_CENTER_UP := 0.075  # SH.6b: centro de la cabeza, en metros a lo largo del hueso Head (la mitad de su largo)
const RESTYLE_WAIT := 0.3  # segundos sin cambios antes de recalcular las normales del estilo
const REPORT_INSTANTS := 4  # momentos de un clip que mide el informe

var error := ""
var load_ms := 0
var species  # SpeciesData
var library  # PackLibrary (paso AB.4)
var pieces := {}  # paso AB.4: "pack/pieza" → MeshInstance3D puesta
var accessories := {}  # paso AB.11: "pack/pieza" → BoneAttachment3D de un accesorio rígido
var materials  # MZ.2: MaterialLibrary (los de serie y los propios)
var piece_zones := {}  # MZ.2: "pack/pieza" → {código 0–31 (M61b3): {"nombre", "material", "color"}}
var piece_lengths := {}  # M15: "pack/pieza" → {"valores": {largo: 0–2}, "entera", "medidas", "cortes", "mascara", "alargada"}
var piece_adjusts := {}  # M17: "pack/pieza" → {"valores": {ajuste: valor}, "entera", "raiz"}
var contained := {}  # D7: "pack/pieza" → {"original": malla sin meter, "metida": la puesta}
var body_lengths := {}  # M15: GarmentLength.fields del cuerpo (se mide una vez)
var hair := {}  # SH.6b: "pack/pieza" → MeshInstance3D de las piezas de ranura pelo (llevan la banda de brillo)
var hair_physics := {}  # paso PE.4b: "pack/pieza" → SpringBoneSimulator3D del peinado (si cuelga)
var piece_physics := {}  # D6a: "pack/pieza" → {"simulador" (o null), "malla" (la de serie), "binds" (los de su Skin)}
var eyes: Array[MeshInstance3D] = []  # AC.6b: capas y líneas del ojo (EyeMesh), para exportarlas
var piercings := []  # PO.4a: la lista del personaje (PiercingPiece.clean), la que guarda el preset
var piercing_meshes: Array[MeshInstance3D] = []  # PO.4a: sus mallas puestas (con espejo, dos)
var piercing_points := []  # PO.4a: PiercingPoints.read de la especie ([] si no tiene piercings.json)
var life_on := true  # M34: parpadeo y micro-movimientos de ojos solos (preferencia del editor)
var life := EyeLife.new()
var light_time := 0.0  # M39: reloj del parpadeo de las luces de las piezas
var grips := {}  # M38: lado → postura de la mano que agarra (HandGrip), la del último fotograma
var gaze_mode := "camara"  # OV.1: uno de GAZE_MODES (preferencia del editor: settings_file.gd)
var updater  # CharacterUpdater
var values: Dictionary
var expression := ""  # paso 9.7.2: la expresión que se prueba («happy»…); "" = ninguna
var expression_weight := 1.0  # M5: su intensidad, de 0 (normal) a 1 (extrema)
var pose_t := false
var animations  # AnimationSet; null si no cargó (animation_error dice por qué)
var animation_error := ""
var retarget  # PoseRetarget
var clip := ""  # id del clip o de la pose fija en marcha; "" = sin animación
var pose_turns := {}  # giros de la pose fija (o del instante del rango de movimiento); vacío si clip es una animación
var rom  # Rom; null si no cargó
var limits_on := true  # F22: que ninguna articulación se doble más allá de su rango (set_limits)
var joint_limits := {}  # F22: JointLimits.load_file; {} si no cargó
var rom_time := 0.0
var t_rotations: Array[Quaternion] = []  # pose T del esqueleto vivo, para volver a ella antes de cada giro del rango
var t_positions: Array[Vector3] = []
var camera: Camera3D
var style: MeshInstance3D  # StyleView
var restyle_timer: Timer
var frame_timer: Timer  # paso P.3: encuadrar al dejar quietos los deslizadores
var character_box  # CharacterBox
var viewport: SubViewport
var hint: Label  # paso IU.10a (null si ya se vio)
var background: TextureRect  # paso IU.3: degradado detrás de la imagen 3D
var floor_shadow: MeshInstance3D  # FloorShadow
var light: DirectionalLight3D
var back_light: DirectionalLight3D  # SL.6: contraluz de vista previa (oculto con intensidad 0)
var back_light_2: DirectionalLight3D  # SH.15: el mismo al otro lado (oculto con «contraluz_doble» 0)
var environment: Environment  # SL.2: el de la vista (resplandor)
var touch_zones := false  # paso IU.7a (apagado por defecto: Ajustes)
var zone_ray  # ZoneRay; se prepara al encender touch_zones (~190 ms, medido): así el primer clic no espera
var press_at := Vector2.INF
var skin_click := Callable()  # D1c: (vértice) → nada; puesto, el clic sobre el cuerpo va aquí (tattoo_panel.gd)
var zone_brush := {}  # M61c: {"key", "code", "radius" (px del mapa)}; puesto, arrastrar sobre la pieza pinta
var painted_maps := {}  # M61c: "pack/pieza" → Image R8, el mapa de zonas pintado por el usuario
var paint_ray := PieceRay.new()  # M61c
var stroke_uv := Vector2.INF  # M61c: último punto del trazo en curso (UV); INF si no toca o no hay trazo
var stroking := false  # M61c
var hover_timer: Timer  # paso IU.7b
var hover_at := Vector2.ZERO
var highlighted := ""  # zona teñida ahora; "" = ninguna
var zone_material: ShaderMaterial
var zone_label: Label


func _ready() -> void:
	stretch = true
	viewport = SubViewport.new()
	viewport.transparent_bg = true  # paso IU.3: el degradado de detrás se ve donde no hay personaje
	add_child(viewport)
	_add_zone_label()  # paso IU.7b (antes del fondo: set_dark pone su color)
	_add_background()
	_add_world()
	restyle_timer = Timer.new()
	restyle_timer.one_shot = true
	restyle_timer.wait_time = RESTYLE_WAIT
	restyle_timer.timeout.connect(func() -> void: style.refresh_async())  # paso OPT.2: en un hilo
	add_child(restyle_timer)
	frame_timer = Timer.new()
	frame_timer.one_shot = true
	frame_timer.wait_time = RESTYLE_WAIT
	frame_timer.timeout.connect(frame_character)
	frame_timer.timeout.connect(_refit_hair)  # paso PE.4b
	add_child(frame_timer)
	hover_timer = Timer.new()
	hover_timer.one_shot = true
	hover_timer.wait_time = HOVER_WAIT
	hover_timer.timeout.connect(func() -> void: highlight(zone_at(hover_at), hover_at))
	add_child(hover_timer)
	var start := Time.get_ticks_msec()
	error = _load_character()
	load_ms = Time.get_ticks_msec() - start
	if error == "":
		frame_character()
		camera.snap()
		viewport.size_changed.connect(frame_character)
		if not SettingsFile.get_hint_seen():
			_add_hint()
	if error:
		push_error(error)
		var label := Label.new()
		label.text = error
		add_child(label)


## Valores de Forma y Proporción juntos, como en el preset. Devuelve las claves que no aplicó.
func set_values(new_values: Dictionary) -> Array[String]:
	values = new_values
	var faces := {expression: expression_weight} if expression != "" else {}  # paso 9.7.2: la expresión que se prueba
	var rejected: Array[String] = updater.update(values, pose_t or clip != "", faces)  # la animación parte de la pose T
	BodyMaterial.set_build(species.mesh, values.get("muscle", 0.5), values.get("weight", 0.5))  # M69c: el relieve sigue al cuerpo
	if not piercing_meshes.is_empty():  # PO.4a: sobre las formas nuevas
		_place_piercings()
	if clip == ROM_ID:
		_save_t_pose()
	if not pose_turns.is_empty():
		StaticPose.apply(species.skeleton, pose_turns, animations.hips, animations.feet, pose_limits())
	elif clip != "":
		retarget.capture()
		retarget.apply()
	frame_timer.start()
	if style != null:
		if style.show_if_current():
			restyle_timer.stop()
		else:
			restyle_timer.start()
	return rejected


## Paso 9.7.2: prueba una expresión de VRM («happy», «blink»…) encima de la cara; "" = ninguna. No se guarda ni se
## exporta (el .glb lleva las expresiones como formas, a 0). Devuelve false si la especie no la tiene.
## M5: weight, su intensidad (0 a 1).
func set_expression(name: String, weight := 1.0) -> bool:
	if name != "" and not has_expression(name):
		return false
	expression = name
	expression_weight = clampf(weight, 0.0, 1.0)
	set_values(values)
	return true


## Paso 9.7.4: si la especie tiene esa expresión (sus formas expr_* están en el cuerpo).
func has_expression(name: String) -> bool:
	var names := ShapeWeights.shape_names(species.mesh.mesh)
	var parts: Array = ShapeWeights.EXPRESSION_GROUPS.get(name, [name])
	return parts.all(func(p: String) -> bool: return ShapeWeights.EXPRESSION_PREFIX + p in names)


## Probar huesos (paso 4.5): true = pose T; false = reposo (pose A).
func set_pose_t(on: bool) -> void:
	pose_t = on
	set_values(values)
	frame_character()


## F22: enciende o apaga los límites al posar y vuelve a poner la pose o el clip en marcha.
func set_limits(on: bool) -> void:
	limits_on = on
	if retarget != null:
		retarget.limits = joint_limits if on else {}
	set_values(values)


## F22: los límites de las poses fijas ({} = sin recorte: apagados o el rango de movimiento).
func pose_limits() -> Dictionary:
	return joint_limits if limits_on and clip != ROM_ID else {}


## Reproduce en bucle un clip o pone una pose fija (animations.entries()); "" los quita y vuelve a la pose de antes.
## Devuelve false si no existe.
func set_animation(id: String) -> bool:
	var turns: Dictionary = {} if id == "" or animations == null else animations.pose_turns(id)
	if id == ROM_ID and rom != null:
		rom_time = 0.0
		turns = rom.turns_at(0.0)
	elif id != "" and turns.is_empty() and (animations == null or not animations.play(id)):
		return false
	if retarget != null:  # F49: de un clip a otro, la pose pasa suave (PoseRetarget.BLEND)
		var from_clip := clip != "" and clip != ROM_ID and pose_turns.is_empty()
		if from_clip and id != "" and id != ROM_ID and turns.is_empty():
			retarget.start_blend()
		else:
			retarget.stop_blend()
	clip = id
	pose_turns = turns
	set_values(values)
	frame_character()
	return true


func _process(delta: float) -> void:
	_fit_shadow()  # SH.14
	if species != null and BodyMaterial.is_soft(species.mesh):  # SH.6b: la banda sigue a la cabeza; D23b: y la sombra de cara
		var head := head_transform()
		(species.mesh.material_override as ShaderMaterial).set_shader_parameter("hair_head", head)
		for mesh: MeshInstance3D in hair.values():
			(mesh.material_override as ShaderMaterial).set_shader_parameter("hair_head", head)
	# Paso P.8a: con Ctrl, el cursor es una mano (Ctrl + arrastrar desplaza la cámara: orbit_camera.gd).
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if Input.is_key_pressed(KEY_CTRL) else CURSOR_ARROW
	if clip == ROM_ID:
		rom_time += delta
		pose_turns = rom.turns_at(rom_time)
		for bone in mini(t_rotations.size(), species.skeleton.get_bone_count()):  # PE.4b: el pelo quita y pone huesos
			species.skeleton.set_bone_pose_rotation(bone, t_rotations[bone])
			species.skeleton.set_bone_pose_position(bone, t_positions[bone])
		StaticPose.apply(species.skeleton, pose_turns, animations.hips, animations.feet)
	elif clip != "" and pose_turns.is_empty():
		animations.advance(delta)
		retarget.apply(delta)  # F49: con delta avanza la mezcla entre clips
	life_step(delta)
	_update_gaze()
	grip_hands()
	if style != null:  # D11a: formas correctivas del hombro según la pose
		(style as StyleView).pose_correctives()
	light_time += delta
	for light: Light3D in get_tree().get_nodes_in_group(PieceLight.GROUP):  # M39: también las del estudio
		PieceLight.flicker(light, light_time)


## M38: cierra los dedos de cada mano con una pieza en socket_hand_r o socket_hand_l (encima de la animación o la pose)
## y abre la que la suelta. Ninguna pose fija mueve los dedos: al soltar, su reposo es lo que tenían.
func grip_hands() -> void:
	if species == null:
		return
	var held := []
	for key: String in accessories:
		held.append([accessories[key].bone_name, library.piece(key.get_base_dir(), key.get_file())])
	var now := HandGrip.hands(held)
	for side: String in grips:
		if not now.has(side):
			HandGrip.open(species.skeleton, side)
	HandGrip.apply(species.skeleton, now)
	grips = now


## M34: avanza el parpadeo. Se respeta lo del usuario: con una expresión puesta a mano no se toca nada.
func life_step(delta: float) -> void:
	if species == null:
		return
	var active := life_on and expression == ""
	var was := life.blink
	if active:
		life.step(delta)
	else:
		life.reset()
	if life.blink > 0.0 or was > 0.0:  # al volver a 0 se escribe una vez más
		for mesh: MeshInstance3D in [species.mesh] + updater.pieces:
			EyeLife.apply_blink(mesh, life.blink)


## M34: los ojos no se mueven solos con una animación o una pose que ya llevan los huesos de los ojos.
func _life_moves_eyes() -> bool:
	return life_on and expression == "" and clip == "" and not pose_turns.has("LeftEye") and not pose_turns.has("RightEye")


## Paso OV.1: los ojos miran según gaze_mode (como mucho EyeGaze.MIRADA_MAX), el iris sigue a sus huesos y el reflejo,
## a la luz principal de la vista.
func _update_gaze() -> void:
	if species == null or species.eyes.is_empty() or eyes.is_empty() or camera == null:
		return
	var skeleton: Skeleton3D = species.skeleton
	match gaze_mode:
		"camara":
			EyeGaze.aim(skeleton, species.eyes, camera.global_position)
		"raton":
			EyeGaze.aim(skeleton, species.eyes, _mouse_target())
		_:
			EyeGaze.rest(skeleton)
	if _life_moves_eyes():
		EyeLife.nudge(skeleton, life.eye)  # M34
	EyeGaze.apply(skeleton, species.eyes, eyes)
	var toward := light.global_transform.basis.z
	for mesh: MeshInstance3D in eyes:
		if String(mesh.name).begins_with("ojo_") and mesh.material_override != null and mesh.material_override.next_pass != null:
			(mesh.material_override.next_pass as ShaderMaterial).set_shader_parameter("light_world", toward)


## Paso OV.1: el punto del mundo bajo el ratón, a la distancia de la cámara al personaje (fuera de la vista: la cámara).
func _mouse_target() -> Vector3:
	var at := get_local_mouse_position()
	if not Rect2(Vector2.ZERO, size).has_point(at):
		return camera.global_position
	var scale := Vector2(viewport.size) / size
	return camera.project_position(at * scale, camera.global_position.distance_to(camera.target))


## Exporta en pose T, sea cual sea la pose de la vista (el exportador la fija), con el .tres al lado.
func export_glb(path: String, use_cache := true, for_blender := false) -> Error:
	var job := start_export(use_cache, for_blender)
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	GlbExporter.compute(job)
	return finish_export(job, path)


## Paso P.1: exportar en partes (body_actions.gd hace en un hilo GlbExporter.compute_bake y GlbExporter.compute, con
## GlbExporter.after_bake entre las dos, paso OPT.3b). start_export lee el personaje tal como está ahora; lo que cambie
## después no entra en el archivo.
## OPT.3a: con las formas de la caché de la vista; use_cache = false las pide a la malla (para comparar en las pruebas).
## F41: for_blender = perfil Blender (GlbExporter, D64): huesos sin los ejes del perfil y solo el .glb.
## M14: cull = borrar la piel tapada por la ropa (GlbExporter, SkinCull). M36: damage = zonas de daño (DamageZones).
## D16: poly_ratio < 1 = menos triángulos en el cuerpo, las prendas y el pelo (PolyLevels).
## M40: game = optimizado para juego (una malla, un material y un atlas: GameMerge). M40b2: con su .tres (GameToon) y su .tscn.
func start_export(use_cache := true, for_blender := false, cull := false, damage := false, game := false,
		poly_ratio := 1.0) -> Dictionary:
	var cache: Variant = style.shape_cache() if use_cache and style != null else null
	var job := GlbExporter.start(species.mesh, species.skeleton, species.manifest["bones"]["sockets"], true,
		pieces.values() + piercing_meshes, accessories.values(), eyes, species.eyes, cache, for_blender, cull, damage)  # AC.6b: con los ojos; PO.4a
	job["hair"] = HairScene.read(hair_physics.values()[0]) if not hair_physics.is_empty() else {}  # PE.5: un solo peinado
	job["hair_toon"] = ExportScene.hair_of(hair.values()[0]) if not hair.is_empty() else {}  # D29b: su toon, al .tscn
	job["fisica"] = piece_physics.values().filter(func(state: Dictionary) -> bool: return state["simulador"] != null).map(
		func(state: Dictionary) -> Dictionary: return HairScene.read(state["simulador"]))  # D6a
	if game:  # M40
		job["game"] = true
		job["game_toon"] = GameToon.make(species.mesh)  # M40b2
	if poly_ratio < 1.0:  # D16: las piezas (prendas y pelo); ni ojos, ni piercings, ni accesorios rígidos
		job["poly_ratio"] = poly_ratio
		job["poly_names"] = pieces.values().map(func(p: MeshInstance3D) -> StringName: return p.name)
	return job


## Paso F40: también <archivo>.tscn, lista para «play» (ExportScene): el .tres al cuerpo, el primer clip en autoplay y,
## con un peinado con cadenas, la física del pelo (HairScene, PE.5). D29b: con peinado, también su toon (<archivo>_pelo.tres).
func finish_export(job: Dictionary, path: String) -> Error:
	var ctx := finish_export_begin(job)
	var prepared := {"error": ERR_INVALID_DATA}
	if ctx["character"] != null:
		prepared = GlbExporter.write_prepare(ctx["character"])
		GlbExporter.write_part(prepared, path)
	return finish_export_end(ctx, job, path, prepared["error"])


## M43: finish_export partido para hacer lo lento en un hilo (body_actions.gd): begin (principal) crea el personaje;
## GlbExporter.write_prepare (principal) monta el documento, write_part (hilo) escribe a un temporal; end (principal) lo pone en su sitio y guarda lo demás.
func finish_export_begin(job: Dictionary) -> Dictionary:
	var character := GlbExporter.finish(job)
	var ctx := {"character": character, "hair": null, "scene": {}, "fisica": []}
	if job["for_blender"] or character == null:  # F41 (D64): solo el .glb
		return ctx
	var game: bool = job.get("game", false)  # M40b2: la malla junta lleva el pelo; su toon va en game_toon
	var stand_in := _body_stand_in(character, job.get("game_body", {}))  # M40b2: los choques, con el cuerpo solo
	ctx["hair"] = HairScene.measure(job["hair"], character) if job["hair"] else null
	ctx["fisica"] = job.get("fisica", []).map(func(data: Dictionary) -> SpringBoneSimulator3D: return HairScene.measure(data, character))
	if stand_in:
		stand_in.get_parent().remove_child(stand_in)
		stand_in.free()
	ctx["scene"] = ExportScene.read(character, animations, retarget.limits if retarget else {}, species.skeleton,
		HEAD_CENTER_UP, {} if game else job.get("hair_toon", {}))  # D29: los ejes y el centro de la cabeza; D29b: el toon del pelo
	if game:
		ctx["scene"]["atlas"] = true
	return ctx


## M40b2: con la malla junta, una copia del cuerpo de antes de juntar como primer hijo del esqueleto (lo que mide
## HairScene); null si no hace falta. Quitarla antes de leer la escena.
func _body_stand_in(character: Node3D, body: Dictionary) -> MeshInstance3D:
	if body.is_empty():
		return null
	var skeleton := character.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var stand_in := MeshInstance3D.new()
	stand_in.mesh = body["mesh"]
	stand_in.skin = body["skin"]
	skeleton.add_child(stand_in)
	skeleton.move_child(stand_in, 0)
	return stand_in


func finish_export_end(ctx: Dictionary, job: Dictionary, path: String, write_error: Error) -> Error:
	var character: Node3D = ctx["character"]
	if character == null:
		return ERR_INVALID_DATA
	var only_glb: bool = job["for_blender"]
	var toon: ShaderMaterial = job.get("game_toon", job["toon"])  # M40b2
	var error := GlbExporter.write_end(character, null if only_glb else toon, path, write_error)
	var hair: SpringBoneSimulator3D = ctx["hair"]
	if error == OK and not only_glb:
		error = ExportScene.save(path, ctx["scene"], HairScene.prepare(hair) if hair else null,
			ctx["fisica"].map(func(simulator: SpringBoneSimulator3D) -> SpringBoneSimulator3D: return HairScene.prepare(simulator)))
	if hair:
		hair.free()
	for simulator: SpringBoneSimulator3D in ctx["fisica"]:
		simulator.free()
	return error


## Informe del banco de pruebas (paso 5.4): comprobaciones del personaje que se exporta y, si hay una pose fija o un
## clip, las medidas de malla en esa pose. Tarda (hornea): llamarlo al pedir el informe, no en cada fotograma.
func check_report() -> Array[Dictionary]:
	var baked: Node3D = CharacterBaker.bake(species.mesh, species.skeleton, true)
	var character: Node3D = Sockets.to_nodes(baked, species.manifest["bones"]["sockets"])
	baked.free()
	if character == null:
		return [{"id": "anclajes", "nivel": "error", "texto": "No se pudo hornear el personaje", "huesos": PackedStringArray()}]
	var results: Array[Dictionary] = CharacterChecks.run(character, species.manifest)
	if clip != "":
		character.visible = false
		viewport.add_child(character)  # StaticPose lee poses globales: dentro del árbol están al día
		results.append_array(_pose_report(character))
	character.free()
	return results


func _pose_report(character: Node3D) -> Array[Dictionary]:
	var skeleton: Skeleton3D = character.find_children("*", "Skeleton3D", true, false)[0]
	var mesh: MeshInstance3D = character.find_children("*", "MeshInstance3D", true, false)[0]
	if not pose_turns.is_empty():
		StaticPose.apply(skeleton, pose_turns, animations.hips, animations.feet, pose_limits())
		return MeshChecks.run(mesh, skeleton)
	var copy := PoseRetarget.new(animations.skeleton, skeleton, animations.bones, animations.hips)
	copy.limits = retarget.limits
	copy.capture()
	var now: float = animations.player.current_animation_position
	var samples: Array[Dictionary] = []
	for i in REPORT_INSTANTS:
		animations.seek(animations.length() * i / REPORT_INSTANTS)
		copy.apply()
		samples.append_array(MeshChecks.run(mesh, skeleton))
	animations.seek(now)
	retarget.apply()
	return _worst_findings(samples)


## De varias mediciones: cada hallazgo (medida y huesos) una vez, con su peor valor; y, de cada medida sin hallazgos,
## su «bien» de mayor valor.
static func _worst_findings(samples: Array[Dictionary]) -> Array[Dictionary]:
	var found := {}
	for result in samples:
		var key: String = result["id"] + ("|" + ",".join(result["huesos"]) if result["nivel"] != "bien" else "")
		if not found.has(key) or result["valor"] > found[key]["valor"]:
			found[key] = result
	var results: Array[Dictionary] = []
	for key: String in found:
		if key.contains("|") or not found.keys().any(func(k: String) -> bool: return k.begins_with(key + "|")):
			results.append(found[key])
	return results


## Encuadra el personaje en la pose de ahora (caja de una muestra de vértices, character_box.gd).
func frame_character() -> void:
	if species == null or species.mesh == null:
		return
	if character_box == null:
		character_box = CharacterBox.new(species.mesh)
	var to_world: Transform3D = species.mesh.global_transform if species.mesh.is_inside_tree() else Transform3D.IDENTITY
	var box: AABB = to_world * character_box.measure(species.mesh, species.skeleton)
	var size := Vector2(viewport.size)
	camera.frame(box, size.x / size.y if size.y > 0 else 1.0)


## Paso IU.10a: pista centrada abajo; no tapa el ratón.
func _add_hint() -> void:
	hint = Label.new()
	hint.text = HINT
	hint.mouse_filter = MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hint.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 24)
	add_child(hint)
	camera.rotated.connect(_on_first_rotation, CONNECT_ONE_SHOT)


func _on_first_rotation() -> void:
	hint.visible = false
	SettingsFile.set_hint_seen(true)


## Paso IU.7a: clic sin arrastrar (menos de CLICK_SLOP px) → rayo → zone_touched. Ctrl y la rueda no cuentan.
## D1c: con skin_click puesto, el clic va a él (el vértice tocado, o −1) en lugar de a zone_touched, aunque «Tocar
## zonas» esté apagado.
func _gui_input(event: InputEvent) -> void:
	if not zone_brush.is_empty() and species != null and _paint_input(event):  # M61c
		accept_event()
		return
	if skin_click.is_valid() and species != null and event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT and not event.ctrl_pressed:
		if event.pressed:
			press_at = event.position
		elif press_at.distance_to(event.position) < CLICK_SLOP:
			skin_click.call(vertex_at(event.position))
		return
	if not touch_zones or species == null:
		return
	if event is InputEventMouseMotion:
		_on_mouse_moved(event)
		return
	if not event is InputEventMouseButton:
		return
	if event.button_index != MOUSE_BUTTON_LEFT or event.ctrl_pressed:
		return
	if event.pressed:
		press_at = event.position
	elif press_at.distance_to(event.position) < CLICK_SLOP:
		var zone := zone_at(event.position)
		if zone != "":
			zone_touched.emit(zone)


## M61c: el pincel de zonas. Pulsar sobre la pieza empieza un trazo; fuera, no (la cámara gira). true si lo usó.
func _paint_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.ctrl_pressed:
		if event.pressed:
			return begin_zone_stroke(event.position)
		if stroking:
			end_zone_stroke()
			return true
	elif event is InputEventMouseMotion and stroking:
		continue_zone_stroke(event.position)
		return true
	return false


## Paso IU.7b: con un botón pulsado (girar, desplazar) no hay tinta; quieto, se lanza el rayo al acabar el Timer.
func _on_mouse_moved(event: InputEventMouseMotion) -> void:
	hover_at = event.position
	if event.button_mask != 0:
		hover_timer.stop()
		highlight("", hover_at)
	else:
		hover_timer.start()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and hover_timer != null:
		hover_timer.stop()
		highlight("", hover_at)


## Paso IU.7b: tiñe la zona (o nada con "") y pone la etiqueta junto a at (coordenadas de la vista).
func highlight(zone: String, at: Vector2) -> void:
	highlighted = zone
	zone_label.visible = zone != ""
	var overlay: Material = null
	if zone != "":
		var mask := PackedFloat32Array()
		mask.resize(64)
		for bind in mini(zone_ray.bind_zones.size(), 64):
			mask[bind] = 1.0 if zone_ray.bind_zones[bind] == zone else 0.0
		zone_material.set_shader_parameter("zone_mask", mask)
		overlay = zone_material
		zone_label.text = "%s · clic para editar" % zone
		zone_label.position = at + Vector2(18, 18)
	species.mesh.material_overlay = overlay
	style.material_overlay = overlay


## IB.3: Ver › Mostrar las zonas: tiñe las zonas dadas (sin etiqueta); [] = ninguna.
func highlight_zones(zones: Array) -> void:
	if species == null or species.mesh == null:
		return
	if zone_ray == null:
		zone_ray = ZoneRay.new(species.mesh)
	var overlay: Material = null
	if not zones.is_empty():
		var mask := PackedFloat32Array()
		mask.resize(64)
		for bind in mini(zone_ray.bind_zones.size(), 64):
			mask[bind] = 1.0 if zone_ray.bind_zones[bind] in zones else 0.0
		zone_material.set_shader_parameter("zone_mask", mask)
		overlay = zone_material
	species.mesh.material_overlay = overlay
	style.material_overlay = overlay


## IB.3: vista «Cara»: de frente y cerca de la cabeza (zoom_steps pasos de rueda; negativos acercan).
func look_face(zoom_steps: float) -> void:
	if camera == null or species == null:
		return
	camera.look_view("frente")
	var skeleton: Skeleton3D = species.skeleton
	var bone := skeleton.find_bone("Head")
	if bone >= 0:
		camera.center_on(skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin)
	camera.zoom = 1.0
	camera.zoom_by(zoom_steps)


func _add_zone_label() -> void:
	zone_material = ShaderMaterial.new()
	zone_material.shader = ZONE_SHADER
	zone_label = Label.new()
	zone_label.theme_type_variation = "EtiquetaZona"  # IU.12: con fondo, que la malla no la tape
	zone_label.mouse_filter = MOUSE_FILTER_IGNORE
	zone_label.visible = false
	add_child(zone_label)


## Paso IU.7a: enciende o apaga el clic en el cuerpo; al encenderlo prepara el rayo.
func set_touch_zones(on: bool) -> void:
	touch_zones = on
	if not on and species != null and species.mesh != null:
		hover_timer.stop()
		highlight("", hover_at)
	if on and zone_ray == null and species != null and species.mesh != null:
		zone_ray = ZoneRay.new(species.mesh)


## Zona del cuerpo bajo un punto de la vista; "" si no toca. Lee la pose y las formas de ahora.
## at: lo que ve el usuario (con el espejo puesto, la imagen está volteada: se deshace aquí).
func zone_at(at: Vector2) -> String:
	if camera.mirrored:
		at.x = size.x - at.x
	_refresh_ray()
	return zone_ray.pick(camera.project_ray_origin(at), camera.project_ray_normal(at))


## D1c: el vértice del cuerpo bajo un punto de la vista (pose y formas de ahora; con espejo, como zone_at); −1 si no toca.
func vertex_at(at: Vector2) -> int:
	if camera.mirrored:
		at.x = size.x - at.x
	_refresh_ray()
	return zone_ray.nearest_vertex(camera.project_ray_origin(at), camera.project_ray_normal(at))


## Paso F13: dónde toca un rayo del mundo el cuerpo (pose de ahora); Vector3.INF si no toca.
func point_at(from: Vector3, direction: Vector3) -> Vector3:
	if species == null or species.mesh == null:
		return Vector3.INF
	_refresh_ray()
	zone_ray.nearest_vertex(from, direction)
	return zone_ray.hit_world


func _refresh_ray() -> void:
	if zone_ray == null:
		zone_ray = ZoneRay.new(species.mesh)
	zone_ray.refresh(species.mesh, species.skeleton)


## Paso F13: espejo de la vista, solo la imagen (no cambia el personaje ni lo exportado). Lo enciende la tecla M, el
## botón de la barra de vistas o este método; el degradado y los textos no se voltean.
func set_mirror(on: bool) -> void:
	camera.mirrored = on


func _on_mirror_changed(on: bool) -> void:
	if on and material == null:
		var flip := Shader.new()
		flip.code = "shader_type canvas_item;\nvoid fragment() { COLOR = texture(TEXTURE, vec2(1.0 - UV.x, UV.y)); }"
		material = ShaderMaterial.new()
		material.shader = flip
	elif not on:
		material = null


## Paso IU.3: colores del degradado de detrás (tokens vista_centro → vista_borde).
func set_dark(dark: bool) -> void:
	var colors := Tokens.palette(dark)
	var gradient: Gradient = background.texture.gradient
	gradient.colors = PackedColorArray([colors["vista_centro"], colors["vista_borde"]])
	zone_material.set_shader_parameter("tint", colors["acento"])  # paso IU.7b


## Paso SL.6: luz de vista previa (preview_light.gd): principal, contraluz, relleno (ambiente) y resplandor. Solo se ve
## aquí y en el estudio.
func set_preview_light(values: Dictionary) -> void:
	light.rotation_degrees = PreviewLight.rotation(values["giro"], values["altura"])
	light.light_energy = values["intensidad"]
	light.light_color = values["color"]
	back_light.rotation_degrees = PreviewLight.rotation(values["contraluz_giro"], PreviewLight.BACK_HEIGHT)
	back_light.light_energy = values["contraluz"]
	back_light.light_color = values["contraluz_color"]
	back_light.visible = values["contraluz"] > 0.0
	back_light_2.rotation_degrees = PreviewLight.mirrored(values["contraluz_giro"], PreviewLight.BACK_HEIGHT)  # SH.15
	back_light_2.light_energy = values["contraluz"] * values["contraluz_doble"]
	back_light_2.light_color = values["contraluz_color"]
	back_light_2.visible = back_light_2.light_energy > 0.0
	environment.ambient_light_energy = values["relleno"]
	environment.ambient_light_color = values["relleno_color"]
	set_glow(values["resplandor"])


## Paso SL.2 (D63): resplandor de la vista (también en el estudio, que usa esta vista); 0 = apagado, como antes. Solo
## brilla lo que pasa de GLOW_THRESHOLD (brillos de piel, borde, neón), sumado. No se guarda en el personaje ni se exporta.
func set_glow(strength: float) -> void:
	if environment == null:
		return
	environment.glow_enabled = strength > 0.0
	environment.glow_intensity = clampf(strength, 0.0, 1.0) * GLOW_MAX
	environment.glow_hdr_threshold = GLOW_THRESHOLD
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.glow_bloom = 0.0


func get_glow() -> float:
	return environment.glow_intensity / GLOW_MAX if environment != null and environment.glow_enabled else 0.0


func _add_background() -> void:
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.45)
	texture.fill_to = Vector2(1.05, 1.05)
	background = TextureRect.new()
	background.texture = texture
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.show_behind_parent = true
	background.mouse_filter = MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(background)
	set_dark(SettingsFile.get_dark())


func _add_world() -> void:
	environment = Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.0  # SH.3b: toon_soft suma el ambiente; 0 mantiene el aspecto de SH.2
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	light = DirectionalLight3D.new()
	light.rotation_degrees = LIGHT_ANGLES
	viewport.add_child(light)
	back_light = _add_back_light()
	back_light_2 = _add_back_light()  # SH.15
	camera = OrbitCamera.new()
	camera.pick_point = point_at  # paso F13: zoom hacia el ratón y doble clic
	camera.mirror_changed.connect(_on_mirror_changed)
	viewport.add_child(camera)
	add_child(ViewBar.new(camera))


## SL.6: un contraluz, sin sombra y apagado hasta que se le da intensidad.
func _add_back_light() -> DirectionalLight3D:
	var made := DirectionalLight3D.new()
	made.visible = false
	made.light_specular = 0.0  # SH.12: luz de acento: no tiñe lo que no alcanza (toon_soft, main_light)
	viewport.add_child(made)
	return made


func _load_character() -> String:
	var folder := _data_folder()
	species = SpeciesData.new()
	if species.load_folder(folder):
		return species.error
	var loaded := Preset.from_text(species.preset_text(), SPECIES, species.sliders)
	if loaded["error"]:
		return loaded["error"]
	viewport.add_child(species.scene)
	updater = CharacterUpdater.new(species)
	piercing_points = PiercingPoints.read(species.piercing_points, species.mesh.mesh.surface_get_array_len(0))  # PO.4a
	library = PackLibrary.new()  # paso AB.4
	materials = MaterialLibrary.new()  # MZ.2
	for warning: String in materials.load_all():
		push_warning(warning)
	BodyMaterial.use_skin_library(materials)  # M75: la piel ve los propios de esta biblioteca
	rescan_packs()
	BodyMaterial.apply(species.mesh)
	BodyMaterial.set_skin_zones(species.mesh, species.skin_zones)
	BodyMaterial.set_skin_maps(species.mesh, species.skin_regions, species.skin_makeup, species.skin_thickness,
		species.skin_relief, species.face_shadow)  # PO.2, SL.3, M69c: relieve; D23b: sombra de cara
	Preset.apply_look(species.mesh, loaded)
	_set_shadow(_casts_shadow())  # M8: lo dice el archivo del estilo
	set_values(loaded["valores"])
	eyes = EyeMesh.build(species.mesh, species.skeleton, species.eyes)
	for eye in eyes:  # siguen a las formas; no son piezas del pack
		updater.pieces.append(eye)
		BodyPiece.follow(eye, species.mesh)
		if String(eye.name).begins_with("ceja_"):  # AC.6c.4a
			_copy_brow(eye)
	style = StyleView.new()
	style.setup(species.mesh, species.skeleton)
	style.refresh()
	floor_shadow = FloorShadow.new()
	viewport.add_child(floor_shadow)
	floor_shadow.setup(species.skeleton)
	_load_animations(folder.path_join("../animaciones").path_join(ANIMATIONS + ".json").simplify_path())
	return ""


## Paso 13.3d: vuelve a leer los packs de serie (junto a los datos) y los del usuario; al acabar, packs_changed.
func rescan_packs() -> void:
	var base := _data_folder().path_join("../../packs").simplify_path()
	var roots := PackedStringArray([base, PackLibrary.USER_ROOT] if Platform.can("packs_usuario") else [base])  # M50
	for warning: String in library.scan(roots):
		push_warning(warning)
	library.hidden = {}  # paso 13.3g
	for key: String in SettingsFile.get_hidden_pieces():
		library.hidden[key] = true
	packs_changed.emit()


## Paso 13.3g: quita una pieza de la biblioteca (y del personaje, si la lleva): una propia se borra de verdad y las
## demás se ocultan. Devuelve el error ("" si fue bien).
func remove_piece(pack_id: String, piece_id: String) -> String:
	if library.piece(pack_id, piece_id).is_empty():
		return "la pieza %s del pack %s no existe" % [piece_id, pack_id]
	var own: bool = library.is_own(pack_id)
	for key: String in pieces.keys() + accessories.keys():  # la propia se lleva su carpeta: fuera todo su pack
		if key.get_base_dir() == pack_id and (own or key.get_file() == piece_id):
			set_piece(pack_id, key.get_file(), false)
	var error := ""
	if not own:
		SettingsFile.hide_piece(pack_id.path_join(piece_id))
	elif library.delete_own(pack_id) != OK:
		error = "no se puede borrar la pieza %s" % piece_id
	rescan_packs()
	return error


## Paso 13.3g: vuelven a verse todas las piezas ocultas (las borradas no vuelven).
func restore_pieces() -> void:
	SettingsFile.restore_pieces()
	rescan_packs()


## Paso AB.4: pone (on) o quita una pieza que sigue al cuerpo. Quita la que ocupe su ranura o choque con ella (PackLibrary.conflicts).
## Devuelve false si no se pudo poner (no existe, está oculta, no sigue al cuerpo o su archivo no vale).
func set_piece(pack_id: String, piece_id: String, on: bool) -> bool:
	var key := pack_id.path_join(piece_id)
	if on and library.is_hidden(pack_id, piece_id):  # paso 13.3g
		return false
	var known: Dictionary = library.piece(pack_id, piece_id)
	if accessories.has(key) or RigidPiece.is_rigid(known):  # pasos AB.11 y 13.3d
		return _set_accessory(key, known, on)
	if not on or pieces.has(key):
		if not on and pieces.has(key):
			updater.pieces.erase(pieces[key])
			if hair_physics.has(key):  # paso PE.4b: primero el simulador, luego la malla y al final sus huesos
				hair_physics[key].free()
				hair_physics.erase(key)
				BodyPiece.detach(pieces[key])
				PieceChains.remove(species.skeleton, HairChains.PREFIX)  # D6a: los de otras piezas siguen bien
			elif piece_physics.has(key):  # D6a: igual
				if piece_physics[key]["simulador"] != null:
					piece_physics[key]["simulador"].free()
				piece_physics.erase(key)
				BodyPiece.detach(pieces[key])
				PieceChains.remove(species.skeleton, PieceChains.prefix_of(key))
			else:
				BodyPiece.detach(pieces[key])
			pieces.erase(key)
			piece_zones.erase(key)  # MZ.2
			piece_lengths.erase(key)  # M15
			piece_adjusts.erase(key)  # M17
			hair.erase(key)
			contained.erase(key)  # D7
			_update_hide()
			_update_contain()  # D7: lo que esta tenía dentro vuelve a su malla
			pieces_changed.emit()
		return true
	var card: Dictionary = library.piece(pack_id, piece_id)
	if card.is_empty() or not card["sigue_al_cuerpo"]:
		return false
	var mesh: MeshInstance3D
	if card.has("derivada"):  # paso AB.9a: hecha con caras del cuerpo
		mesh = BodyDerived.build(species.mesh, species.skeleton, card["derivada"]["mascara"], card["derivada"]["separacion"])
		if mesh != null:
			BodyPiece.hang(mesh, species.skeleton)
	elif card.has("corte"):  # paso AB.5: recortada de otra pieza (las mallas)
		var whole: MeshInstance3D = BodyPiece.attach(library.load_piece(pack_id, card["corte"]["de"]), species.skeleton)
		if whole != null:
			mesh = GarmentCut.cut(whole, species.skeleton, species.joints, card["corte"])
			BodyPiece.detach(whole)
		if mesh != null:
			mesh.name = piece_id.capitalize()
			BodyPiece.hang(mesh, species.skeleton)
	else:
		mesh = BodyPiece.attach(library.load_piece(pack_id, piece_id, BodyMaterial.style_id(species.mesh)), species.skeleton)  # M68
		if mesh != null and card.has("por_estilo"):
			mesh.set_meta("archivo", library.piece_file(pack_id, piece_id, BodyMaterial.style_id(species.mesh)))
		if mesh != null and card.has("mapa"):  # paso MP.1b: formas calculadas desde el mapa
			var error := BodyFit.fit_file(mesh, species.mesh, library.map_file(pack_id, piece_id), species.folder,
				card.get("holgura", true))  # D22: «holgura»: false, sin suavizar la tela suelta
			if error != "":
				push_warning("pieza %s: %s" % [key, error])
				BodyPiece.detach(mesh)
				mesh = null
	if mesh == null:
		return false
	if card["ranura"] != PackLibrary.MULTI_SLOT:
		for other: String in pieces.keys():
			if PackLibrary.conflicts(library.piece(other.get_base_dir(), other.get_file()), card):
				set_piece(other.get_base_dir(), other.get_file(), false)
	BodyMaterial.apply(mesh, true, BodyMaterial.is_soft(species.mesh))  # AB.6: se adelanta y tapa la piel que asoma
	StyleLibrary.use(mesh, BodyMaterial.style_id(species.mesh), true)  # M8: el estilo del cuerpo (anime o clásico: nada)
	BodyMaterial.set_depth_pull(mesh, BodyMaterial.PIECE_PULL * LAYERS.get(card["ranura"], 1))  # D8: también su contorno
	var color: Color = library.color_of(card)  # el de partida, de pack.json
	BodyMaterial.set_color(mesh, "skin_color", color)
	BodyMaterial.set_color(mesh, "garment_color", color)
	var texture: Image = library.texture(pack_id, piece_id)  # M63: su textura (pack.json), teñida por el color
	if texture != null:
		BodyMaterial.set_base_texture(mesh, PieceImport.texture_of(texture))
	var finish: Dictionary = BodyMaterial.get_finish(species.mesh)
	for name: String in finish:
		BodyMaterial.set_finish(mesh, name, finish[name])
	_copy_line(mesh)
	BodyMaterial.set_line_zone(mesh, "piezas", BodyMaterial.line_colors_of(species.mesh))  # F115: el contorno elegido
	pieces[key] = mesh
	_set_zones(key, card, [mesh], color)  # MZ.2
	if card["ranura"] == HAIR_SLOT:
		HairColors.add_coords(mesh, species.skeleton)  # M22: antes de las cadenas, que rehacen la malla con ella
		hair[key] = mesh
		_copy_band(mesh)
	updater.pieces.append(mesh)
	BodyPiece.follow(mesh, species.mesh)
	if card["ranura"] == HAIR_SLOT:  # paso PE.4b: cadenas y simulador (con el cuerpo de ahora)
		var simulator := HairPhysics.attach(species.skeleton, HairChains.build(mesh, species.skeleton), species.mesh,
			HairPhysics.settings_of(card))  # F12: los valores del peinado
		if simulator != null:
			hair_physics[key] = simulator
	elif not PieceChains.entries_of(card).is_empty():  # D6a
		piece_physics[key] = {"simulador": null, "malla": mesh.mesh, "binds": mesh.skin.get_bind_count()}
		_hang_chains(key)
	_update_hide()
	_update_contain()  # D7
	pieces_changed.emit()
	return true


## PO.4a: pone la lista de piercings (PiercingPiece.clean; tipo o punto desconocidos se guardan pero no se pintan):
## quita las mallas de antes y cuelga las nuevas con el estilo, el acabado y la línea de las piezas.
func set_piercings(list: Array) -> void:
	for mesh in piercing_meshes:
		updater.pieces.erase(mesh)
		BodyPiece.detach(mesh)
	piercing_meshes.clear()
	piercings = PiercingPiece.clean(list)
	var finish: Dictionary = BodyMaterial.get_finish(species.mesh)
	for mesh in PiercingPiece.build_all(piercings, species.mesh, species.skeleton, piercing_points,
			BodyMaterial.is_soft(species.mesh)):
		StyleLibrary.use(mesh, BodyMaterial.style_id(species.mesh), true)
		for name: String in finish:
			BodyMaterial.set_finish(mesh, name, finish[name])
		_copy_line(mesh)
		BodyMaterial.set_line_zone(mesh, "piezas", BodyMaterial.line_colors_of(species.mesh))
		updater.pieces.append(mesh)
		BodyPiece.follow(mesh, species.mesh)
		piercing_meshes.append(mesh)


## PO.4a: los piercings, sobre las formas de ahora (sus expresiones, con los pesos del cuerpo).
func _place_piercings() -> void:
	PiercingPiece.place_all(piercing_meshes, species.mesh)
	for mesh in piercing_meshes:
		BodyPiece.follow(mesh, species.mesh)


## Paso 12.1b: la piel que tapan las piezas puestas no se dibuja (máscaras unidas en el material del cuerpo).
func _update_hide() -> void:
	var images: Array[Image] = []
	for key: String in pieces:
		if not SkinCull.see_through(pieces[key]):  # F70: una pieza transparente no oculta piel (la misma regla que M14)
			images.append(_hide_image(key))
	BodyMaterial.set_hide_mask(species.mesh, SkinHide.union(images))


## M15: la máscara de la pieza, sin la piel que su largo deja a la vista (guardada hasta que cambie el largo).
func _hide_image(key: String) -> Image:
	var image: Image = library.hide_image(key.get_base_dir(), key.get_file())
	var entry: Dictionary = piece_lengths.get(key, {})
	if image == null or entry.get("cortes", {}).is_empty():
		return image
	if not entry.has("mascara"):
		var kinds: Array = GarmentLength.FIELD.keys()
		if body_lengths.is_empty():
			body_lengths = GarmentLength.fields(species.mesh.mesh.surface_get_arrays(0), species.mesh.skin, species.skeleton,
				species.joints, kinds)
		var arrays: Array = species.mesh.mesh.surface_get_arrays(0)
		entry["mascara"] = GarmentLength.trim_mask(image, arrays[Mesh.ARRAY_TEX_UV], arrays[Mesh.ARRAY_INDEX],
			body_lengths, entry["cortes"])
	return entry["mascara"]


## M15: los largos que admite la pieza puesta, con su valor (0–2, M71b; 1 = el de la prenda). {} si no admite ninguno.
func lengths_of(key: String) -> Dictionary:
	var found := {}
	if not pieces.has(key):
		return found
	var values: Dictionary = piece_lengths.get(key, {}).get("valores", {})
	for kind: String in GarmentLength.kinds_of(library.piece(key.get_base_dir(), key.get_file())):
		found[kind] = values.get(kind, 1.0)
	return found


## M15: cambia un largo de la pieza puesta (recorta su malla y su máscara de piel; M71b: de 1 a 2, la alarga). false
## si no lo admite.
func set_piece_length(key: String, kind: String, value: float) -> bool:
	if not lengths_of(key).has(kind) or not is_finite(value):
		return false
	_length_entry(key)["valores"][kind] = clampf(value, 0.0, GarmentLength.MAX_VALUE)
	_retrim(key)
	return true


## M71a: si la pieza puesta lleva dobladillo al acortarla.
func hem_of(key: String) -> bool:
	return piece_lengths.get(key, {}).get("dobladillo", false)


## M71a: pone o quita el dobladillo de la pieza puesta (solo se ve con algún largo < 1). false si no tiene largos.
func set_piece_hem(key: String, on: bool) -> bool:
	if lengths_of(key).is_empty():
		return false
	_length_entry(key)["dobladillo"] = on
	_retrim(key)
	return true


## M15: lo guardado del largo de la pieza puesta (su malla entera y sus medidas, al primer uso).
func _length_entry(key: String) -> Dictionary:
	var mesh: MeshInstance3D = pieces[key]
	var entry: Dictionary = piece_lengths.get_or_add(key, {"valores": {}, "entera": _unsqueezed(key)})  # D7: sin meter
	if not entry.has("medidas"):
		entry["medidas"] = GarmentLength.fields(entry["entera"].surface_get_arrays(0), mesh.skin, species.skeleton,
			species.joints, lengths_of(key).keys())
	return entry


## M15: recorta la malla y la máscara de piel de la pieza puesta con sus largos (y su dobladillo, M71a). M71b: antes
## la alarga con los largos de más de 1 (un mismo largo nunca alarga y recorta a la vez).
func _retrim(key: String) -> void:
	var mesh: MeshInstance3D = pieces[key]
	var entry: Dictionary = piece_lengths[key]
	entry["cortes"] = GarmentLength.cuts(entry["medidas"], entry["valores"])
	entry.erase("mascara")
	var longer := _longer(key)
	var trimmed: ArrayMesh = GarmentLength.trim(longer[0], longer[1], entry["cortes"], entry.get("dobladillo", false))
	if piece_physics.has(key):  # D6b: las cadenas, otra vez sobre la malla recortada o alargada
		if trimmed != mesh.mesh:
			entry["recortada"] = trimmed
			_hang_chains(key)
	elif trimmed != mesh.mesh:
		mesh.mesh = trimmed
		BodyPiece.follow(mesh, species.mesh)  # la malla nueva empieza con las formas a 0
	_update_hide()
	_update_contain()  # D7


## M71b: [malla entera alargada con los largos de más de 1, sus medidas] (la entera si no hay; guardada mientras no
## cambien esos largos: mover otro largo o el dobladillo no la rehace).
func _longer(key: String) -> Array:
	var mesh: MeshInstance3D = pieces[key]
	var entry: Dictionary = piece_lengths[key]
	var wanted := GarmentLength.extensions(entry["medidas"], entry["valores"], species.joints)
	if not entry.has("alargada") or entry["alargada"][0] != wanted:
		var body := {"mesh": species.mesh.mesh, "skin": species.mesh.skin, "skeleton": species.skeleton,
			"joints": species.joints}
		var longer := GarmentLength.extend(entry["entera"], mesh.skin, entry["medidas"], wanted, body)
		var fields: Dictionary = entry["medidas"] if longer == entry["entera"] else GarmentLength.fields(
			longer.surface_get_arrays(0), mesh.skin, species.skeleton, species.joints, lengths_of(key).keys())
		entry["alargada"] = [wanted, longer, fields]
	return entry["alargada"].slice(1)


## M17: los ajustes que da la categoría de la pieza puesta, con su valor ({} si no tiene ninguno).
func adjust_of(key: String) -> Dictionary:
	var found := {}
	if not pieces.has(key):
		return found
	var values: Dictionary = piece_adjusts.get(key, {}).get("valores", {})
	for name: String in PieceAdjust.sliders_of(library.piece(key.get_base_dir(), key.get_file())):
		found[name] = values.get(name, PieceAdjust.NEUTRAL[name])
	return found


## M17: cambia un ajuste de la pieza puesta (dentro de sus límites) y rehace su malla. false si no lo admite.
func set_piece_adjust(key: String, name: String, value: float) -> bool:
	if not adjust_of(key).has(name) or not is_finite(value):
		return false
	var mesh: MeshInstance3D = pieces[key]
	var limits: Array = PieceAdjust.sliders_of(library.piece(key.get_base_dir(), key.get_file()))[name]
	var entry: Dictionary = piece_adjusts.get_or_add(key, {"valores": {},
		"entera": piece_physics[key]["malla"] if piece_physics.has(key) else _unsqueezed(key)})  # D6a; D7: sin meter
	if not entry.has("raiz"):
		entry["raiz"] = PieceAdjust.root_of(entry["entera"], mesh.skin)
	entry["valores"][name] = clampf(value, limits[0], limits[1])
	if piece_physics.has(key):  # D6a: las cadenas, otra vez sobre la malla ajustada
		_hang_chains(key)
	else:
		var adjusted: ArrayMesh = PieceAdjust.apply(entry["entera"], entry["raiz"], entry["valores"])
		if adjusted != mesh.mesh:
			mesh.mesh = adjusted
			BodyPiece.follow(mesh, species.mesh)  # la malla nueva empieza con las formas a 0
	_update_contain()  # D7
	return true


## M22: los colores del pelo de un peinado puesto ({"modo", "color", "donde", "suavidad"}); {} si no los admite.
func hair_colors_of(key: String) -> Dictionary:
	if not hair.has(key) or not HairColors.has_coords(hair[key]):
		return {}
	var settings := HairColors.get_settings(hair[key])
	settings.erase("base")
	return settings


## M22: cambia los colores del pelo de un peinado puesto (lo que falte, de partida). false si no los admite.
func set_hair_colors(key: String, settings: Dictionary) -> bool:
	if hair_colors_of(key).is_empty():
		return false
	HairColors.set_settings(hair[key], settings)
	return true


## Paso PE.4b: con el cuerpo nuevo, colisiones medidas otra vez y simulación reiniciada (al dejar los deslizadores).
func _refit_hair() -> void:
	for simulator: SpringBoneSimulator3D in hair_physics.values():
		HairPhysics.refit(simulator, species.mesh)
	for state: Dictionary in piece_physics.values():  # D6a
		HairPhysics.refit(state["simulador"], species.mesh)
	_update_contain()  # D7: con las formas nuevas


## D7: la malla de la pieza puesta sin meter en ningún contenedor.
func _unsqueezed(key: String) -> ArrayMesh:
	var state: Dictionary = contained.get(key, {})
	return state["original"] if not state.is_empty() and pieces[key].mesh == state["metida"] else pieces[key].mesh


## D7 (ficha `ruta/pasos/D7_pelo_piezas_cruzan.md`): cada pieza puesta, metida en los contenedores puestos que
## contienen su ranura (PieceContain), o con su malla sin meter si no hay ninguno. Si otro cambio rehízo la malla
## (largo, ajuste, cadenas, estilo), esa es la nueva sin meter.
func _update_contain() -> void:
	var holders := {}  # ranura → [[MeshInstance3D, spec], …]
	for key: String in pieces:
		var spec := PieceContain.spec_of(library.piece(key.get_base_dir(), key.get_file()))
		for slot: String in spec.get("ranuras", []):
			holders.get_or_add(slot, []).append([pieces[key], spec])
	for key: String in pieces:
		var mesh: MeshInstance3D = pieces[key]
		var state: Dictionary = contained.get(key, {})
		if not state.is_empty() and mesh.mesh != state["metida"]:
			state = {}
		var original: ArrayMesh = state.get("original", mesh.mesh)
		var inside: Array = holders.get(library.piece(key.get_base_dir(), key.get_file())["ranura"], [])
		var result: ArrayMesh = PieceContain.apply(original, mesh, inside) if not inside.is_empty() else original
		if result != mesh.mesh:
			mesh.mesh = result
			BodyPiece.follow(mesh, species.mesh)  # la malla nueva empieza con las formas a 0
		if result == original:
			contained.erase(key)
		else:
			contained[key] = {"original": original, "metida": result}


## D6a: cadenas y simulador de una pieza con cadenas en «fisica», sobre su malla de serie con su ajuste (M17). Al
## cambiar el ajuste se quitan las de antes (simulador, huesos y binds) y se hacen otra vez. D6b: y con su largo (M15).
func _hang_chains(key: String) -> void:
	var mesh: MeshInstance3D = pieces[key]
	var state: Dictionary = piece_physics[key]
	if state["simulador"] != null:
		state["simulador"].free()
		state["simulador"] = null
	PieceChains.remove(species.skeleton, PieceChains.prefix_of(key))
	mesh.skin.set_bind_count(state["binds"])
	var adjust: Dictionary = piece_adjusts.get(key, {})
	var lengths: Dictionary = piece_lengths.get(key, {})  # D6b: con otro largo (M15), sobre esa malla
	var whole: ArrayMesh = lengths.get("recortada", state["malla"])
	var back: bool = lengths.has("entera") and whole == lengths["entera"]  # vuelve a su largo: la malla con cadenas de antes
	if back:
		whole = state["malla"]
	mesh.mesh = PieceAdjust.apply(whole, adjust["raiz"], adjust["valores"]) if adjust.has("raiz") else whole
	BodyPiece.follow(mesh, species.mesh)
	var entries := PieceChains.entries_of(library.piece(key.get_base_dir(), key.get_file()))
	var chains := PieceChains.build(mesh, species.skeleton, entries, PieceChains.prefix_of(key),
		state["malla"] if whole == state["malla"] else null)
	if back and not adjust.has("raiz"):  # los mismos huesos que entonces: sus pesos valen
		mesh.mesh = lengths["entera"]
		BodyPiece.follow(mesh, species.mesh)
	state["simulador"] = HairPhysics.attach(species.skeleton, chains, species.mesh,
		PieceChains.settings_of(entries, species.skeleton, "Fisica_" + key.get_file()))


## Paso AB.11: pone o quita un accesorio rígido (RigidPiece, colgado de su hueso). Varios a la vez (ranura accesorio).
func _set_accessory(key: String, card: Dictionary, on: bool) -> bool:
	if not on:
		if accessories.has(key):
			accessories[key].get_parent().remove_child(accessories[key])
			accessories[key].free()
			accessories.erase(key)
			piece_zones.erase(key)  # MZ.2
			pieces_changed.emit()
		return true
	if accessories.has(key):
		return true
	var parts := [] if card.get("generador") != null else _imported_parts(key, card.has("zonas"))  # 13.3d; M20a
	var holder: BoneAttachment3D = RigidPiece.build(card.merged({"pack": key.get_base_dir()}), species.skeleton, parts)  # D4c
	if holder == null:
		return false
	var meshes := RigidPiece.meshes(holder)
	for k: int in meshes.size():
		var color: Color = library.color_of(card) if parts.is_empty() else parts[k]["color"]
		BodyMaterial.apply(meshes[k], true, BodyMaterial.is_soft(species.mesh))
		StyleLibrary.use(meshes[k], BodyMaterial.style_id(species.mesh), true)  # M8
		BodyMaterial.set_color(meshes[k], "skin_color", color)
		BodyMaterial.set_color(meshes[k], "garment_color", color)
		if not parts.is_empty() and parts[k]["textura"] != null:  # M60a (13.3h-b): su textura, teñida por el color
			BodyMaterial.set_base_texture(meshes[k], PieceImport.texture_of(parts[k]["textura"]))
		_copy_line(meshes[k])
		BodyMaterial.set_line_zone(meshes[k], "piezas", BodyMaterial.line_colors_of(species.mesh))  # F115
	if not parts.is_empty():
		holder.set_meta("own_colors", true)  # cada malla con su color, hasta que se elija uno (set_piece_color)
	var light := PieceLight.attach(meshes[0], card)  # M39: la luz de su categoría (tabla de agarres.json), hija de la malla
	if light != null:
		holder.set_meta("light", light)
	accessories[key] = holder
	_set_zones(key, card, meshes, library.color_of(card))  # MZ.2
	pieces_changed.emit()
	return true


## Paso 13.3d: las partes de una pieza importada, leídas y validadas otra vez; [] y un aviso si su archivo no vale.
func _imported_parts(key: String, keep_colors := false) -> Array:
	var path: String = library.piece_file(key.get_base_dir(), key.get_file())
	var read: Dictionary = PieceImport.read(path, keep_colors) if path != "" else {"error": "falta su archivo o ha cambiado", "partes": []}
	if read["error"] != "":
		push_warning("pieza %s: %s" % [key, read["error"]])
	return read["partes"]


## SH.7a: estilo anime (true) o semirrealista (SH.10: antes, clásico) en el cuerpo, las piezas y los accesorios, sin
## perder colores. Las piezas copian el acabado del cuerpo, como al ponerlas. Solo lo usan las pruebas.
func set_anime_style(on: bool) -> void:
	set_style_name("anime" if on else "semirrealista")


## M8: cuerpo y piezas al estilo de ese nombre (StyleLibrary: estilos/<nombre>.json), y la sombra de la luz.
## Devuelve "" o el error (y entonces no cambia nada). SH.10: el de un estilo quitado pone el que lo sustituye.
func set_style_name(style_name: String) -> String:
	style_name = StyleLibrary.current(style_name)
	if BodyMaterial.style_id(species.mesh) != style_name:
		BodyMaterial.set_line_colors(species.mesh, {})  # M70: otro estilo, otros colores de línea
	var before := BodyMaterial.style_id(species.mesh)
	var error := StyleLibrary.use(species.mesh, style_name)
	if error != "":
		push_warning(error)
		return error
	_restyle_pieces(style_name)  # M68
	if style != null:
		style.refresh_async()  # D17b: las normales del estilo nuevo
	var finish: Dictionary = BodyMaterial.get_finish(species.mesh)
	var meshes: Array = pieces.values() + piercing_meshes  # PO.4a
	for holder in accessories.values():
		meshes.append_array(RigidPiece.meshes(holder))
	for mesh: MeshInstance3D in meshes:
		StyleLibrary.use(mesh, style_name, true)
		for name: String in finish:
			BodyMaterial.set_finish(mesh, name, finish[name])
	sync_lines()
	_set_shadow(_casts_shadow())
	_set_occlusion(_style_light(style_name)["oclusion"])  # SH.15
	if before != style_name:
		style_changed.emit(before, style_name)
	return ""


## M68: las piezas puestas con «por_estilo» pasan a la malla de ese estilo; la misma MeshInstance3D (su material: color,
## zonas y acabado) y sus ajustes (M17), rehechos sobre la malla nueva.
func _restyle_pieces(style_name: String) -> void:
	for key: String in pieces:
		var card: Dictionary = library.piece(key.get_base_dir(), key.get_file())
		if not card.has("por_estilo") or piece_physics.has(key):
			continue
		var path: String = library.piece_file(key.get_base_dir(), key.get_file(), style_name)
		if pieces[key].get_meta("archivo", "") == path:
			continue
		var fresh: MeshInstance3D = BodyPiece.attach(library.load_piece(key.get_base_dir(), key.get_file(), style_name),
			species.skeleton)
		if fresh == null:
			continue
		var mesh: MeshInstance3D = pieces[key]
		mesh.set_meta("archivo", path)
		mesh.skin = fresh.skin
		mesh.mesh = fresh.mesh
		BodyPiece.detach(fresh)
		var entry: Dictionary = piece_adjusts.get(key, {})
		if not entry.is_empty():
			entry["entera"] = mesh.mesh
			entry["raiz"] = PieceAdjust.root_of(mesh.mesh, mesh.skin)
			mesh.mesh = PieceAdjust.apply(mesh.mesh, entry["raiz"], entry["valores"])
		BodyPiece.follow(mesh, species.mesh)
	_update_contain()  # D7


## SH.4b: las piezas y los accesorios llevan la línea teñida como el cuerpo (cada una, del color de la pieza).
## SH.6b: y las de pelo, la banda de brillo (la fuerza de la piel del cuerpo, hair_band). AC.6c.4a: y las cejas.
func sync_lines() -> void:
	var meshes: Array = pieces.values() + piercing_meshes  # PO.4a
	for holder in accessories.values():
		meshes.append_array(RigidPiece.meshes(holder))
	for mesh: MeshInstance3D in meshes:
		_copy_line(mesh)
	for mesh: MeshInstance3D in hair.values():
		_copy_band(mesh)
	for mesh: MeshInstance3D in eyes:  # AC.6c.4a: las cejas
		if String(mesh.name).begins_with("ceja_"):
			_copy_brow(mesh)
		elif String(mesh.name).begins_with("linea_"):
			_copy_liner(mesh)  # PO.2; M42: también la de abajo (linea_inferior_*), por su grosor
		elif String(mesh.name).begins_with("ojo_"):
			_copy_light(mesh)  # D17a: el blanco y el iris
	sync_line_colors()  # M70b: siempre (sin colores elegidos, los del estilo): no quedan los de otro personaje


## M70: los colores de contorno elegidos (M70b: los del cuerpo del personaje), en el cuerpo, las piezas y el pelo.
func sync_line_colors() -> void:
	var colors := BodyMaterial.line_colors_of(species.mesh)
	BodyMaterial.set_line_zone(species.mesh, "cuerpo", colors)
	var meshes: Array = pieces.values() + piercing_meshes  # PO.4a
	for holder in accessories.values():
		meshes.append_array(RigidPiece.meshes(holder))
	for mesh: MeshInstance3D in meshes:
		BodyMaterial.set_line_zone(mesh, "piezas", colors)
	for mesh: MeshInstance3D in hair.values():
		BodyMaterial.set_line_zone(mesh, "pelo", colors)


func _copy_band(mesh: MeshInstance3D) -> void:
	var strength: float = BodyMaterial.get_skin(species.mesh)["hair_band"] if BodyMaterial.is_soft(species.mesh) else 0.0
	(mesh.material_override as ShaderMaterial).set_shader_parameter("hair_band_strength", strength)
	_copy_light(mesh)  # D17a
	BodyMaterial.set_line_zone(mesh, "pelo", BodyMaterial.line_colors_of(species.mesh))  # M9; M70b: colores del personaje


## AC.6c.4a: Altura, Grosor, Tamaño y Color de la ceja, del material del cuerpo a la ceja (EyeTexture los lee de ella).
func _copy_brow(mesh: MeshInstance3D) -> void:
	var skin: Dictionary = BodyMaterial.get_skin(species.mesh)
	var material := mesh.material_override as ShaderMaterial
	for key: String in BodyMaterial.BROW_SKIN:
		material.set_shader_parameter(key, skin[key])
	material.set_shader_parameter("brow_color", BodyMaterial.get_color(species.mesh, "brow_color"))


## PO.2: el delineado (grosor y color) del material del cuerpo a la línea de arriba del ojo.
func _copy_liner(mesh: MeshInstance3D) -> void:
	var material := mesh.material_override as ShaderMaterial
	for key: String in BodyMaterial.LINER_SKIN:
		material.set_shader_parameter(key, BodyMaterial.get_skin(species.mesh)[key])
	material.set_shader_parameter("line_color", BodyMaterial.get_color(species.mesh, "liner_color"))


## SH.6b: mundo → cabeza, con origen en su centro (para la banda del pelo).
func head_transform() -> Transform3D:
	return head_of(species.skeleton)


## Paso 10.3: lo mismo con cualquier esqueleto; axes, los ejes de la cabeza respecto a los del hueso Head (el estudio
## pasa los del vivo: el horneado tiene los del perfil).
static func head_of(skeleton: Skeleton3D, axes := Basis.IDENTITY) -> Transform3D:
	var bone: int = skeleton.find_bone("Head")
	var pose: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(bone) * Transform3D(axes)
	return pose.translated_local(Vector3(0, HEAD_CENTER_UP, 0)).affine_inverse()


func _copy_line(mesh: MeshInstance3D) -> void:
	var tint: float = BodyMaterial.get_skin(species.mesh)["outline_tint"] if BodyMaterial.is_soft(species.mesh) else 0.0
	((mesh.material_override as ShaderMaterial).get_meta("outline") as ShaderMaterial).set_shader_parameter("outline_tint", tint)
	_copy_light(mesh)  # D17a


## D17a: la luz continua del cuerpo (0 en clásico) en una pieza, pelo u ojo, y en sus pasadas (capas, transparente, iris).
## SH.13: y, con el semirrealista, sus luces sumadas y la luz que queda en la sombra («Relleno»; en el anime, el de cada una).
func _copy_light(mesh: MeshInstance3D) -> void:
	var skin: Dictionary = BodyMaterial.get_skin(species.mesh)
	var real: float = BodyMaterial.real_light(species.mesh)
	var values := {"smooth_light": skin["smooth_light"] if BodyMaterial.is_soft(species.mesh) else 0.0, "real_light": real,
		"shade_strength": species.mesh.material_override.get_shader_parameter("shade_strength"),
		"fill_strength": skin["fill_strength"] if real > 0.5 else 0.0}
	var material := mesh.material_override
	while material is ShaderMaterial:
		for key: String in values:
			(material as ShaderMaterial).set_shader_parameter(key, values[key])
		material = material.next_pass


## SH.4: la luz del editor proyecta sombra (con SHADOW) o no.
func _set_shadow(on: bool) -> void:
	light.shadow_enabled = on
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_fade_start = 1.0  # SH.14: entera hasta el final de su alcance (_fit_shadow)
	light.shadow_bias = SHADOW["bias"]
	light.shadow_normal_bias = SHADOW["normal_bias"]
	light.shadow_blur = SHADOW["blur"]


## SH.14: el mapa de sombra se reparte por todo lo que ve la cámara hasta su alcance: con 6 m fijos, de cerca el borde
## salía a dientes y, con un teleobjetivo (más de 6 m), no había sombra. Ahora llega hasta justo detrás del personaje.
## En ortográfica Godot no mira ese alcance, sino el plano lejano de la cámara.
func _fit_shadow() -> void:
	if camera == null or light == null:
		return
	light.directional_shadow_max_distance = snappedf(camera.distance + SHADOW_REACH, SHADOW_STEP)
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		camera.near = maxf(CAMERA_NEAR, camera.distance - ORTHO_REACH)
		camera.far = camera.distance + ORTHO_REACH
	elif camera.far != CAMERA_FAR:
		camera.near = CAMERA_NEAR
		camera.far = CAMERA_FAR


## M8: si el estilo del cuerpo pide sombra proyectada («luz» de su archivo; si no se lee, sin sombra).
func _casts_shadow() -> bool:
	return _style_light(BodyMaterial.style_id(species.mesh))["sombra_proyectada"]


## SH.15: la «luz» del archivo de un estilo; si no se lee, sin sombra ni oclusión y con la luz de estudio.
static func _style_light(style_name: String) -> Dictionary:
	var style := StyleLibrary.read(style_name)
	return style["luz"] if style["error"] == "" else {"sombra_proyectada": false, "vista": "estudio", "oclusion": false}


## SH.15: la luz de vista previa que le va a un estilo (un id de PreviewLight).
static func style_preview_light(style_name: String) -> String:
	return _style_light(style_name)["vista"]


## SH.15: sombra suave en pliegues y contactos (SSAO). Solo existe en Forward+ (PC); en Android, sin ella.
func _set_occlusion(on: bool) -> void:
	environment.ssao_enabled = on and RenderingServer.get_current_rendering_method() == "forward_plus"
	for key: String in OCCLUSION:
		environment.set("ssao_" + key, OCCLUSION[key])


func is_anime_style() -> bool:
	return BodyMaterial.is_soft(species.mesh)


func piece_color(key: String) -> Color:
	var meshes := meshes_of(key)
	return BodyMaterial.get_color(meshes[0], "skin_color") if not meshes.is_empty() else Color.WHITE


func set_piece_color(key: String, color: Color) -> void:
	if accessories.has(key):
		accessories[key].remove_meta("own_colors")  # paso 13.3d: el color elegido manda sobre los de las partes
	for mesh in meshes_of(key):
		BodyMaterial.set_color(mesh, "skin_color", color)  # MZ.2: también la zona 0
		BodyMaterial.set_color(mesh, "garment_color", color)
	if piece_zones.has(key) and piece_zones[key].has(0):
		piece_zones[key][0]["color"] = color


## MZ.2: las zonas de la pieza puesta: {código 0–31: {"nombre", "material", "color"}} (copia); {} si no está puesta.
func zones_of(key: String) -> Dictionary:
	return piece_zones.get(key, {}).duplicate(true)


func get_zone_color(key: String, code: int) -> Color:
	return piece_zones[key][code]["color"] if piece_zones.has(key) and piece_zones[key].has(code) else Color.WHITE


## MZ.2: cambia el color de una zona de la pieza puesta. false si la pieza o la zona no están.
func set_zone_color(key: String, code: int, color: Color) -> bool:
	if not piece_zones.has(key) or not piece_zones[key].has(code):
		return false
	if code == 0:
		set_piece_color(key, color)
		return true
	piece_zones[key][code]["color"] = color
	_paint_zone(key, code)
	return true


func get_zone_material(key: String, code: int) -> String:
	return piece_zones[key][code]["material"] if piece_zones.has(key) and piece_zones[key].has(code) else ""


## MZ.2: cambia el material de una zona. Un material que no existe no se pone (false).
func set_zone_material(key: String, code: int, material_id: String) -> bool:
	if not piece_zones.has(key) or not piece_zones[key].has(code) or not materials.has(material_id):
		return false
	piece_zones[key][code]["material"] = material_id
	_paint_zone(key, code)
	_update_hide()  # F70: «Cristal» deja de ocultar piel y otro material la vuelve a ocultar
	return true


## MZ.4: vuelve a pintar las zonas que usan ese material (tras cambiar sus valores en el editor).
func refresh_material(material_id: String) -> void:
	for key: String in piece_zones:
		for code: int in piece_zones[key]:
			if piece_zones[key][code]["material"] == material_id:
				_paint_zone(key, code)
	_update_hide()


## MZ.4: las zonas con old pasan a new (al borrar un material propio, el de serie del que salía).
func replace_material(old: String, new: String) -> void:
	for key: String in piece_zones:
		for code: int in piece_zones[key]:
			if piece_zones[key][code]["material"] == old:
				piece_zones[key][code]["material"] = new
				_paint_zone(key, code)
	_update_hide()


## MZ.4: los materiales propios que usan las piezas puestas (van completos en el .gmolde).
func own_materials_used() -> Array[String]:
	var used: Array[String] = []
	for key: String in piece_zones:
		for code: int in piece_zones[key]:
			var id: String = piece_zones[key][code]["material"]
			if materials.is_own(id) and not id in used:
				used.append(id)
	return used


## MZ.2: las zonas de pack.json (o una sola, la 0, con el color de la pieza y «tela») en las mallas de la pieza. Las
## derivadas del cuerpo y las de generador son siempre una zona: su color por vértice no son zonas.
## M61b3: con «mapa_zonas», la zona sale del mapa (id por píxel); si no vale, aviso y sus zonas por vértice.
func _set_zones(key: String, card: Dictionary, meshes: Array, color: Color) -> void:
	painted_maps.erase(key)  # M61c: recién puesta, sin lo pintado de antes
	var zones := {}
	var declared: bool = card.has("zonas") and not card.has("derivada") and card.get("generador") == null
	if declared:
		for zone: Dictionary in card["zonas"]:
			var material_id: String = zone["material"]
			if not materials.has(material_id):
				push_warning("pieza %s: el material «%s» no existe; va «tela»" % [key, material_id])
				material_id = MaterialLibrary.DEFAULT
			zones[PackLibrary.zone_code(zone["codigo"])] = {"nombre": zone["nombre"], "material": material_id,  # M61b3: código [r, g, b] o número
				"color": Color(zone["color"][0], zone["color"][1], zone["color"][2])}  # dato 3D: color de la zona de la pieza
	if not zones.has(0):
		zones[0] = {"nombre": "Principal", "material": MaterialLibrary.DEFAULT, "color": color}
	piece_zones[key] = zones
	for mesh: MeshInstance3D in meshes:
		(mesh.material_override as ShaderMaterial).set_shader_parameter("has_zones", declared)
	if declared and card.has("mapa_zonas"):  # M61b3: solo estas; las demás piezas, su material de siempre
		var map := _zone_map(key, meshes)
		if map != null:
			for mesh: MeshInstance3D in meshes:
				PieceShader.set_zone_map(mesh, map)
	if declared:  # sin zonas, la 0 ya lleva el color de la pieza (o el de cada parte de una importada)
		for code: int in zones:
			_paint_zone(key, code)


## M61b3: el mapa de zonas de la pieza (PackLibrary.zone_map) como textura, el mismo en todas sus mallas; null y un
## aviso si una malla no tiene UV o el mapa no vale.
func _zone_map(key: String, meshes: Array) -> Texture2D:
	for mesh: MeshInstance3D in meshes:
		for surface in mesh.mesh.get_surface_count():
			if (mesh.mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_TEX_UV) == 0:
				push_warning("pieza %s: no tiene UV; va sin su mapa de zonas" % key)
				return null
	var read: Dictionary = library.zone_map(key.get_base_dir(), key.get_file())
	if read["imagen"] == null:
		push_warning("pieza %s: %s; va sin él (zonas por vértice)" % [key, read["error"]])
		return null
	return ImageTexture.create_from_image(read["imagen"])


## M61c: ¿se pueden pintar sus zonas? Puesta, con «zonas» en su pack (no derivada ni de generador) y UV en todas sus
## mallas. Las de terceros (sin «zonas») y las 9 claude_* sin UV, no (P3-a de la ficha).
func can_paint_zones(key: String) -> bool:
	var card: Dictionary = library.piece(key.get_base_dir(), key.get_file())
	if not piece_zones.has(key) or not card.has("zonas") or card.has("derivada") or card.get("generador") != null:
		return false
	for mesh: MeshInstance3D in meshes_of(key):
		for surface in mesh.mesh.get_surface_count():
			if (mesh.mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_TEX_UV) == 0:
				return false
	return true


## M61c: el mapa pintado de la pieza (Image R8) o null si no se ha pintado.
func painted_map(key: String) -> Image:
	return painted_maps.get(key)


## M61c: pone el mapa pintado (una copia de image) en todas sus mallas; null lo quita y vuelve el del pack (o las
## zonas por vértice). Las zonas no cambian aquí.
func set_painted_map(key: String, image: Image) -> void:
	var meshes := meshes_of(key)
	if image == null:
		painted_maps.erase(key)
		var card: Dictionary = library.piece(key.get_base_dir(), key.get_file())
		var map: Texture2D = _zone_map(key, meshes) if card.has("mapa_zonas") else null
		for mesh: MeshInstance3D in meshes:
			PieceShader.set_zone_map(mesh, map)
		return
	painted_maps[key] = image.duplicate()
	var texture := ImageTexture.create_from_image(painted_maps[key])
	for mesh: MeshInstance3D in meshes:
		PieceShader.set_zone_map(mesh, texture)


## M61c: el mapa pintado; si aún no hay, se crea desde el del pack o, sin él, desde las zonas por vértice (del tamaño
## de la textura de la pieza o PAINT_SIZE).
func _painted_or_new(key: String) -> Image:
	if painted_maps.has(key):
		return painted_maps[key]
	var meshes := meshes_of(key)
	var material := meshes[0].material_override as ShaderMaterial
	var image: Image
	if material.get_shader_parameter("has_zone_map"):
		image = (material.get_shader_parameter("zone_map") as Texture2D).get_image()
		image.convert(Image.FORMAT_R8)
	else:
		var texture: Image = library.texture(key.get_base_dir(), key.get_file())
		var size := Vector2i(PAINT_SIZE, PAINT_SIZE) if texture == null else texture.get_size().mini(PackLibrary.ZONE_MAP_MAX)
		var list := []
		for mesh: MeshInstance3D in meshes:
			for surface in mesh.mesh.get_surface_count():
				list.append(mesh.mesh.surface_get_arrays(surface))
		image = ZonePaint.from_vertices(list, size)
	set_painted_map(key, image)
	return painted_maps[key]


## M61c: añade una zona propia («Zona N», tela, blanca): la primera libre desde FIRST_OWN_ZONE, o code. Crea el mapa
## pintado si no lo hay (las zonas de 8 en adelante solo existen con mapa). -1 si no se puede.
func add_zone(key: String, code := -1) -> int:
	if not can_paint_zones(key):
		return -1
	if code < 0:
		for free in range(FIRST_OWN_ZONE, PieceShader.ZONES):
			if not piece_zones[key].has(free):
				code = free
				break
	if code < 0 or code >= PieceShader.ZONES or piece_zones[key].has(code):
		return -1
	_painted_or_new(key)
	piece_zones[key][code] = {"nombre": "Zona %d" % code, "material": MaterialLibrary.DEFAULT, "color": Color.WHITE,
		"propia": true}
	_paint_zone(key, code)
	return code


## M61c: quita una zona propia (las del pack, no). false si no es propia.
func remove_own_zone(key: String, code: int) -> bool:
	if not piece_zones.has(key) or not piece_zones[key].get(code, {}).get("propia", false):
		return false
	piece_zones[key].erase(code)
	return true


## M61c: empieza un trazo del pincel (zone_brush) en at (coordenadas de la vista), con la pose de ahora. false (y nada
## empieza) si no toca la pieza.
func begin_zone_stroke(at: Vector2) -> bool:
	var key: String = zone_brush.get("key", "")
	if not is_on(key) or not piece_zones[key].has(zone_brush.get("code", -1)):
		return false
	paint_ray.refresh(meshes_of(key), species.skeleton)
	if not paint_ray.hit(camera.project_ray_origin(at), camera.project_ray_normal(at)):
		return false
	stroking = true
	stroke_uv = Vector2.INF
	zone_stroke.emit(true)
	continue_zone_stroke(at)
	return true


## M61c: sigue el trazo hasta at. Une con el punto anterior si está cerca en el mapa (4 radios): lejos es otra isla
## de UV y la línea cruzaría el mapa.
func continue_zone_stroke(at: Vector2) -> void:
	var key: String = zone_brush["key"]
	if not stroking or not is_on(key) or not paint_ray.hit(camera.project_ray_origin(at), camera.project_ray_normal(at)):
		stroke_uv = Vector2.INF
		return
	var map := _painted_or_new(key)
	var radius: float = zone_brush["radius"]
	var size := Vector2(map.get_size())
	if stroke_uv != Vector2.INF and ((paint_ray.hit_uv - stroke_uv) * size).length() <= 4.0 * radius:
		ZonePaint.stroke(map, stroke_uv, paint_ray.hit_uv, radius, zone_brush["code"])
	else:
		ZonePaint.stamp(map, paint_ray.hit_uv, radius, zone_brush["code"])
	stroke_uv = paint_ray.hit_uv
	var material := meshes_of(key)[0].material_override as ShaderMaterial
	(material.get_shader_parameter("zone_map") as ImageTexture).update(map)


func end_zone_stroke() -> void:
	if stroking:
		stroking = false
		stroke_uv = Vector2.INF
		zone_stroke.emit(false)


func _paint_zone(key: String, code: int) -> void:
	var zone: Dictionary = piece_zones[key][code]
	var values := MaterialLibrary.to_shader(materials.values(zone["material"]))
	var own: bool = code == 0 and accessories.has(key) and accessories[key].has_meta("own_colors")  # 13.3d
	for mesh: MeshInstance3D in meshes_of(key):
		var color: Color = PieceShader.get_zone_color(mesh.material_override, 0) if own else zone["color"]
		PieceShader.set_mesh_zone(mesh, code, color, values)


## Paso AB.11: ¿está puesta? (pieza que sigue al cuerpo o accesorio rígido)
func is_on(key: String) -> bool:
	return pieces.has(key) or accessories.has(key)


## Paso AB.11: las mallas de una pieza puesta (una, o las del accesorio).
func meshes_of(key: String) -> Array[MeshInstance3D]:
	if pieces.has(key):
		return [pieces[key]]
	return RigidPiece.meshes(accessories[key]) if accessories.has(key) else []


# Sin animaciones el editor sigue funcionando: solo se queda sin la lista de clips.
func _load_animations(path: String) -> void:
	var loaded := AnimationSet.new()
	animation_error = loaded.load_file(path)
	if animation_error:
		push_warning(animation_error)
		return
	var extra_error := loaded.add_clips(path.get_base_dir().path_join("UAL1_Extra.glb"))  # M31b: de serie
	if extra_error:
		push_warning(extra_error)
	animations = loaded
	viewport.add_child(animations.scene)
	retarget = PoseRetarget.new(animations.skeleton, species.skeleton, animations.bones, animations.hips)
	joint_limits = JointLimits.load_file(path.get_base_dir().path_join("limites.json"))
	retarget.limits = joint_limits if limits_on else {}
	var loaded_rom := Rom.new()
	var rom_error := loaded_rom.load_file(path.get_base_dir().path_join("rom.json"))
	if rom_error:
		push_warning(rom_error)
	else:
		rom = loaded_rom


func _save_t_pose() -> void:
	t_rotations.clear()
	t_positions.clear()
	for bone in species.skeleton.get_bone_count():
		t_rotations.append(species.skeleton.get_bone_pose_rotation(bone))
		t_positions.append(species.skeleton.get_bone_pose_position(bone))


# Paso A2: primero res://datos (dentro del proyecto y del .pck); si no está (las pruebas cargan este script desde
# otro proyecto), la carpeta datos/ junto a app/.
func _data_folder() -> String:
	var packed := DATA_RES.path_join(SPECIES)
	if FileAccess.file_exists(packed.path_join("manifiesto.json")):
		return packed
	var app_folder := ProjectSettings.globalize_path(get_script().resource_path.get_base_dir())
	return app_folder.path_join("../datos").path_join(SPECIES).simplify_path()
