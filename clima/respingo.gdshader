shader_type spatial;
// Respingo: coroa de gotículas que sobe e cai em ~0,3 s; na água, um anel que abre.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 cor : source_color = vec4(0.85, 0.88, 0.94, 0.55);

varying float idade;
varying float agua;

void vertex() {
	idade = INSTANCE_CUSTOM.y;
	agua = INSTANCE_CUSTOM.z;
	// Billboard só no eixo vertical (fica em pé, virado para a câmera).
	vec3 para_cam = INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;
	vec3 frente = normalize(vec3(para_cam.x, 0.0, para_cam.z));
	vec3 lado = normalize(cross(vec3(0.0, 1.0, 0.0), frente));
	float escala = length(MODEL_MATRIX[0].xyz);
	vec3 p = MODEL_MATRIX[3].xyz + (lado * VERTEX.x + vec3(0.0, VERTEX.y + 0.5, 0.0) * mix(1.0, 0.35, agua)) * escala;
	if (agua > 0.5) {
		// Na água o quad deita e vira um anel.
		p = MODEL_MATRIX[3].xyz + vec3(VERTEX.x, 0.0, VERTEX.y) * escala * 1.6;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;   // x: -1..1, y: -1 (topo) .. 1 (base)
	float a = 0.0;
	if (agua > 0.5) {
		float r = length(q);
		float raio_anel = idade * 0.9;
		a = smoothstep(0.08, 0.0, abs(r - raio_anel)) * (1.0 - idade);
	} else {
		float t = idade;
		// Seis gotículas em parábola saindo do ponto de impacto.
		for (int i = 0; i < 6; i++) {
			float fi = float(i);
			float dir = (fi / 5.0) * 2.0 - 1.0;
			float sobe = 1.4 - abs(dir) * 0.6;
			vec2 c = vec2(dir * t * 0.85, 1.0 - (sobe * t - 2.2 * t * t) * 1.6);
			float tam = mix(0.085, 0.04, t);
			a += smoothstep(tam, tam * 0.3, length((q - c) * vec2(1.0, 0.8)));
		}
		// Pequena coroa na base no primeiro instante.
		a += smoothstep(0.12, 0.0, abs(q.y - 0.95)) * smoothstep(0.5 * t + 0.1, 0.0, abs(q.x)) * (1.0 - smoothstep(0.0, 0.35, t));
		a *= 1.0 - smoothstep(0.6, 1.0, t);
	}
	ALBEDO = cor.rgb;
	ALPHA = clamp(a, 0.0, 1.0) * cor.a;
}
