// Vento compartilhado por todas as plantas do Vale do Sol.
// A força geral fica em Configurações do Projeto > Globais do Shader > vento_forca (1 = normal, 0 = sem vento).
global uniform float vento_forca;
global uniform float vento_inclinacao;
global uniform vec2 vento_direcao;

// Mesmo ritmo do vento de folhas_vento.gdshader, para tudo balançar junto.
// p: posição no mundo usada como fase; peso: 0 na base da planta, 1 no topo.
vec3 deslocamento_vento(vec3 p, float peso, float amplitude, float detalhe, float tempo) {
	float rajada = 0.70 + 0.30 * sin(tempo * 0.66 + p.x * 0.11 + p.z * 0.07);
	float fase = tempo * 1.35 + p.x * 0.17 + p.z * 0.13;
	vec3 d = vec3(0.0);
	d.x = sin(fase + peso * 1.4) * amplitude * rajada * peso;
	d.z = cos(fase * 0.84 + peso * 1.2) * amplitude * 0.58 * rajada * peso;
	float folhas = smoothstep(0.35, 0.85, peso);
	d.x += sin(tempo * 3.2 + p.x * 0.4 + p.y * 3.0) * detalhe * folhas;
	d.z += cos(tempo * 2.7 + p.z * 0.5 + p.y * 2.0) * detalhe * 0.6 * folhas;
	// Tempestade: a planta deita no sentido do vento, em ondas de rajada.
	float onda = 0.65 + 0.35 * sin(tempo * 1.3 - dot(p.xz, vento_direcao) * 0.12);
	vec3 inclina = vec3(vento_direcao.x, -0.2, vento_direcao.y) * vento_inclinacao * onda * amplitude * 4.0 * peso * peso;
	return d * vento_forca + inclina;
}
