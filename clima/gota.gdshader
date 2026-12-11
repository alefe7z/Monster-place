shader_type spatial;
// Traço de uma gota de chuva: um quad fino alinhado à queda e virado para a câmera.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;

uniform vec4 cor : source_color = vec4(0.78, 0.82, 0.88, 0.32);
uniform float largura = 0.022;
uniform float comprimento = 0.95;

varying float alfa_dist;

void vertex() {
	vec3 centro = MODEL_MATRIX[3].xyz;
	vec3 eixo = normalize(MODEL_MATRIX[1].xyz);
	vec3 camera = INV_VIEW_MATRIX[3].xyz;
	vec3 para_camera = camera - centro;
	float dist = length(para_camera);
	vec3 lado = normalize(cross(eixo, para_camera));
	// Longe, o traço engrossa um pouco para não sumir entre pixels; perto, some (evita borrões na lente).
	float larg = largura * (1.0 + dist * 0.07);
	float compr = comprimento * mix(0.8, 1.25, INSTANCE_CUSTOM.x);
	vec3 p = centro + lado * VERTEX.x * larg + eixo * VERTEX.y * compr;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	alfa_dist = smoothstep(0.6, 2.2, dist) * (1.0 - smoothstep(16.0, 26.0, dist));
}

void fragment() {
	float lateral = 1.0 - abs(UV.x * 2.0 - 1.0);
	float ao_longo = sin(UV.y * 3.14159);
	ALBEDO = cor.rgb;
	ALPHA = cor.a * lateral * ao_longo * alfa_dist;
}
