shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// ---------- Correnteza ----------
uniform bool use_uv_flow = true;
uniform vec2 flow_direction = vec2(1.0, 0.0);
uniform float flow_speed : hint_range(0.0, 5.0) = 0.8;
uniform float wave_time = 0.0;
uniform float uv_scale = 10.0;

// ---------- Cores ----------
uniform vec4 shallow_color : source_color = vec4(0.38, 0.82, 0.88, 1.0);
uniform vec4 deep_color : source_color = vec4(0.06, 0.34, 0.60, 1.0);
uniform vec4 sky_tint : source_color = vec4(0.75, 0.92, 1.00, 1.0);
uniform float depth_distance : hint_range(0.05, 10.0) = 1.2;
uniform float clarity : hint_range(0.0, 1.0) = 0.42;
uniform float edge_fade : hint_range(0.01, 0.5) = 0.08;

// ---------- Superfície ----------
uniform float ripple_scale : hint_range(0.05, 5.0) = 0.85;
uniform float ripple_strength : hint_range(0.0, 3.0) = 0.55;
uniform float wave_height : hint_range(0.0, 0.5) = 0.025;
uniform float refraction_strength : hint_range(0.0, 0.1) = 0.02;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.06;
uniform float specular_value : hint_range(0.0, 1.0) = 0.55;

// ---------- Espuma ----------
uniform vec4 foam_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float foam_width : hint_range(0.0, 2.0) = 0.30;
uniform float foam_lines : hint_range(0.0, 1.0) = 0.65;
uniform float foam_streaks : hint_range(0.0, 1.0) = 0.18;
uniform float river_half_width = 3.0;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying vec3 world_pos;

// Chuva: anéis que se abrem na superfície (0 = sem chuva, 1 = tempestade).
global uniform float chuva_forca;

// ---------------------------------------------------------- Ruído
vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453);
}

float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(dot(hash2(i), f),
				   dot(hash2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), u.x),
			   mix(dot(hash2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)),
				   dot(hash2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)), u.x), u.y);
}

// 2 oitavas: mais leve e mais limpo para estilo cartoon
float fbm2(vec2 p) {
	float v = 0.5 * gnoise(p);
	v += 0.25 * gnoise(p * 2.03 + vec2(17.0, 9.0));
	return v;
}

vec2 flow_space(vec2 p) {
	if (use_uv_flow) {
		return vec2(p.y, p.x);
	}
	vec2 fd = normalize(flow_direction);
	return vec2(dot(p, fd), dot(p, vec2(-fd.y, fd.x)));
}

float ripple_height(vec2 p, float t) {
	vec2 q = flow_space(p) * ripple_scale;
	float h = fbm2(q * vec2(0.7, 1.0) - vec2(t * flow_speed, 0.0));
	h += 0.45 * fbm2(q * 2.1 - vec2(t * flow_speed * 1.5, t * 0.15));
	return h;
}

// Reconstrói a posição em World Space a partir do depth buffer (Godot 4.3+)
vec3 depth_to_world(vec2 uv, mat4 inv_proj, mat4 inv_view) {
	float raw = texture(depth_tex, uv).r;
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, raw, 1.0);
	view.xyz /= view.w;
	return (inv_view * vec4(view.xyz, 1.0)).xyz;
}

// ---------------------------------------------------------- Vertex
void vertex() {
	vec3 base_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = use_uv_flow ? UV * uv_scale : base_world.xz;
	vec2 q = flow_space(p);
	float shore = abs(UV.x * 2.0 - 1.0);
	float bank_lock = 1.0 - smoothstep(0.70, 0.98, shore);
	VERTEX.y += (sin(q.x * 1.3 - wave_time * flow_speed * 2.5) * 0.6
			   + sin(q.x * 0.7 + q.y * 1.9 - wave_time * flow_speed * 1.7) * 0.4) * wave_height * bank_lock;
	// Recalcula depois do deslocamento: funciona com escala/rotação no nó
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// ---------------------------------------------------------- Fragment
void fragment() {
	vec2 p = use_uv_flow ? UV * uv_scale : world_pos.xz;
	float t = wave_time;

	// --- Normal das ondulações ---
	float e = 0.05;
	float h0 = ripple_height(p, t);
	float hx = ripple_height(p + vec2(e, 0.0), t);
	float hz = ripple_height(p + vec2(0.0, e), t);
	vec2 grad = vec2(hx - h0, hz - h0) / e * ripple_strength * 0.14;
	if (chuva_forca > 0.001) {
		// Duas camadas de células; em cada uma, um anel nasce em hora aleatória e abre.
		for (int camada = 0; camada < 2; camada++) {
			vec2 rp = world_pos.xz * 1.7 + vec2(float(camada) * 0.37, float(camada) * 0.61);
			vec2 celula = floor(rp);
			vec2 sorte = hash2(celula + float(camada) * 13.0) * 0.5 + 0.5;
			if (sorte.y > 0.25 + 0.75 * chuva_forca) {
				continue;
			}
			vec2 f = fract(rp) - 0.5 - (sorte - 0.5) * 0.4;
			float r = length(f);
			float fase = fract(TIME * (0.9 + sorte.x * 0.6) + sorte.y * 7.0);
			float onda = sin((r - fase * 0.45) * 55.0) * smoothstep(0.08, 0.0, abs(r - fase * 0.45)) * (1.0 - fase);
			grad += (f / max(r, 0.001)) * onda * 0.9 * chuva_forca;
		}
	}
	vec3 nmap = normalize(vec3(-grad.x, -grad.y, 1.0));
	NORMAL_MAP = nmap * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;

	// NORMAL_MAP não altera NORMAL aqui dentro: monta a normal perturbada
	// (mesma base TBN que o Godot usa) para o Fresnel reagir às ondas
	vec3 perturbed_normal = normalize(TANGENT * nmap.x + BINORMAL * nmap.y + NORMAL * nmap.z);

	// --- Profundidade VERTICAL real + Refração ---
	vec3 shore_bg = depth_to_world(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	float shore_depth = max(world_pos.y - shore_bg.y, 0.0);

	// clamp: evita amostrar fora da tela (faixas/manchas nas bordas)
	vec2 refr_uv = clamp(SCREEN_UV + nmap.xy * refraction_strength * clamp(shore_depth, 0.0, 1.0),
			vec2(0.001), vec2(0.999));
	vec3 refr_bg = depth_to_world(refr_uv, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	if (refr_bg.y > world_pos.y) { // amostrou algo acima da água: descarta
		refr_uv = SCREEN_UV;
		refr_bg = shore_bg;
	}
	float water_depth = max(world_pos.y - refr_bg.y, 0.0);
	float shore = abs(UV.x * 2.0 - 1.0);

	float depth_fade = max(1.0 - exp(-water_depth / depth_distance),
		(1.0 - smoothstep(0.22, 0.90, shore)) * 0.86);
	vec3 water_col = mix(shallow_color.rgb, deep_color.rgb, depth_fade);
	vec3 bottom = texture(screen_tex, refr_uv).rgb;
	float see_through = (1.0 - depth_fade) * clarity;

	// --- Fresnel ---
	float fresnel = pow(1.0 - clamp(dot(perturbed_normal, VIEW), 0.0, 1.0), 3.5);

	// --- Espuma nas margens ---
	vec2 q = flow_space(p);
	float n = fbm2(q * 2.2 - vec2(t * flow_speed, 0.0)) + 0.5;
	float bank_distance = (1.0 - shore) * river_half_width;
	float d = max(shore_depth, bank_distance) / max(foam_width, 0.001);
	float edge_foam = (1.0 - smoothstep(0.10, 0.80, d - n * 0.25)) * smoothstep(0.20, 0.60, n);

	float wave = fract(t * 0.3 + n * 0.25);
	float line = 1.0 - smoothstep(0.0, 0.07, abs(d - 0.7 - wave * 1.2));
	line *= (1.0 - wave) * (1.0 - smoothstep(1.4, 2.0, d)) * foam_lines;

	// --- Faixas de espuma na correnteza ---
	float s = fbm2(vec2(q.x * 0.35 - t * flow_speed * 0.9, q.y * 1.8)) + 0.5;
	float streak = smoothstep(0.68, 0.76, s) * foam_streaks * (1.0 - smoothstep(0.84, 1.0, shore));

	float foam = clamp(max(max(edge_foam, line), streak), 0.0, 1.0);

	// --- Composição ---
	vec3 col = water_col * (1.0 - 0.35 * see_through);
	col = mix(col, sky_tint.rgb, fresnel * 0.45);
	ALBEDO = mix(col, foam_color.rgb, foam);
	EMISSION = bottom * shallow_color.rgb * see_through * 0.18 * (1.0 - foam) * (1.0 - fresnel);
	ROUGHNESS = mix(roughness_value, 0.9, foam);
	SPECULAR = specular_value * (1.0 - foam);
	METALLIC = 0.0;
	ALPHA = (0.91 + 0.09 * clamp(shore_depth / edge_fade, 0.0, 1.0))
		* (1.0 - smoothstep(0.96, 1.0, shore)); // margem suave sem sumir no centro
}
