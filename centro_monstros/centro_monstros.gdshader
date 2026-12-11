shader_type spatial;
// Material do Centro dos Monstros: textura do modelo, vidros que acendem à noite
// e faces dos dois lados (o modelo original tem partes com a normal invertida).
render_mode cull_disabled;

uniform sampler2D textura : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D brilho : source_color, filter_linear, repeat_enable;
uniform vec3 tom : source_color = vec3(0.93, 0.92, 0.92);
uniform float rugosidade = 0.72;
uniform float energia_brilho = 0.0;
// Vidros abaixo desta altura (unidades do modelo) ficam do lado de dentro e brilham menos.
uniform float altura_faixa_externa = 0.47;
uniform float brilho_interno = 0.3;

varying float externo;

void vertex() {
	externo = step(altura_faixa_externa, VERTEX.y);
}

void fragment() {
	ALBEDO = texture(textura, UV).rgb * tom;
	ROUGHNESS = rugosidade;
	EMISSION = texture(brilho, UV).rgb * energia_brilho * mix(brilho_interno, 1.0, externo);
}
