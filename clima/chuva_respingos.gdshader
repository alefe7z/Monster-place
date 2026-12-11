shader_type particles;
// Respingos no chão e na água, em volta da câmera.
#include "res://clima/chuva_comum.gdshaderinc"

uniform float raio = 14.0;

void start() {
	uint s = NUMBER * 1103515245u + RANDOM_SEED * 2654435761u + INDEX * 362437u;
	float ang = hash_u(s) * 6.2831853;
	float dist = sqrt(hash_u(s + 1u)) * raio;
	vec3 base = EMISSION_TRANSFORM[3].xyz;
	vec2 xz = base.xz + vec2(cos(ang), sin(ang)) * dist;
	float na_agua;
	float y = superficie(xz, na_agua);
	float t = telhado(xz);
	if (t > y) {
		y = t;  // respinga no telhado
	}
	TRANSFORM = mat4(1.0);
	float escala = mix(0.7, 1.3, hash_u(s + 2u));
	TRANSFORM[0].x = escala;
	TRANSFORM[1].y = escala;
	TRANSFORM[2].z = escala;
	TRANSFORM[3].xyz = vec3(xz.x, y + 0.01, xz.y);
	VELOCITY = vec3(0.0);
	CUSTOM = vec4(hash_u(s + 3u), 0.0, na_agua, 0.0);
	// Longe demais da câmera na vertical (ex.: vista aérea): não aparece.
	if (abs(y - base.y) > 9.0) {
		ACTIVE = false;
	}
}

void process() {
	CUSTOM.y = clamp(CUSTOM.y + DELTA / max(LIFETIME, 0.01), 0.0, 1.0);
}
