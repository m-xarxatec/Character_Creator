// Material del cuerpo en estilo ilustración (pasos 3.12 y 3.10): piel o prenda según el color por vértice `garment`
// (en el rojo o en el alfa, corte en 0,5), con 3 tonos planos de bordes suaves, sombra cálida, luz de contorno (rim) suave y sin
// brillo. El medio y la sombra salen del color base, más oscuro (lo multiplican: 1 = sin cambio), así que valen
// para cualquier color.
// Contorno: outline.gdshader como next_pass de este material (lo monta body_material.gd).
// `unlit`: sin luces ni rim, color exacto (EMISSION = color); para las pruebas de color de la prenda.
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

uniform vec3 skin_color : source_color = vec3(0.80, 0.80, 0.80);
uniform vec3 garment_color : source_color = vec3(0.20, 0.20, 0.23);
uniform vec3 mouth_color : source_color = vec3(0.03, 0.02, 0.02);  // 9.8b (D58): interior de la boca (verde del color = 0)
uniform bool show_garment = true;
uniform bool unlit = false;
uniform float mid_shade : hint_range(0.0, 1.0) = 0.9;
uniform float shadow_shade : hint_range(0.0, 1.0) = 0.73;
uniform float mid_threshold : hint_range(-1.0, 1.0) = 0.45;
uniform float shadow_threshold : hint_range(-1.0, 1.0) = 0.0;
uniform float softness : hint_range(0.0, 0.5) = 0.04;
uniform vec3 rim_color : source_color = vec3(1.0, 0.95, 0.92);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.25;
uniform float rim_width : hint_range(0.0, 1.0) = 0.3;
uniform sampler2D hide_mask : hint_default_transparent, filter_nearest, repeat_disable;  // 12.1b: piel bajo la ropa
uniform sampler2D base_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;  // 13.3h: textura de la pieza
// M69b: relieve de la piel, como en toon_soft.gdshader (misma fórmula), pero solo mueve los bordes de los 3 tonos: sin tinte.
// M69e: la oscuridad natural (B), sí: fija, hacia shadow_shade.
uniform sampler2D skin_relief : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D skin_regions : hint_default_black, filter_nearest, repeat_disable;
uniform float muscle_definition : hint_range(0.0, 1.0) = 0.0;
uniform float fold_amount : hint_range(0.0, 1.0) = 0.0;
uniform float def_chest : hint_range(0.0, 2.0) = 1.0;
uniform float def_abs : hint_range(0.0, 2.0) = 1.0;
uniform float def_back : hint_range(0.0, 2.0) = 1.0;
uniform float def_shoulders : hint_range(0.0, 2.0) = 1.0;
uniform float def_arms : hint_range(0.0, 2.0) = 1.0;
uniform float def_glutes : hint_range(0.0, 2.0) = 1.0;
uniform float def_thighs : hint_range(0.0, 2.0) = 1.0;
uniform float def_calves : hint_range(0.0, 2.0) = 1.0;
uniform float fold_breast : hint_range(0.0, 2.0) = 1.0;
uniform float fold_buttocks : hint_range(0.0, 2.0) = 1.0;
uniform float fold_armpit : hint_range(0.0, 2.0) = 1.0;
uniform float fold_groin : hint_range(0.0, 2.0) = 1.0;
uniform float fold_navel : hint_range(0.0, 2.0) = 1.0;
uniform float fold_collar : hint_range(0.0, 2.0) = 1.0;
uniform float body_muscle = 0.5;
uniform float body_weight = 0.5;
uniform float relief_shift : hint_range(0.0, 1.0) = 0.35;
uniform float relief_dark : hint_range(0.0, 1.0) = 0.6;  // M69e: = toon_soft (hacia shadow_shade)

varying float relief;  // M69b: hondura × relief_shift aquí (0: sin relieve)

const float RELIEF_FAT = 0.8;  // = toon_soft
float relief_depth(vec2 uv, float skin) {
	if (muscle_definition + fold_amount <= 0.0 || skin <= 0.0) {
		return 0.0;
	}
	vec2 groove = texture(skin_relief, uv).rg;
	vec2 ids = texture(skin_regions, uv).gb;
	int muscle_id = int(round(ids.x * 255.0 / 25.0));
	int fold_id = int(round(ids.y * 255.0 / 25.0));
	float muscles[8] = float[8](def_chest, def_abs, def_back, def_shoulders, def_arms, def_glutes, def_thighs, def_calves);
	float folds[6] = float[6](fold_breast, fold_buttocks, fold_armpit, fold_groin, fold_navel, fold_collar);
	float muscle_zone = muscle_id >= 1 && muscle_id <= 8 ? muscles[muscle_id - 1] : 1.0;
	float fold_zone = fold_id >= 1 && fold_id <= 6 ? folds[fold_id - 1] : 1.0;
	float build = clamp(body_muscle - RELIEF_FAT * (body_weight - 0.5), 0.0, 1.5);
	return (groove.r * muscle_definition * muscle_zone * build + groove.g * fold_amount * fold_zone) * skin;
}

// M69e: = toon_soft (oscuridad natural, B de relieve.png).
float relief_darkness(vec2 uv, float skin) {
	if (fold_amount <= 0.0 || skin <= 0.0) {
		return 0.0;
	}
	float dark = texture(skin_relief, uv).b;
	float id = texture(skin_regions, uv).b;
	int fold_id = int(round(id * 255.0 / 25.0));
	float folds[6] = float[6](fold_breast, fold_buttocks, fold_armpit, fold_groin, fold_navel, fold_collar);
	float fold_zone = fold_id >= 1 && fold_id <= 6 ? folds[fold_id - 1] : 1.0;
	return dark * fold_amount * fold_zone * skin;
}

void fragment() {
	if (texture(hide_mask, UV).a > 0.5) { discard; }
	// `garment` está en el rojo en el editor (alfa 1) y en el alfa en el .glb (RGB blanco, para que la norma glTF no
	// tiña el material; ver glb_exporter.gd). El menor de los dos vale en ambos casos sin interruptor.
	float garment = show_garment ? step(0.5, min(COLOR.r, COLOR.a)) : 0.0;
	vec3 color = mix(skin_color, garment_color, garment) * texture(base_tex, UV).rgb;
	color = mix(color, mouth_color, (1.0 - COLOR.g) * (1.0 - garment));  // 9.8b: el verde es 0 en la bolsa de la boca
	relief = relief_depth(UV, 1.0 - garment) * relief_shift;  // M69b
	float dark = relief_dark * relief_darkness(UV, 1.0 - garment);  // M69e: oscuridad natural, fija, hacia el tono de sombra
	if (dark > 0.0) {
		color = mix(color, color * shadow_shade, min(dark, 1.0));
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (unlit) {
		ALBEDO = vec3(0.0);
		EMISSION = color;
	} else {
		ALBEDO = color;
		float rim = smoothstep(1.0 - rim_width, 1.0, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
		EMISSION = rim_color * color * rim * rim_strength;
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT) - relief;  // M69b: bajar ndl = subir los dos umbrales
	float to_mid = smoothstep(shadow_threshold - softness, shadow_threshold + softness, ndl);
	float to_lit = smoothstep(mid_threshold - softness, mid_threshold + softness, ndl);
	vec3 tone = vec3(mix(mix(shadow_shade, mid_shade, to_mid), 1.0, to_lit));
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * tone;  // LIGHT_COLOR ya viene multiplicado por PI
}
