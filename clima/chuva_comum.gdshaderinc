// Funções compartilhadas pelas partículas da chuva: altura do chão, nível da água
// do ribeirão e telhados (para a chuva não atravessar casas nem cair dentro delas).
uniform sampler2D altura_chao : filter_linear, repeat_disable;
uniform vec2 chao_origem = vec2(-128.0, -128.0);
uniform float chao_tamanho = 256.0;
uniform int num_telhados = 0;
// x, z do centro e meia largura / meia profundidade do telhado
uniform vec4 telhados[32];
// altura do beiral e altura extra até a cumeeira (telhado de duas águas ao longo de X)
uniform vec2 topos[32];

float hash_u(uint n) {
	n = (n << 13u) ^ n;
	n = n * (n * n * 15731u + 789221u) + 1376312589u;
	return float(n & 0x7fffffffu) / float(0x7fffffff);
}

float chao(vec2 p) {
	return texture(altura_chao, (p - chao_origem) / chao_tamanho).r;
}

float rio_x(float z) {
	float d = z - 11.25;
	return 17.4 + 2.6 * sin(d * 0.092) + 1.25 * sin(d * 0.164);
}

float nivel_agua(float z) {
	return -0.45 - (1.0 - smoothstep(-42.0, 2.0, z)) * 4.75;
}

// Superfície onde a gota termina: chão, ou a água quando está sobre o ribeirão.
float superficie(vec2 p, out float na_agua) {
	float y = chao(p);
	na_agua = 0.0;
	if (abs(p.x - rio_x(p.y)) < 2.9 && abs(p.y) < 69.0) {
		float a = nivel_agua(p.y);
		if (a > y) {
			y = a;
			na_agua = 1.0;
		}
	}
	return y;
}

// Altura do telhado sobre o ponto, ou -1000 se não houver telhado.
float telhado(vec2 p) {
	for (int i = 0; i < num_telhados; i++) {
		vec4 t = telhados[i];
		vec2 d = abs(p - t.xy);
		if (d.x < t.z && d.y < t.w) {
			return topos[i].x + topos[i].y * (1.0 - d.x / t.z);
		}
	}
	return -1000.0;
}
