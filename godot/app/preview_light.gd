extends RefCounted
# Paso SL.6: iluminación de vista previa (ruta/pasos/sl_piel_luminosa.md §6): luz principal (giro, altura, intensidad y
# color), contraluz (otra luz por detrás, apagada por defecto), relleno (el ambiente) y resplandor. Es del editor: se
# recuerda entre sesiones (settings_file.gd) y no va al .gmolde ni a la exportación (D63 P2). El estudio de poses usa la
# misma vista, así que la misma luz. «estudio» es la luz de antes de SL.6: las capturas de las pruebas no cambian.
# Uso:
#   var values := PreviewLight.preset("atardecer")   # copia de uno de serie
#   values = PreviewLight.clean(saved, glow)          # lo guardado, completado y recortado
#   body_view.set_preview_light(values)
#   PreviewLight.match_preset(values)                 # el id del de serie igual, o ""

## Ángulos en grados; giro 0 = la luz de antes (delante y a un lado). Altura: grados sobre el horizonte.
const RANGES := {"giro": [-180.0, 180.0], "altura": [5.0, 85.0], "intensidad": [0.0, 2.0],
	"contraluz": [0.0, 2.0], "contraluz_giro": [-180.0, 180.0], "contraluz_doble": [0.0, 1.0], "relleno": [0.0, 1.0], "resplandor": [0.0, 1.0]}
const COLORS := ["color", "contraluz_color", "relleno_color"]
const NAMES := {"estudio": "Estudio", "heroe": "Héroe", "dia": "Día", "atardecer": "Atardecer", "noche": "Noche", "neon": "Neón",
	"mazmorra": "Mazmorra", "vela": "Vela"}
## Los de serie (PROVISIONAL, por revisar). Estudio: los de antes (BodyView.LIGHT_ANGLES, energía 1, sin ambiente) y el
## resplandor de SL.2 (SettingsFile.GLOW_START). SH.15: «contraluz_doble», otro contraluz igual al otro lado del personaje
## (× esta parte de su intensidad); Héroe, la luz del semirrealista (tipo Overwatch): principal cálida y dos bordes fríos.
const PRESETS := {
	"estudio": {"giro": 0.0, "altura": 40.0, "intensidad": 1.0, "color": Color(1, 1, 1),
		"contraluz": 0.0, "contraluz_giro": 180.0, "contraluz_doble": 0.0, "contraluz_color": Color(1.0, 0.86, 0.74),
		"relleno": 0.0, "relleno_color": Color(1, 1, 1), "resplandor": 0.5},
	"heroe": {"giro": 0.0, "altura": 40.0, "intensidad": 1.15, "color": Color(1.0, 0.96, 0.9),
		"contraluz": 1.5, "contraluz_giro": 105.0, "contraluz_doble": 0.8, "contraluz_color": Color(0.65, 0.82, 1.0),
		"relleno": 0.0, "relleno_color": Color(1, 1, 1), "resplandor": 0.3},
	"dia": {"giro": 20.0, "altura": 55.0, "intensidad": 1.1, "color": Color(1.0, 0.98, 0.93),
		"contraluz": 0.3, "contraluz_giro": 170.0, "contraluz_doble": 0.0, "contraluz_color": Color(0.85, 0.92, 1.0),
		"relleno": 0.15, "relleno_color": Color(0.75, 0.85, 1.0), "resplandor": 0.4},
	"atardecer": {"giro": 60.0, "altura": 15.0, "intensidad": 1.0, "color": Color(1.0, 0.72, 0.5),
		"contraluz": 0.7, "contraluz_giro": -160.0, "contraluz_doble": 0.0, "contraluz_color": Color(1.0, 0.55, 0.35),
		"relleno": 0.12, "relleno_color": Color(0.6, 0.5, 0.8), "resplandor": 0.6},
	"noche": {"giro": -30.0, "altura": 50.0, "intensidad": 0.45, "color": Color(0.6, 0.7, 1.0),
		"contraluz": 0.5, "contraluz_giro": 160.0, "contraluz_doble": 0.0, "contraluz_color": Color(0.5, 0.6, 1.0),
		"relleno": 0.1, "relleno_color": Color(0.3, 0.35, 0.6), "resplandor": 0.5},
	"neon": {"giro": -60.0, "altura": 20.0, "intensidad": 0.8, "color": Color(1.0, 0.35, 0.8),
		"contraluz": 1.6, "contraluz_giro": 105.0, "contraluz_doble": 0.0, "contraluz_color": Color(0.2, 0.9, 1.0),
		"relleno": 0.08, "relleno_color": Color(0.4, 0.2, 0.6), "resplandor": 0.9},
	"mazmorra": {"giro": -40.0, "altura": 30.0, "intensidad": 0.55, "color": Color(0.55, 0.65, 0.9),
		"contraluz": 0.35, "contraluz_giro": 170.0, "contraluz_doble": 0.0, "contraluz_color": Color(0.3, 0.4, 0.7),
		"relleno": 0.04, "relleno_color": Color(0.25, 0.3, 0.5), "resplandor": 0.2},
	"vela": {"giro": 15.0, "altura": 12.0, "intensidad": 0.8, "color": Color(1.0, 0.6, 0.28),
		"contraluz": 0.0, "contraluz_giro": 180.0, "contraluz_doble": 0.0, "contraluz_color": Color(1.0, 0.86, 0.74),
		"relleno": 0.05, "relleno_color": Color(1.0, 0.6, 0.35), "resplandor": 0.4}}
const BACK_HEIGHT := 30.0  # grados sobre el horizonte del contraluz


static func preset(id: String) -> Dictionary:
	return PRESETS.get(id, PRESETS["estudio"]).duplicate()


## Lo guardado, sobre «estudio»: lo que falta o no es del tipo, de serie; los números, a su rango. glow: el resplandor
## si lo guardado no lo trae (el de SL.2, que se guardaba aparte).
static func clean(saved: Variant, glow := -1.0) -> Dictionary:
	var values := preset("estudio")
	if glow >= 0.0:
		values["resplandor"] = glow
	if not saved is Dictionary:
		return values
	for key: String in values:
		var value: Variant = saved.get(key)
		if RANGES.has(key) and typeof(value) in [TYPE_FLOAT, TYPE_INT]:
			values[key] = clampf(value, RANGES[key][0], RANGES[key][1])
		elif COLORS.has(key) and value is Color:
			values[key] = value
	return values


## El id del de serie con estos valores, o "" (personalizado).
static func match_preset(values: Dictionary) -> String:
	for id: String in PRESETS:
		if PRESETS[id].keys().all(func(key: String) -> bool: return _same(PRESETS[id][key], values.get(key))):
			return id
	return ""


static func _same(a: Variant, b: Variant) -> bool:
	if a is Color and b is Color:
		return a.is_equal_approx(b)
	return typeof(b) in [TYPE_FLOAT, TYPE_INT] and is_equal_approx(a, b)


## Rotación (grados) de una luz direccional que llega desde ese giro y esa altura.
static func rotation(turn: float, height: float) -> Vector3:
	return Vector3(-height, 30.0 + turn, 0.0)


## SH.15: la de la misma luz al otro lado del personaje (reflejada en su plano de simetría).
static func mirrored(turn: float, height: float) -> Vector3:
	return Vector3(-height, -30.0 - turn, 0.0)
