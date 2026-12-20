// Pasos AC.3c, AC.4 y AC.5: capas del ojo sobre la bolsa de la cara. Blanco (opaco) e iris con pupila y brillos (EYE_IRIS, transparente).
// Los brillos van en la pasada del iris: caen siempre dentro de él (AC.4a los recorta al iris).
// Iris adaptado de «Anime Style Eyes (Procedural Eye Shader)», de ProfesorShader (CC0 1.0, godotshaders.com).
// UV = posición anime menos el centro del lazo, en metros; x apunta a +X en los dos ojos (los brillos caen del mismo lado).
// UV2.x = altura relativa entre el párpado de abajo (0) y el de arriba (1), de ojos.json: da la sombra del párpado.
// La luz es la de toon_soft (D48), sin emisión propia: el bloque «Común» es idéntico al suyo (SH.2b, lo vigila probar_base_ojo.gd).
shader_type spatial;
render_mode specular_disabled;  // SH.3b: recibe el mismo ambiente que la piel

uniform float depth_pull = 0.00005;
uniform float threshold : hint_range(-1.0, 1.0) = 0.05;
uniform float softness : hint_range(0.0, 0.5) = 0.09;
uniform float shade_strength : hint_range(0.0, 1.0) = 1.0;
uniform vec3 white_color : source_color = vec3(0.92, 0.91, 0.94);
uniform vec3 white_shadow : source_color = vec3(0.78, 0.76, 0.90);
uniform float white_shadow_from = 0.62;
uniform vec3 rim_color : source_color = vec3(1.0, 0.95, 0.92);  // SH.3b: los usa el light() común; el ojo, sin rim
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
uniform float rim_width : hint_range(0.0, 1.0) = 0.3;
uniform float shadow_receive : hint_range(0.0, 1.0) = 1.0;  // SH.4: los usa el light() común
uniform vec3 hair_band_color : source_color = vec3(1.0, 0.98, 0.95);  // SH.6b: el ojo, sin banda
uniform float edge_strength : hint_range(0.0, 1.0) = 0.0;  // SH.3c: el blanco del ojo, sin banda
uniform float gloss_strength : hint_range(0.0, 1.0) = 0.0;  // SH.3d: sin brillo (los brillos del ojo son su capa, AC.5)
uniform float gloss_size : hint_range(0.0, 0.5) = 0.05;
uniform float gloss_softness : hint_range(0.0, 0.5) = 0.05;
// SL.1: relleno cálido (la sombra de la piel recibe luz rebotada: cálida desde abajo, fría desde arriba) y borde de
// contraluz (más fuerte donde la luz viene de detrás, con color propio y corte nítido opcional). 0 = como antes.  // el ojo, sin relleno ni contraluz
uniform float fill_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 fill_warm : source_color = vec3(1.0, 0.72, 0.58);
uniform vec3 fill_cool : source_color = vec3(0.70, 0.80, 1.0);
uniform float rim_back : hint_range(0.0, 1.0) = 0.0;
uniform float rim_sharp : hint_range(0.0, 1.0) = 0.0;
uniform float mid_strength : hint_range(0.0, 1.0) = 0.0;  // SL.4: rampa de 3 tonos (0: dos tonos, como antes)
uniform float mid_gap : hint_range(0.0, 0.6) = 0.3;  // F27: dónde empieza la luz alta tras el borde de la sombra (antes, fijo en 0,3)
uniform float smooth_light : hint_range(0.0, 1.0) = 0.0;  // D17a: 0 = corte de sombra (anime); 1 = luz continua (semirrealista)
uniform vec3 rim_back_color : source_color = vec3(1.0, 0.86, 0.74);
uniform float real_light : hint_range(0.0, 1.0, 1.0) = 0.0;  // SH.13: los usa el light() común; real_light lo copia la vista
uniform float real_rough : hint_range(0.05, 1.0) = 0.56;
uniform vec3 gloss_color : source_color = vec3(1.0, 0.96, 0.94);
uniform vec3 iris_color : source_color = vec3(0.55, 0.08, 0.10);
uniform float iris_size = 1.0;  // escala el iris alrededor de su centro
uniform vec2 iris_center = vec2(0.0);
uniform vec2 iris_axes = vec2(0.0061, 0.010);  // semiejes del iris entero (m)
uniform float low_b = 0.007;  // semieje vertical de la mitad de abajo (m)
uniform float y_bottom = -0.007;  // borde inferior visible (m)
uniform float y_line = 0.006;  // borde de abajo de la línea en el eje (m)
uniform float shine_side = 1.0;  // AC.5: lado de los brillos en x (+1: la luz de la vista, LIGHT_ANGLES de body_view.gd)
uniform vec3 shine_color : source_color = vec3(0.98, 0.99, 1.0);
// OV.1 (la A de OV.0): ojo con profundidad y mirada. A 0, como antes (el horneado del .glb, eye_texture.gd, no los usa).
uniform vec2 gaze = vec2(0.0);  // desplazamiento del iris por la mirada (m; EyeGaze.apply)
uniform float iris_depth = 0.0;  // metros del iris por detrás de la córnea: se desplaza con el ángulo de la cámara
uniform float shine_follow = 0.0;  // 0: brillos fijos al iris (AC.5); 1: el reflejo de la luz en la córnea
uniform vec3 light_world = vec3(0.0, 0.0, 1.0);  // hacia la luz principal, en el mundo (para shine_follow)
uniform float lid_shade = 0.0;  // sombra suave del párpado de arriba sobre el blanco y el iris
// F35: el iris en el plano de la membrana (UV2.y: distancia a él, de EyeMesh._flat); 0: en la membrana, que es un cuenco
uniform float iris_flat = 0.0;
uniform vec3 flat_normal = vec3(0.0, 0.0, 1.0);  // normal de ese plano en el espacio del modelo
// OV.2: estilo del ojo (eye_style.gd). Los de serie dejan el ojo como antes.
uniform vec3 iris_color2 : source_color = vec3(0.95, 0.75, 0.25);  // segundo color del iris
uniform float iris_mix : hint_range(0.0, 1.0) = 0.0;  // cuánto segundo color (0: nada)
uniform int iris_mode = 0;  // 0: anillo exterior; 1: degradado desde abajo
uniform float iris_lines : hint_range(0.0, 24.0, 1.0) = 0.0;  // rayas del dibujo radial (0: ninguna)
uniform float pupil_size : hint_range(0.4, 1.8) = 1.0;  // dilatada (> 1) o contraída (< 1)
uniform int pupil_shape = 0;  // 0 redonda, 1 de gato, 2 estrella, 3 corazón
uniform int shine_style = 0;  // brillo grande: 0 punto, 1 ventana, 2 estrella
uniform float shine_count : hint_range(0.0, 3.0, 1.0) = 2.0;  // brillos: el grande, el punto y otro punto
uniform float shine_size : hint_range(0.5, 2.0) = 1.0;
uniform float tear : hint_range(0.0, 1.0) = 0.0;  // humedad: brillo sobre el párpado de abajo

// AC.4: iris y pupila
const float IRIS_TOP_DARK = 0.12;  // arriba casi negro: iris × este valor
const float IRIS_DARK_FROM = 0.42;  // altura visible desde la que oscurece hacia la línea
const float IRIS_LIGHT_GAIN = 1.7;  // abajo claro y saturado: iris × ganancia + mezcla
const float IRIS_LIGHT_MIX = 0.10;
const float IRIS_MOON = 0.55;
const vec2 PUPIL_SIZE = vec2(0.26, 0.24);  // semiejes de la pupila / semiejes del iris
const float PUPIL_SOFT = 0.45;
const float PUPIL_SHADE = 0.35;
// AC.5: brillos (AC.4a): x / a hacia la luz, altura visible s y radio / a (como mucho 12 %)
const vec3 SHINE_MAIN = vec3(0.40, 0.70, 0.12);
const vec3 SHINE_DOT = vec3(-0.32, 0.18, 0.06);
const float CORNEA_R = 0.009;  // OV.1: radio de la córnea del reflejo (m)

// D23b: la sombra de cara limpia de toon_soft (su face_lit); en el ojo, la luz no cambia.
float face_lit(float lit, vec3 light) {
	return lit;
}

// ==== Común (SH.2b): idéntico en toon_soft.gdshader y eye_layers.gdshader; lo vigila probar_base_ojo.gd ====
const float SHADE_VALUE_LIGHT = 0.78;  // cuánto oscurece un color claro
const float SHADE_VALUE_DARK = 0.92;   // un color oscuro baja menos, para no acabar casi negro
const float SHADE_MIN_DROP = 6.0 / 255.0;  // SH.9: pero baja al menos esto (lo que baja la piel oscura): la tela oscura tiene sombra
const float SHADE_SATURATION = 1.08;  // colores medios y oscuros
const float SHADE_SATURATION_LIGHT = 1.35;  // colores claros: la sombra de la piel clara no debe quedar beige (D47)
const float SHADE_HUE_DEGREES = 5.0;   // hacia el rojo, por el camino corto
const float EDGE_SATURATION = 1.6;  // SH.3c: la banda del borde entre luz y sombra, más saturada que el color
const float EDGE_HUE_DEGREES = 8.0;  // y más girada hacia el rojo que la sombra

varying vec3 shade_ratio;
varying vec3 edge_ratio;  // SH.3c: edge_of(color) / color
// SH.11: los números sueltos van de cuatro en cuatro: cada varying ocupa un sitio entero de los 32 aunque sea un float, y las
// piezas ya los llenaban. Se usan por su nombre, como antes; pack_b.w está libre.
varying vec4 pack_a;
varying vec4 pack_b;
#define gloss_mask pack_a.x  // SH.3d: 1 donde puede haber brillo (piel con luces), 0 donde no
#define lips_shine pack_a.y  // PO.1: brillo de labial aquí (0 fuera de los labios y en el ojo)
#define edge_from pack_a.z  // X.7: umbral de la luz aquí (threshold; en la cara, threshold - face_light)
#define band_amount pack_a.w  // SH.6b: banda de brillo del pelo aquí (0 fuera de ella y en todo lo que no es pelo)
#define receive pack_b.x  // SH.4: cuánto oscurece la sombra proyectada aquí (0: nada; 1: hasta el color de sombra)
#define through_amount pack_b.y  // SL.3: translucidez aquí (finura de grosor.png × translucency; 0 fuera de la piel y en el ojo)
#define face_spot pack_b.z  // SL.3: brillo de cara aquí (A de maquillaje.png × face_shine; 0 fuera de las manchas y en el ojo)

vec3 to_srgb(vec3 c) {
	return mix(12.92 * c, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

vec3 rgb_to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-5)), d / (q.x + 1e-5), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

// El giro se reduce en colores casi neutros: blanco, gris y negro no cogen matiz.
vec3 shade_of(vec3 color) {
	vec3 hsv = rgb_to_hsv(to_srgb(clamp(color, 0.0, 1.0)));
	float to_red = fract(0.5 - hsv.x) - 0.5;
	float turn = clamp(to_red, -SHADE_HUE_DEGREES / 360.0, SHADE_HUE_DEGREES / 360.0) * min(hsv.y * 4.0, 1.0);
	float value = mix(SHADE_VALUE_DARK, SHADE_VALUE_LIGHT, smoothstep(0.2, 0.8, hsv.z));
	float saturation = mix(SHADE_SATURATION, SHADE_SATURATION_LIGHT, smoothstep(0.75, 0.92, hsv.z));
	vec3 shaded = vec3(fract(hsv.x + turn), min(hsv.y * saturation, 1.0), max(min(hsv.z * value, hsv.z - SHADE_MIN_DROP), 0.0));
	return mix(color, to_linear(hsv_to_rgb(shaded)), shade_strength);
}

// SH.3c: color de la banda cálida del borde entre luz y sombra (la luz que «se cuela» bajo la piel): mismo valor que el
// color, más saturado y girado hacia el rojo. Como en shade_of, blanco, gris y negro no cogen matiz.
vec3 edge_of(vec3 color) {
	vec3 hsv = rgb_to_hsv(to_srgb(clamp(color, 0.0, 1.0)));
	float to_red = fract(0.5 - hsv.x) - 0.5;
	float turn = clamp(to_red, -EDGE_HUE_DEGREES / 360.0, EDGE_HUE_DEGREES / 360.0) * min(hsv.y * 4.0, 1.0);
	return to_linear(hsv_to_rgb(vec3(fract(hsv.x + turn), min(hsv.y * EDGE_SATURATION, 1.0), hsv.z)));
}

// D17a: luz continua, sin corte: media Lambert al cuadrado desde el umbral (x = N·L - umbral). Sube siempre con x, sin
// escalones, y deja algo de luz en la parte de atrás. smooth_light mezcla el corte del anime con esta.
float smooth_lit(float cut, float x) {
	float half_lambert = clamp(0.5 + 0.5 * x, 0.0, 1.0);
	return mix(cut, half_lambert * half_lambert, smooth_light);
}

const float OMNI_FULL = 0.5;  // SH.3a: a partir de esta atenuación una omni o foco da su suelo de sombra entero

const float REAL_GLOSS = 1.5;  // SH.13: con «Brillo» (gloss_strength) a 0,6, el de la muestra elegida
const float BOUNCE_GAIN = 1.25;  // SH.13: para que fill_cool y fill_warm tiñan sin oscurecer
const float ACCENT_GLOSS = 0.12;  // y en las luces de acento, casi nada: si no, el contraluz deja manchas blancas
const float ACCENT_FLAT = 0.45;  // SH.13: parte del contraluz en lo que mira de frente a la cámara
// SH.13: el brillo de una piel de rugosidad real_rough (GGX, con el Fresnel de la piel, 0,028): ancho y suave.
float real_gloss(vec3 n, vec3 l, vec3 v) {
	vec3 h = normalize(l + v);
	float nl = clamp(dot(n, l), 0.0, 1.0);
	float nh = clamp(dot(n, h), 0.0, 1.0);
	float a2 = pow(real_rough, 4.0);
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float fresnel = 0.028 + 0.972 * pow(1.0 - clamp(dot(h, v), 0.0, 1.0), 5.0);
	return a2 / (d * d) * fresnel * 0.25 / max(0.15, mix(nl, clamp(dot(n, v), 0.0, 1.0), 0.5)) * nl;
}

void light() {
	float lit = smooth_lit(smoothstep(edge_from - softness, edge_from + softness, dot(NORMAL, LIGHT)), dot(NORMAL, LIGHT) - edge_from);
	vec3 light_in_world = (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz;  // D23b: para la sombra de cara limpia (face_lit)
	lit = face_lit(lit, light_in_world);
	lit *= mix(1.0, smoothstep(0.15, 0.85, ATTENUATION), receive);  // SH.4: sombra proyectada, según receive
	vec3 full = LIGHT_COLOR / PI;
	// La direccional no se apaga con la distancia; omni y foco, sí, sin salto al llegar a su alcance.
	float reach = LIGHT_IS_DIRECTIONAL ? 1.0 : mix(smoothstep(0.0, OMNI_FULL, ATTENUATION), ATTENUATION, real_light);
	float below = 0.5 - 0.5 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	// SH.13: en el semirrealista la sombra es honda: queda «Relleno» (fill_strength) de la luz, algo fría por arriba y cálida
	// por abajo, como la que rebota del cielo y del suelo. En el anime, el color de sombra de siempre.
	vec3 bounce = mix(vec3(1.0), mix(fill_cool, fill_warm, below) * BOUNCE_GAIN, 0.5);
	vec3 shade = mix(shade_ratio, shade_ratio * fill_strength * bounce, real_light);
	// SH.3b: el rim es luz (sin luz no brilla) y entra en el tono de cada luz, antes del max().
	float rim = smoothstep(1.0 - rim_width, 1.0, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	// SH.3c: la banda vale 1 a mitad del paso de luz a sombra (también en el borde de la sombra proyectada) y 0 fuera.
	float band = 4.0 * lit * (1.0 - lit) * edge_strength;
	vec3 base = mix(shade, vec3(1.0), lit) * mix(vec3(1.0), edge_ratio, band);
	// SL.4: rampa de 3 tonos: sombra, un tono medio cálido (entre los dos, teñido como la banda) y luz, que empieza
	// mid_gap (F27) más allá del borde de la sombra. Con mid_strength = 0, los dos tonos de antes.
	const float MID_LIGHT = 0.55;
	float lit_high = face_lit(smooth_lit(smoothstep(edge_from + mid_gap - softness, edge_from + mid_gap + softness, dot(NORMAL, LIGHT)),
		dot(NORMAL, LIGHT) - edge_from - mid_gap), light_in_world)
		* mix(1.0, smoothstep(0.15, 0.85, ATTENUATION), receive);
	vec3 ramp = mix(mix(shade, mix(shade, vec3(1.0), MID_LIGHT) * edge_ratio, lit), vec3(1.0), lit_high);
	base = mix(base, ramp, mid_strength);
	// SL.1: relleno, solo en la piel (gloss_mask) y en la parte sin luz: acerca la sombra al color con luz, teñido.
	base += (1.0 - real_light) * fill_strength * gloss_mask * (1.0 - lit) * max(vec3(1.0) - shade_ratio, vec3(0.0)) * mix(fill_cool, fill_warm, below);
	// SL.3: translucidez: con la luz detrás, lo fino de la piel (orejas, aletas de la nariz, dedos) deja pasar luz cálida:
	// el tono se acerca al de la banda (edge_ratio, la luz bajo la piel) por THROUGH_GAIN, para que se vea también en la
	// piel oscura (D47). Va dentro del tono de esta luz: con el max(), contraluz y luz de frente no se suman.
	const float THROUGH_GAIN = 1.5;
	float through = pow(clamp(dot(VIEW, -normalize(LIGHT + 0.3 * NORMAL)), 0.0, 1.0), 2.0) * through_amount;
	base = mix(base, max(base, edge_ratio * THROUGH_GAIN), through);
	// SL.1: borde de contraluz, solo en la piel: en el lado que mira a la luz, cuanto más detrás esté la luz, más fuerte.
	float back_shape = smoothstep(1.0 - rim_width, mix(1.0, 1.0 - rim_width + 0.02, rim_sharp), 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	float back = back_shape * smoothstep(-0.1, 0.4, dot(NORMAL, LIGHT)) * clamp(0.5 - 0.5 * dot(LIGHT, VIEW), 0.0, 1.0)
		* rim_back * gloss_mask;
	// SH.3d: brillo suave de piel (D49). Mancha de borde suave alrededor del medio vector, solo en la parte con luz. Aclara
	// el color de la piel por un factor (como mucho ×(1 + gloss_color)): igual de suave en piel clara y oscura.
	float gloss = smoothstep(1.0 - gloss_size - gloss_softness, 1.0 - gloss_size + gloss_softness,
		dot(NORMAL, normalize(LIGHT + VIEW))) * lit * (gloss_mask * gloss_strength * (1.0 - real_light) + lips_shine);
	// SL.3: brillos de cara (manchas de face_spot), enteros donde da la luz de cara: un lóbulo más ancho que el del brillo.
	float spot = smoothstep(0.5, 0.8, dot(NORMAL, normalize(LIGHT + VIEW))) * lit * face_spot;
	// SH.6b: la banda del pelo aclara el color del pelo como el brillo de piel, solo donde da la luz.
	vec3 tone = full * (base + rim_color * rim * rim_strength + gloss_color * (gloss + spot) + hair_band_color * band_amount * lit + rim_back_color * back) * reach;
	// SH.12: cuánto manda la sombra de esta luz: su «Specular» de Godot. 1 (de serie), luz principal: donde no llega pone su
	// color de sombra, como siempre. 0, luz de acento (contraluz, luces de color): solo cuenta donde da; si no, su color
	// de sombra teñía toda la piel, también la que no alcanza.
	float main_light = clamp(SPECULAR_AMOUNT, 0.0, 1.0);
	tone *= mix(clamp(max(lit, back), 0.0, 1.0), 1.0, main_light);
	// Lo que una luz de acento deja pasar por lo fino (orejas, dedos; SL.3) se suma a la principal: con el max() no se vería.
	vec3 passed = full * edge_ratio * edge_ratio * THROUGH_GAIN * through * reach * (1.0 - main_light);
	if (real_light > 0.5) {
		// SH.13: lo iluminado se suma entre luces; la sombra (solo la de la luz principal) va aparte, en SPECULAR_LIGHT, y ahí
		// manda la más fuerte: así el resultado tampoco depende del orden de las luces. Con una sola luz, suma tone.
		vec3 floor_tone = full * shade * reach * main_light;
		if (LIGHT_IS_DIRECTIONAL) {  // el contraluz luce en el borde; en lo que mira a la cámara (al girarla), menos: no quema
			tone *= mix(mix(ACCENT_FLAT, 1.0, pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5)), 1.0, main_light);
		}
		tone += full * reach * real_gloss(NORMAL, LIGHT, VIEW) * REAL_GLOSS * gloss_strength * gloss_mask
			* mix(ACCENT_GLOSS, 1.0, main_light) * mix(1.0, smoothstep(0.15, 0.85, ATTENUATION), receive) / max(ALBEDO, vec3(0.05));
		DIFFUSE_LIGHT += tone + passed - floor_tone;
		SPECULAR_LIGHT = max(SPECULAR_LIGHT, floor_tone * ALBEDO);
	} else {
		// SH.3a: las luces no se suman, manda la más fuerte en cada canal. max() no depende del orden en que Godot
		// evalúa las luces: un contraluz no aclara la cara de delante y dos suelos de sombra no se acumulan.
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, tone);
		SPECULAR_LIGHT += passed * ALBEDO;
	}
}
// ==== Fin del común ====

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * depth_pull;
	POSITION = PROJECTION_MATRIX * view;
}

// OV.2: cuánto tapa la pupila en q (unidades de la pupila: 1 = su borde redondo). La redonda, como antes.
float pupil_cover(vec2 q) {
	if (pupil_shape == 0) {
		return 1.0 - smoothstep(1.0 - PUPIL_SOFT, 1.0, length(q));
	}
	float d;
	if (pupil_shape == 1) {  // de gato: rendija vertical
		d = length(q * vec2(3.2, 0.85));
	} else if (pupil_shape == 2) {  // estrella de 5 puntas
		float turn = atan(q.x, q.y);
		d = length(q) / mix(0.55, 1.15, pow(abs(cos(2.5 * turn)), 3.0));
	} else {  // corazón, con la punta abajo
		vec2 h = q * 1.15 + vec2(0.0, 0.15);
		d = length(vec2(h.x, h.y - sqrt(abs(h.x)) * 0.75)) / 0.9;
	}
	float aa = max(fwidth(d), 0.001);
	return 1.0 - smoothstep(1.0 - 0.12 - aa, 1.0, d);
}

// Color y cobertura del iris: abajo, media elipse de semieje fijo; arriba, otra hasta lo alto del iris entero.
vec4 iris_layer(vec2 p) {
	vec2 axes = iris_axes * iris_size;
	float low = low_b * iris_size;
	float bottom = iris_center.y - axes.y;
	float waist = bottom + low;
	float top_b = max(iris_center.y + axes.y - waist, 0.0001);
	vec2 q = vec2((p.x - iris_center.x) / axes.x, (p.y - waist) / (p.y < waist ? low : top_b));
	float r = length(q);
	float aa = max(fwidth(r), 0.0001);
	float s = (p.y - y_bottom) / (y_line - y_bottom);
	float t = clamp((p.y - bottom) / (2.0 * axes.y), 0.0, 1.0);
	vec3 bright = min(iris_color * IRIS_LIGHT_GAIN + vec3(IRIS_LIGHT_MIX), vec3(1.0));
	vec3 c = mix(bright, iris_color, smoothstep(0.08, 0.55, t));
	float moon_in = 1.0 - smoothstep(0.80, 0.94, length((q - vec2(0.0, 0.32)) / vec2(0.92, 1.0)));
	float moon = (1.0 - smoothstep(0.86, 0.97, r)) * (1.0 - moon_in) * smoothstep(0.05, -0.45, q.y);
	c = mix(c, min(bright * 1.2 + vec3(0.06), vec3(1.0)), moon * IRIS_MOON);
	// OV.2: segundo color (anillo exterior o degradado desde abajo) y dibujo radial.
	float second = iris_mode == 0 ? smoothstep(0.55, 0.92, r) : 1.0 - smoothstep(0.0, 0.75, t);
	c = mix(c, iris_color2 * mix(1.0, 0.7, smoothstep(0.08, 0.55, t)), second * iris_mix);
	float rays = smoothstep(0.55, 1.0, 0.5 + 0.5 * cos(atan(q.y, q.x) * iris_lines)) * smoothstep(0.32, 0.55, r) * (1.0 - smoothstep(0.82, 0.95, r));
	c = mix(c, c * 0.55, rays * 0.6 * step(0.5, iris_lines));
	float pupil = pupil_cover((p - iris_center) / axes / (PUPIL_SIZE * pupil_size));
	c = mix(c, iris_color * PUPIL_SHADE, pupil);
	c = mix(c, iris_color * IRIS_TOP_DARK, smoothstep(IRIS_DARK_FROM, 0.98, s));
	c = mix(c, iris_color * 0.30, smoothstep(0.88, 1.0, r) * 0.7);
	return vec4(c, 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r));
}

// 1 dentro del círculo de radio radius alrededor de center (en metros), con el borde suavizado un píxel.
float disc(vec2 p, vec2 center, float radius) {
	float d = length(p - center);
	float aa = max(fwidth(d), 0.000001);
	return 1.0 - smoothstep(radius - aa, radius + aa, d);
}

// OV.2: el brillo grande con su estilo (0 punto: igual que disc; 1 ventana de 4 cristales; 2 estrella de 4 puntas).
float shine_shape(vec2 p, vec2 center, float radius) {
	if (shine_style == 0) {
		return disc(p, center, radius);
	}
	vec2 d = abs(p - center) / radius;
	float aa = max(fwidth(d.x), 0.001);
	if (shine_style == 1) {
		float box = (1.0 - smoothstep(1.1 - aa, 1.1 + aa, d.x)) * (1.0 - smoothstep(0.85 - aa, 0.85 + aa, d.y));
		float cross = max(1.0 - smoothstep(0.12 - aa, 0.12 + aa, d.x), 1.0 - smoothstep(0.12 - aa, 0.12 + aa, d.y));
		return box * (1.0 - cross);
	}
	return 1.0 - smoothstep(1.0 - aa * 2.0, 1.0 + aa * 2.0, sqrt(d.x) + sqrt(d.y));
}

// OV.2: el brillo grande y, según shine_count, el punto y otro punto más (entre los dos), con shine_size.
float shine_spots(vec2 p, vec2 big_at, vec2 dot_at, float a) {
	float big = shine_count >= 0.5 ? shine_shape(p, big_at, SHINE_MAIN.z * a * shine_size) : 0.0;
	float small = shine_count >= 1.5 ? disc(p, dot_at, SHINE_DOT.z * a * shine_size) : 0.0;
	float third = shine_count >= 2.5 ? disc(p, mix(big_at, dot_at, 0.5) + vec2(0.35 * a, 0.0), 0.04 * a * shine_size) : 0.0;
	return max(max(big, small), third);
}

// AC.5: un brillo grande arriba, hacia la luz, y un punto pequeño abajo, al otro lado. Crecen con el iris.
float shine_layer(vec2 p) {
	float a = iris_axes.x * iris_size;
	float span = y_line - y_bottom;
	vec2 big_at = vec2(iris_center.x + shine_side * SHINE_MAIN.x * a, y_bottom + SHINE_MAIN.y * span);
	vec2 dot_at = vec2(iris_center.x + shine_side * SHINE_DOT.x * a, y_bottom + SHINE_DOT.y * span);
	return shine_spots(p, big_at, dot_at, a);
}

// OV.1: el reflejo de la luz en una córnea de radio CORNEA_R (en at) y un punto pequeño al otro lado.
float light_shine(vec2 p, vec2 at) {
	float a = iris_axes.x * iris_size;
	vec2 center = iris_center + gaze;
	vec2 dot_at = center - 0.8 * (at - center) - vec2(0.0, 0.25 * a);
	return shine_spots(p, at, dot_at, a);
}

void fragment() {
#ifdef EYE_IRIS
	// OV.1: ejes del plano del ojo en la vista (x hacia +X del modelo), para el paralaje y el reflejo.
	vec3 n = normalize(NORMAL);
	vec3 tx = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * vec3(1.0, 0.0, 0.0));
	tx = normalize(tx - n * dot(tx, n));
	vec3 ty = cross(n, tx);
	vec3 view_model = normalize(inverse(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX)) * VIEW);  // F35
	vec2 flat_shift = iris_flat * UV2.y * view_model.xy / max(dot(view_model, flat_normal), 0.2);
	vec4 iris = iris_layer(UV - iris_depth * vec2(dot(VIEW, tx), dot(VIEW, ty)) / max(dot(VIEW, n), 0.2) - flat_shift - gaze);
	vec3 h = normalize(normalize((VIEW_MATRIX * vec4(light_world, 0.0)).xyz) + VIEW);
	float shine = mix(shine_layer(UV - gaze), light_shine(UV, iris_center + gaze + CORNEA_R * vec2(dot(h, tx), dot(h, ty))), shine_follow);
	vec3 color = mix(iris.rgb, shine_color, shine);
	ALPHA = iris.a;
#else
	vec3 color = mix(white_color, white_shadow, smoothstep(white_shadow_from, 1.0, UV2.x));
#endif
	color *= mix(1.0, 1.0 - lid_shade, smoothstep(0.5, 1.0, UV2.x));  // OV.1: sombra del párpado
	color = mix(color, shine_color, tear * 0.85 * (1.0 - smoothstep(0.0, 0.16, UV2.x)));  // OV.2: humedad
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	shade_ratio = shade_of(color) / max(color, vec3(0.0001));
	edge_ratio = edge_of(color) / max(color, vec3(0.0001));
	gloss_mask = 0.0;
	lips_shine = 0.0;
	receive = shadow_receive;
	edge_from = threshold;
	band_amount = 0.0;
	through_amount = 0.0;  // SL.3: sin translucidez ni brillos de cara
	face_spot = 0.0;
	ALBEDO = color;
}
