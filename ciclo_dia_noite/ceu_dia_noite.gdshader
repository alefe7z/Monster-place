shader_type sky;

// Céu anime com ciclo de dia e noite.
// Os parâmetros abaixo são atualizados por ciclo_dia_noite.gd a cada frame.

uniform sampler2D textura_ruido : repeat_enable, filter_linear_mipmap;
uniform vec3 dir_sol = vec3(0.0, 1.0, 0.0);
uniform vec3 dir_lua = vec3(0.0, -1.0, 0.0);
uniform float noite : hint_range(0.0, 1.0) = 0.0;
uniform float crepusculo : hint_range(0.0, 1.0) = 0.0;

// Dia (cores originais do MundoAnime)
uniform vec3 dia_zenite : source_color = vec3(0.027, 0.208, 0.722);
uniform vec3 dia_meio : source_color = vec3(0.059, 0.420, 0.839);
uniform vec3 dia_horizonte : source_color = vec3(0.478, 0.788, 0.961);
// Pôr do sol
uniform vec3 tarde_zenite : source_color = vec3(0.16, 0.20, 0.52);
uniform vec3 tarde_meio : source_color = vec3(0.55, 0.42, 0.75);
uniform vec3 tarde_horizonte : source_color = vec3(1.00, 0.58, 0.40);
// Noite
uniform vec3 noite_zenite : source_color = vec3(0.012, 0.024, 0.11);
uniform vec3 noite_meio : source_color = vec3(0.035, 0.075, 0.24);
uniform vec3 noite_horizonte : source_color = vec3(0.11, 0.22, 0.42);

uniform vec3 cor_lua : source_color = vec3(1.0, 0.97, 0.88);
uniform float tamanho_lua : hint_range(0.01, 0.12) = 0.045;
uniform float brilho_estrelas : hint_range(0.0, 4.0) = 1.6;

uniform float cobertura_nuvens : hint_range(0.0, 1.0) = 0.42;
uniform float suavidade_nuvens : hint_range(0.01, 0.5) = 0.12;
uniform float velocidade_nuvens : hint_range(0.0, 0.1) = 0.01;
uniform float escala_nuvens : hint_range(0.1, 5.0) = 1.2;

// Clima: 0 = céu limpo, 1 = tempestade. "relampago" é o clarão momentâneo.
uniform float chuva : hint_range(0.0, 1.0) = 0.0;
uniform float relampago : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dir_relampago = vec3(0.3, 0.5, -0.8);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Uma camada de estrelas em coordenadas estereográficas da abóbada.
float camada_estrelas(vec2 uv, float escala, float densidade, float tempo) {
	vec2 p = uv * escala;
	vec2 celula = floor(p);
	vec2 local = fract(p);
	float total = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = celula + vec2(float(x), float(y));
			float sorte = hash12(c);
			if (sorte > densidade) {
				continue;
			}
			vec2 centro = vec2(float(x), float(y)) + hash22(c);
			float d = length(local - centro);
			float tam = mix(0.035, 0.11, pow(hash12(c + 7.1), 4.0));
			float piscar = 0.55 + 0.45 * sin(tempo * mix(1.2, 3.6, hash12(c + 3.3)) + sorte * 60.0);
			float ponto = smoothstep(tam, 0.0, d);
			// pequenas cruzes de brilho nas estrelas maiores (estilo anime)
			vec2 q = abs(local - centro);
			float cruz = smoothstep(tam * 0.18, 0.0, min(q.x, q.y)) * smoothstep(tam * 3.2, 0.0, max(q.x, q.y));
			cruz *= step(0.82, hash12(c + 11.0));
			total += (ponto + cruz * 0.8) * piscar;
		}
	}
	return total;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float altura = clamp((dir.y + 0.17) / 1.17, 0.0, 1.0);
	float dia = 1.0 - noite;

	// Gradiente base: dia -> pôr do sol -> noite
	vec3 zen = mix(dia_zenite, tarde_zenite, crepusculo);
	vec3 meio = mix(dia_meio, tarde_meio, crepusculo);
	vec3 hor = mix(dia_horizonte, tarde_horizonte, crepusculo);
	zen = mix(zen, noite_zenite, noite);
	meio = mix(meio, noite_meio, noite);
	hor = mix(hor, noite_horizonte, noite);

	// O lado do céu próximo ao sol fica mais quente no crepúsculo.
	float lado_sol = max(dot(normalize(vec3(dir.x, 0.0, dir.z)), normalize(vec3(dir_sol.x, 0.0, dir_sol.z) + vec3(0.0001))), 0.0);
	hor = mix(hor, vec3(1.0, 0.45, 0.30), crepusculo * pow(lado_sol, 3.0) * 0.55);
	meio = mix(meio, vec3(0.95, 0.50, 0.62), crepusculo * pow(lado_sol, 4.0) * 0.35);

	vec3 ceu = mix(hor, meio, smoothstep(0.0, 0.25, altura));
	ceu = mix(ceu, zen, smoothstep(0.25, 0.9, altura));

	// Céu fechado de chuva: cinza-azulado, mais escuro no alto.
	float claridade = 1.0 - noite * 0.85;
	vec3 cinza_ceu = mix(vec3(0.52, 0.56, 0.62), vec3(0.34, 0.37, 0.43), altura) * claridade;
	cinza_ceu = mix(cinza_ceu, cinza_ceu * vec3(1.05, 0.88, 0.80), crepusculo * 0.6);
	ceu = mix(ceu, cinza_ceu, smoothstep(0.0, 0.8, chuva));
	float limpo = 1.0 - smoothstep(0.15, 0.75, chuva);

	// Sol
	float sol_dot = max(dot(dir, dir_sol), 0.0);
	float acima_sol = smoothstep(-0.08, 0.02, dir_sol.y);
	vec3 cor_sol = mix(vec3(1.0, 0.95, 0.8), vec3(1.0, 0.55, 0.28), crepusculo);
	float disco_sol = smoothstep(0.9988, 0.9992, sol_dot);
	float halo_sol = pow(sol_dot, 16.0) * 0.5 + pow(sol_dot, 128.0) * 1.5 + pow(sol_dot, 4.0) * 0.25 * crepusculo;
	ceu += cor_sol * (disco_sol * 3.0 + halo_sol) * acima_sol * limpo;

	// Noite: Via Láctea, estrelas, estrela cadente e lua
	if (noite > 0.001 && dir.y > -0.05) {
		vec2 uv = dir.xz / (dir.y + 1.0);
		float fade = smoothstep(-0.10, 0.10, dir.y) * noite * limpo;

		// Via Láctea: faixa inclinada com poeira colorida
		vec3 eixo = normalize(vec3(0.62, 0.55, -0.36));
		float faixa = exp(-pow(dot(dir, eixo) / 0.20, 2.0));
		float poeira = texture(textura_ruido, uv * 1.7 + 0.3).r * 0.6 + texture(textura_ruido, uv * 4.3).r * 0.4;
		float nucleo = smoothstep(0.35, 0.85, poeira) * faixa;
		vec3 cor_via = mix(vec3(0.30, 0.22, 0.62), vec3(0.45, 0.75, 0.95), poeira);
		ceu += cor_via * nucleo * 0.32 * fade;
		ceu -= vec3(0.02, 0.02, 0.04) * smoothstep(0.55, 0.75, poeira) * faixa * fade; // faixas escuras de poeira

		float estrelas = camada_estrelas(uv, 70.0, 0.22 + faixa * 0.35, TIME);
		estrelas += camada_estrelas(uv + 3.7, 140.0, 0.30 + faixa * 0.45, TIME * 1.3) * 0.6;
		estrelas += camada_estrelas(uv + 9.1, 34.0, 0.10, TIME * 0.7) * 1.3;
		vec3 cor_estrela = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.92, 0.80), hash12(floor(uv * 70.0)));
		ceu += cor_estrela * estrelas * brilho_estrelas * fade;

		// Estrela cadente a cada ~9 segundos, quando cai numa parte visível do céu
		float ciclo = 9.0;
		float n = floor(TIME / ciclo);
		float t = fract(TIME / ciclo) * ciclo;
		if (t < 0.9 && hash12(vec2(n, 4.2)) > 0.35) {
			vec2 inicio = (hash22(vec2(n, 1.7)) - 0.5) * 0.9;
			vec2 rumo = normalize(hash22(vec2(n, 8.3)) - 0.5 + vec2(0.0, -0.4));
			float prog = t / 0.9;
			vec2 cabeca = inicio + rumo * prog * 0.35;
			vec2 rel = uv - cabeca;
			float ao_longo = dot(rel, -rumo);
			float lateral = abs(dot(rel, vec2(-rumo.y, rumo.x)));
			float rastro = smoothstep(0.0015, 0.0, lateral) * smoothstep(0.12, 0.0, ao_longo) * step(0.0, ao_longo);
			rastro *= sin(prog * 3.14159);
			ceu += vec3(0.85, 0.95, 1.0) * rastro * 2.2 * fade;
		}
	}

	// Lua anime: disco grande, manchas suaves e halo duplo
	float lua_dot = dot(dir, dir_lua);
	float acima_lua = smoothstep(-0.06, 0.04, dir_lua.y);
	float raio = tamanho_lua;
	float limite = cos(raio);
	float disco_lua = smoothstep(limite - 0.00012, limite + 0.00006, lua_dot);
	if (disco_lua > 0.0) {
		vec3 lado = normalize(cross(dir_lua, vec3(0.0, 1.0, 0.0)));
		vec3 cima = cross(lado, dir_lua);
		vec2 p = vec2(dot(dir - dir_lua, lado), dot(dir - dir_lua, cima)) / raio;
		float manchas = texture(textura_ruido, p * 0.35 + 0.17).r;
		float sombreado = mix(0.70, 1.0, smoothstep(0.35, 0.65, manchas));
		sombreado *= 1.0 - 0.12 * smoothstep(0.4, 1.0, length(p));
		ceu = mix(ceu, cor_lua * 0.95 * sombreado, disco_lua * acima_lua * limpo);
	}
	float halo_lua = pow(max(lua_dot, 0.0), 900.0) * 0.6 + pow(max(lua_dot, 0.0), 90.0) * 0.22 + pow(max(lua_dot, 0.0), 10.0) * 0.06;
	ceu += vec3(0.55, 0.70, 1.0) * halo_lua * acima_lua * noite * limpo;

	// Nuvens (mesma técnica do céu original), tingidas pela hora do dia
	if (dir.y > -0.20) {
		float altitude_nuvem = dir.y + 0.20;
		vec2 uv_nuvem = dir.xz / (altitude_nuvem + 0.19) * escala_nuvens;
		vec2 movimento = vec2(TIME * velocidade_nuvens, TIME * velocidade_nuvens * 0.3) * (1.0 + chuva * 2.5);
		float r1 = texture(textura_ruido, uv_nuvem * 0.2 + movimento).r;
		float r2 = texture(textura_ruido, uv_nuvem * 0.5 - movimento * 0.7).r;
		float forma = r1 * 0.65 + r2 * 0.35;
		float cobertura = cobertura_nuvens + noite * 0.12 - chuva * 0.62;
		float mascara = smoothstep(cobertura, cobertura + suavidade_nuvens, forma);
		float sombra_fator = smoothstep(cobertura, cobertura + 0.35, forma);

		vec3 luz_n = mix(vec3(1.0, 0.98, 0.95), vec3(1.0, 0.70, 0.58), crepusculo);
		vec3 sombra_n = mix(vec3(0.45, 0.60, 0.85), vec3(0.48, 0.36, 0.62), crepusculo);
		luz_n = mix(luz_n, vec3(0.16, 0.21, 0.40), noite);
		sombra_n = mix(sombra_n, vec3(0.04, 0.06, 0.15), noite);
		// Nuvens de chuva: base escura e carregada, topo cinza.
		vec3 luz_chuva = vec3(0.60, 0.63, 0.68) * claridade;
		vec3 sombra_chuva = vec3(0.22, 0.24, 0.29) * claridade;
		luz_n = mix(luz_n, luz_chuva, smoothstep(0.0, 0.7, chuva));
		sombra_n = mix(sombra_n, sombra_chuva, smoothstep(0.0, 0.7, chuva));
		vec3 cor_nuvem = mix(sombra_n, luz_n, sombra_fator);
		// Relâmpago ilumina as nuvens por dentro, mais forte no lado do clarão.
		float lado_clarao = pow(max(dot(dir, normalize(dir_relampago)), 0.0), 3.0);
		cor_nuvem += vec3(0.75, 0.80, 1.0) * relampago * (0.35 + 1.8 * lado_clarao) * (0.4 + 0.6 * (1.0 - sombra_fator));

		// Bordas prateadas perto da lua e douradas perto do sol
		float borda = 1.0 - sombra_fator;
		cor_nuvem += vec3(0.65, 0.78, 1.0) * pow(max(lua_dot, 0.0), 12.0) * borda * 1.2 * noite * acima_lua * limpo;
		cor_nuvem += cor_sol * pow(sol_dot, 6.0) * (1.0 - mascara * 0.5) * 0.8 * acima_sol * limpo;

		float fade_horizonte = smoothstep(0.0, 0.09, altitude_nuvem);
		// Nuvens ficam translúcidas na frente da lua
		mascara *= 1.0 - 0.6 * smoothstep(cos(tamanho_lua * 2.5), cos(tamanho_lua), lua_dot) * noite;
		ceu = mix(ceu, cor_nuvem, mascara * fade_horizonte);
	}

	ceu += vec3(0.55, 0.60, 0.75) * relampago * 0.25;
	vec3 cor_chao = mix(vec3(0.15, 0.25, 0.40), vec3(0.02, 0.04, 0.10), noite);
	cor_chao = mix(cor_chao, vec3(0.20, 0.22, 0.26) * claridade, chuva);
	ceu = mix(cor_chao, ceu, smoothstep(-0.42, -0.13, dir.y));
	COLOR = ceu;
}
