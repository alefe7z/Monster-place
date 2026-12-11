shader_type spatial;
render_mode cull_disabled, unshaded;

uniform sampler2D folha : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Força geral do vento: Configurações do Projeto > Globais do Shader > vento_forca
global uniform float vento_forca;
// Tempestade: o vento deita as plantas na direção dele (0 = sem inclinação).
global uniform float vento_inclinacao;
global uniform vec2 vento_direcao;
uniform float vento = 0.019;
// Tom da luz do ambiente (1 = dia). O ciclo de dia e noite escurece a grama à noite.
uniform vec3 tom_luz : source_color = vec3(1.0);
varying float altura_folha;

void vertex() {
	vec3 centro = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	altura_folha = clamp(VERTEX.y / 0.22, 0.0, 1.0);
	float brisa = sin(TIME * 1.8 + centro.x * 0.56 + centro.z * 0.36) * vento_forca;
	VERTEX.x += brisa * altura_folha * altura_folha * vento;
	VERTEX.z += 0.4 * brisa * altura_folha * altura_folha * vento;
	// Ondas de rajada correm pelo campo no sentido do vento.
	float onda = 0.65 + 0.35 * sin(TIME * 1.7 - dot(centro.xz, vento_direcao) * 0.22);
	vec3 inclina = vec3(vento_direcao.x, -0.35, vento_direcao.y) * vento_inclinacao * onda * 0.13 * altura_folha * altura_folha;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * inclina;
}

void fragment() {
	vec3 textura = texture(folha, UV).rgb;
	vec3 raiz = vec3(0.13, 0.265, 0.044);
	vec3 ponta = vec3(0.38, 0.54, 0.109);
	vec3 cor = mix(raiz, ponta, smoothstep(0.0, 0.93, altura_folha));
	float veios = mix(0.76, 1.18, smoothstep(0.02, 0.68, textura.g));
	ALBEDO = cor * veios * mix(0.87, 1.0, clamp(COLOR.r, 0.0, 1.0)) * tom_luz;
}
