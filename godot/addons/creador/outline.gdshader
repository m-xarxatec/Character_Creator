// Contorno exterior con malla invertida (prueba del paso 3.12; se completa en el 3.10): se dibujan las caras de
// atrás, empujadas hacia fuera en pantalla. Grosor en píxeles: igual de cerca que de lejos.
// Uso: next_pass del material del cuerpo (sigue a las formas y al esqueleto, porque es la misma malla).
// AC.3c: UV2.x es la máscara del ojo (TEXCOORD_1 de cuerpo.glb; 0 en la piel y en mallas sin ese canal): anula el grosor
// y lleva el casco hacia el fondo, para no pintar contorno dentro de la abertura. La sombra no cambia.
// SH.4b: línea teñida (outline_tint: 0 = outline_color, como siempre; 1 = el color de la zona, oscuro y algo más
// saturado: piel, prenda con min(COLOR.r, COLOR.a) y show_garment, o el color de la pieza) y más fina en la cara
// (face_line × grosor donde el canal A de skin_zones es 0). Con los valores por defecto, igual que antes.
// M9 (ruta/pasos/M9_contorno_zona.md): grosor y color por zona, por vértice: cara (A de skin_zones = 0), manos con dedos
// (región 8 de skin_regions) y base (el resto: cuerpo, pelo o pieza). Cada zona: × su factor y, con *_max_mm > 0, como
// mucho esos mm del mundo (adelgaza al alejarse: dedos sin grumos). Por defecto, neutros: igual que antes.
// M19 (ruta/pasos/M19_visor_transparente.md): en una pieza, sin contorno en sus zonas de cristal (bit z de glass_zones,
// zona del color por vértice como PieceShader; lo pone PieceShader.sync_glass). El cuerpo deja 0: igual que antes.
// M61b1: con has_zone_map, la zona sale del mapa de zonas (como PieceShader).
// D8 (ruta/pasos/D8_contorno_ropa_pegada.md): depth_pull, como el material de la pieza (AB.6): la línea de una prenda
// pegada se adelanta lo mismo que la prenda y no pelea en profundidad con la piel ni con la línea del cuerpo. Y la
// prenda base corta con step(0,5), como el relleno. El cuerpo deja depth_pull a 0: igual que antes.
shader_type spatial;
render_mode unshaded, cull_front;

uniform vec3 outline_color : source_color = vec3(0.07, 0.05, 0.06);
uniform float width_px : hint_range(0.0, 10.0) = 2.5;
uniform vec3 skin_color : source_color = vec3(0.80, 0.80, 0.80);
uniform vec3 garment_color : source_color = vec3(0.20, 0.20, 0.23);
uniform bool show_garment = true;
uniform float outline_tint : hint_range(0.0, 1.0) = 0.0;
uniform float face_line : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D skin_zones : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D hide_mask : hint_default_transparent, filter_nearest, repeat_disable;  // 12.1b: piel bajo la ropa
uniform sampler2D base_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;  // 13.3h: textura de la pieza
uniform sampler2D skin_regions : hint_default_black, filter_nearest, repeat_disable;  // M9: R = región × 25 (8 = manos)
uniform float base_scale : hint_range(0.0, 4.0) = 1.0;  // M9: × grosor en la base; color: outline_color
uniform float base_max_mm : hint_range(0.0, 20.0) = 0.0;  // M9: máximo en mm del mundo (0: sin máximo)
uniform float face_scale : hint_range(0.0, 4.0) = 1.0;  // M9: en la cara (además de face_line)
uniform float face_max_mm : hint_range(0.0, 20.0) = 0.0;
uniform vec3 face_color : source_color = vec3(0.07, 0.05, 0.06);
uniform float hand_scale : hint_range(0.0, 4.0) = 1.0;  // M9: en las manos y los dedos
uniform float hand_max_mm : hint_range(0.0, 20.0) = 0.0;
uniform vec3 hand_color : source_color = vec3(0.07, 0.05, 0.06);
uniform bool has_zones = false;  // M19
uniform int glass_zones = 0;  // M19: bit z = zona z transparente
uniform bool has_zone_map = false;  // M61b1: la zona sale del mapa de zonas (PieceShader)
uniform sampler2D zone_map : hint_default_black, filter_nearest, repeat_disable;  // M61b1: R8, id = rojo × 255
uniform float depth_pull = 0.0;  // D8: metros hacia la cámara (los de la pieza)

varying vec2 zone;  // M9: x = cara, y = manos (base = el resto)

const float LINE_VALUE = 0.42;  // la línea teñida: valor del color × esto (en sRGB)
const float LINE_SATURATION = 1.4;  // y saturación × esto

vec3 to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 rgb_to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

// M9: px, sin pasar de max_mm milímetros del mundo a esta profundidad (px_per_m); max_mm 0: sin máximo.
float capped(float px, float max_mm, float px_per_m) {
	return max_mm > 0.0 ? min(px, max_mm * 0.001 * px_per_m) : px;
}

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * depth_pull;  // D8
	vec4 clip = PROJECTION_MATRIX * view;
	vec3 normal = (PROJECTION_MATRIX * vec4(MODELVIEW_NORMAL_MATRIX * NORMAL, 0.0)).xyz;
	vec2 direction = normalize(normal.xy + vec2(1e-6));
	float face = 1.0 - textureLod(skin_zones, UV, 0.0).a;  // SH.4b: A = 0 en la cara
	float hand = (1.0 - face) * step(abs(textureLod(skin_regions, UV, 0.0).r * 255.0 / 25.0 - 8.0), 0.5);  // M9
	zone = vec2(face, hand);
	if (!IN_SHADOW_PASS) {  // SH.4: en el pase de sombra no se ensancha, así su sombra es la del cuerpo
		float px_per_m = abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / clip.w;  // M9: el signo de Y cambia según la API
		float width = capped(width_px * base_scale, base_max_mm, px_per_m) * (1.0 - face - hand)
			+ capped(width_px * face_scale * face_line, face_max_mm, px_per_m) * face
			+ capped(width_px * hand_scale, hand_max_mm, px_per_m) * hand;
		clip.xy += direction * width * (1.0 - UV2.x) * 2.0 / VIEWPORT_SIZE * clip.w;
		clip.z *= 1.0 - 0.99 * UV2.x;
	}
	POSITION = clip;
}

void fragment() {
	if (texture(hide_mask, UV).a > 0.5) { discard; }
	if (width_px <= 0.0) { discard; }  // D17a: con 0 px no hay contorno (sin capa pegada a la piel que parpadee)
	if (texture(base_tex, UV).a < 0.5) { discard; }  // M60b: el recorte de la textura de la pieza (PieceShader)
	int zone_id = has_zones ? int(round(COLOR.r)) + 2 * int(round(COLOR.g)) + 4 * int(round(COLOR.b)) : 0;  // M19
	if (has_zone_map) { zone_id = min(int(round(texture(zone_map, UV).r * 255.0)), 31); }  // M61b1
	if (((glass_zones >> zone_id) & 1) != 0) { discard; }
	float garment = show_garment ? step(0.5, min(COLOR.r, COLOR.a)) : 0.0;  // D8: el corte del relleno
	vec3 hsv = rgb_to_hsv(to_srgb(clamp(mix(skin_color, garment_color, garment) * texture(base_tex, UV).rgb, 0.0, 1.0)));
	vec3 tinted = to_linear(hsv_to_rgb(vec3(hsv.x, min(hsv.y * LINE_SATURATION, 1.0), hsv.z * LINE_VALUE)));
	vec3 line = outline_color * (1.0 - zone.x - zone.y) + face_color * zone.x + hand_color * zone.y;  // M9
	ALBEDO = mix(line, tinted, outline_tint);
}
