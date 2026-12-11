shader_type particles;
// Gotas de chuva em volta da câmera. Cada gota cai com o vento e some quando
// encontra o chão, a água ou um telhado.
#include "res://clima/chuva_comum.gdshaderinc"

uniform float raio = 19.0;
uniform float altura_baixo = -3.0;
uniform float altura_cima = 17.0;
uniform float velocidade = 10.0;
uniform vec2 vento = vec2(0.0);

void start() {
	uint s = NUMBER * 747796405u + RANDOM_SEED * 2891336453u + INDEX * 277803737u;
	float r1 = hash_u(s);
	float r2 = hash_u(s + 1u);
	float r3 = hash_u(s + 2u);
	float r4 = hash_u(s + 3u);
	if (RESTART_POSITION) {
		vec3 base = EMISSION_TRANSFORM[3].xyz;
		vec3 pos = base + vec3((r1 * 2.0 - 1.0) * raio, mix(altura_baixo, altura_cima, r3), (r2 * 2.0 - 1.0) * raio);
		// Desloca contra o vento para a região sob a câmera continuar coberta.
		pos.xz -= vento * ((pos.y - base.y) / velocidade);
		TRANSFORM = mat4(1.0);
		TRANSFORM[3].xyz = pos;
	}
	if (RESTART_VELOCITY) {
		VELOCITY = vec3(vento.x, -velocidade * (0.85 + 0.3 * r4), vento.y);
	}
	// Eixo Y da partícula aponta na direção da queda (usado pelo traço da gota).
	vec3 eixo = normalize(VELOCITY);
	vec3 lado = normalize(cross(eixo, vec3(0.0, 0.0, 1.0)));
	TRANSFORM[0].xyz = lado;
	TRANSFORM[1].xyz = eixo;
	TRANSFORM[2].xyz = cross(lado, eixo);
	CUSTOM.x = r4;
	vec3 p = TRANSFORM[3].xyz;
	float na_agua;
	if (p.y < superficie(p.xz, na_agua) || p.y < telhado(p.xz)) {
		ACTIVE = false;
	}
}

void process() {
	vec3 p = TRANSFORM[3].xyz;
	float na_agua;
	if (p.y < superficie(p.xz, na_agua) || p.y < telhado(p.xz)) {
		ACTIVE = false;
	}
}
