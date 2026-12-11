// Corpo do shader de plantas com vento. Incluído por vento_plantas.gdshader (opaco)
// e vento_plantas_recorte.gdshader (folhagem recortada por textura).
#include "res://vegetacao/vento.gdshaderinc"

uniform vec4 cor_base : source_color = vec4(1.0);
uniform sampler2D textura : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool usar_textura = false;
uniform bool usar_cor_vertice = false;
uniform vec2 escala_uv = vec2(1.0);
uniform float rugosidade : hint_range(0.0, 1.0) = 0.9;
uniform float corte_alpha : hint_range(0.0, 1.0) = 0.5;

// Altura do chão (gerada a partir do Terrain3D) para saber quanto cada ponto está acima do solo.
uniform sampler2D altura_chao : filter_linear, repeat_disable;
uniform vec2 chao_origem = vec2(-128.0, -128.0);
uniform float chao_tamanho = 256.0;

// altura_planta: a partir desta altura acima do chão a planta balança com força total.
uniform float altura_planta = 3.0;
uniform float amplitude = 0.10;
uniform float detalhe = 0.03;

void vertex() {
	vec3 mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv_chao = (mundo.xz - chao_origem) / chao_tamanho;
	float chao = texture(altura_chao, uv_chao).r;
	float h = clamp((mundo.y - chao) / altura_planta, 0.0, 1.0);
	float peso = h * h * (3.0 - 2.0 * h);
	vec3 d = deslocamento_vento(mundo, peso, amplitude, detalhe, TIME);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * d;
	UV = UV * escala_uv;
}

void fragment() {
	vec4 cor = cor_base;
	if (usar_textura) {
		cor *= texture(textura, UV);
	}
	if (usar_cor_vertice) {
		cor *= COLOR;
	}
	ALBEDO = cor.rgb;
	ROUGHNESS = rugosidade;
#ifdef RECORTE
	ALPHA = cor.a;
	ALPHA_SCISSOR_THRESHOLD = corte_alpha;
#endif
}
