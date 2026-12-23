shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : hint_default_black, filter_nearest, repeat_disable;

uniform bool use_normal_map = false;
uniform bool use_orm_map = false;
uniform bool recolor_enabled = true;
uniform float default_roughness : hint_range(0.0, 1.0) = 0.78;
uniform float default_metallic : hint_range(0.0, 1.0) = 0.0;

uniform vec4 color_piel : source_color = vec4(0.94, 0.75, 0.61, 1.0);
uniform vec4 color_pelo : source_color = vec4(0.42, 0.29, 0.18, 1.0);
uniform vec4 color_ojos : source_color = vec4(0.31, 0.54, 0.29, 1.0);
uniform vec4 color_ropa1 : source_color = vec4(0.24, 0.52, 0.30, 1.0);
uniform vec4 color_ropa2 : source_color = vec4(0.31, 0.45, 0.62, 1.0);
uniform vec4 color_calzado : source_color = vec4(0.35, 0.23, 0.15, 1.0);

uniform float fuerza_piel : hint_range(0.0, 1.0) = 0.55;
uniform float fuerza_pelo : hint_range(0.0, 1.0) = 0.92;
uniform float fuerza_ojos : hint_range(0.0, 1.0) = 0.95;
uniform float fuerza_ropa1 : hint_range(0.0, 1.0) = 0.88;
uniform float fuerza_ropa2 : hint_range(0.0, 1.0) = 0.82;
uniform float fuerza_calzado : hint_range(0.0, 1.0) = 0.82;

// Vida y expresiones en tiempo real
uniform float parpadeo : hint_range(0.0, 1.0) = 0.0;
uniform float rubor_extra : hint_range(0.0, 1.0) = 0.0;
uniform float cansancio : hint_range(0.0, 1.0) = 0.0;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

vec3 recolorear_hsv(vec3 orig_rgb, vec3 target_rgb, float sat_mix, float val_mix) {
	vec3 o = rgb2hsv(orig_rgb);
	vec3 t = rgb2hsv(target_rgb);
	float nh = t.x;
	float ns = mix(o.y, t.y, sat_mix);
	float nv = mix(o.z, clamp(o.z * (0.45 + 0.95 * t.z), 0.0, 1.0), val_mix);
	return hsv2rgb(vec3(nh, ns, nv));
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	vec3 col = tex.rgb;
	int zone = int(round(texture(mask_tex, UV).r * 8.0));

	if (recolor_enabled) {
		if (zone == 1) {
			col = recolorear_hsv(col, color_piel.rgb, fuerza_piel * 0.65, fuerza_piel * 0.50);
		} else if (zone == 2) {
			col = recolorear_hsv(col, color_pelo.rgb, fuerza_pelo, 0.65);
		} else if (zone == 3) {
			col = recolorear_hsv(col, color_ojos.rgb, fuerza_ojos, 0.45);
		} else if (zone == 4) {
			col = recolorear_hsv(col, color_ropa1.rgb, fuerza_ropa1, 0.35);
		} else if (zone == 5) {
			col = recolorear_hsv(col, color_ropa2.rgb, fuerza_ropa2, 0.30);
		} else if (zone == 6) {
			col = recolorear_hsv(col, color_calzado.rgb, fuerza_calzado, 0.48);
		}
	}

	// Parpadeo natural sobre iris (3) y esclerótica (7) usando el tono de piel del personaje
	if ((zone == 3 || zone == 7) && parpadeo > 0.01) {
		vec3 tono_parpado = (recolor_enabled ? color_piel.rgb : vec3(0.92, 0.75, 0.64)) * 0.86;
		// Sutil línea oscura de pestañas al cerrar completamente los ojos
		vec3 linea_pestana = vec3(0.20, 0.13, 0.11);
		float es_iris = zone == 3 ? 1.0 : 0.0;
		vec3 cerrado = mix(tono_parpado, linea_pestana, smoothstep(0.65, 1.0, parpadeo) * 0.38 * es_iris);
		col = mix(col, cerrado, smoothstep(0.0, 1.0, parpadeo));
	}

	// Expresión facial sutil sobre la piel (rubor feliz / palidez cansada)
	if (zone == 1) {
		if (rubor_extra > 0.01) {
			col = mix(col, col * vec3(1.06, 0.93, 0.93), rubor_extra * 0.45);
		}
		if (cansancio > 0.01) {
			float luma = dot(col, vec3(0.299, 0.587, 0.114));
			col = mix(col, vec3(luma) * vec3(0.94, 0.96, 1.02), cansancio * 0.24);
		}
	}

	ALBEDO = col;
	if (use_orm_map) {
		vec3 orm = texture(orm_tex, UV).rgb;
		ROUGHNESS = orm.g;
		METALLIC = orm.b;
	} else {
		ROUGHNESS = default_roughness;
		METALLIC = default_metallic;
	}
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
}
