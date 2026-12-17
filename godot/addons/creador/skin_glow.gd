extends RefCounted
## Paso D20c (ruta/pasos/D20c_runas_venas.md): venas o runas que brillan en la piel. La cuenta (en 3D sobre la malla
## base en reposo, sin cortes en las costuras) es la de SkinPattern (GLOW_TYPES); aquí solo el dato y las imágenes.
## Va aparte del dibujo de D19 (se pueden tener los dos) y de los tatuajes (que no brillan).
## Uso:
##   var glow := SkinGlow.clean(leido)                 # {} = sin brillo; tolerante: lo que falta, de serie
##   var cover := SkinGlow.layer(mesh, glow, regions)  # Image L8 SIZE² (cobertura); meta "avisos" y "pintados"
##   var lit := SkinGlow.emission(cover, glow)          # Image RGB8: color × cobertura (sRGB), para el .glb
## Un brillo: {"tipo" (TYPES), "color" [r, g, b] (sRGB), "brillo" (0 a 3: fuerza de la emisión), "tamano",
## "irregular", "semilla", "zonas" (9 × 0/1, en el orden de regiones.png) y "solo_encima"}, como el dibujo de D19.

const SkinPattern := preload("skin_pattern.gd")
const SIZE := SkinPattern.SIZE
const TYPES := ["venas", "runas"]
const DEFAULT := {"tipo": "venas", "color": [1.0, 0.45, 0.1], "brillo": 1.0, "tamano": 1.0, "irregular": 0.5,
	"semilla": 0, "zonas": [0, 0, 1, 1, 1, 1, 1, 0, 1], "solo_encima": false}  # cara, mejillas y manos, apagadas
const RANGES := {"brillo": [0.0, 3.0], "tamano": [0.3, 3.0], "irregular": [0.0, 1.0]}


static func clean(value: Variant) -> Dictionary:
	return SkinPattern.clean(value, DEFAULT, RANGES)


## La cobertura del brillo (L8 SIZE², 0–255). Un tipo desconocido: vacía y con aviso.
static func layer(mesh: MeshInstance3D, glow: Dictionary, regions: Texture2D = null) -> Image:
	glow = clean(glow)
	var bytes := PackedByteArray()
	bytes.resize(SIZE * SIZE)
	var warnings := []
	var painted := PackedInt32Array()
	if not glow.is_empty() and not glow["tipo"] in TYPES:
		warnings.append("brillo desconocido: " + glow["tipo"])
	elif not glow.is_empty():
		var found := SkinPattern.coverage(mesh, glow, regions)
		bytes = found["cov"]
		painted = found["idx"]
	var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_L8, bytes)
	image.set_meta("avisos", warnings)
	image.set_meta("pintados", painted)
	return image


## Color × cobertura (RGB8 sRGB, negro sin brillo): la textura de emisión del .glb.
static func emission(cover: Image, glow: Dictionary) -> Image:
	var color: Array = clean(glow).get("color", [0.0, 0.0, 0.0])
	var source := cover.get_data()
	var out := PackedByteArray()
	out.resize(source.size() * 3)
	var rgb := PackedInt32Array([roundi(color[0] * 255.0), roundi(color[1] * 255.0), roundi(color[2] * 255.0)])
	for i: int in cover.get_meta("pintados", PackedInt32Array()):
		for c in 3:
			out[3 * i + c] = (source[i] * rgb[c] + 127) / 255
	return Image.create_from_data(cover.get_width(), cover.get_height(), false, Image.FORMAT_RGB8, out)
