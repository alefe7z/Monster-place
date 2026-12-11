shader_type spatial;
// Materiais das casas do vilarejo: reboco, telha de barro, pedra, tijolo e madeira.
// Tudo é procedural (sem imagens), então funciona em qualquer tamanho de parede.
// A cor base vem de "cor"; o shader só acrescenta textura, sujeira e desgaste.

// 0 reboco, 1 telha, 2 pedra, 3 tijolo, 4 madeira
uniform int tipo = 0;
uniform vec3 cor : source_color = vec3(0.9, 0.8, 0.6);
// Altura do chão da casa (em metros, no mundo): a sujeira sobe a partir dele.
uniform float chao_y = 0.0;
uniform float escala = 1.0;
uniform float desgaste : hint_range(0.0, 1.0) = 0.6;
// Chuva molha (escurece) as casas.
global uniform float chuva_forca;

varying vec3 pos_mundo;
varying vec3 normal_mundo;
varying vec3 pos_local;
varying vec3 normal_local;
varying float sentido;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float ruido(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x),
				   mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
			   mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
				   mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * ruido(p);
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

// Coordenadas planas da face (horizontal, vertical) a partir da normal dominante.
vec2 plano(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y > a.x && a.y > a.z) return p.xz;
	if (a.x > a.z) return vec2(p.z, p.y);
	return vec2(p.x, p.y);
}

// Aparelho de blocos (tijolo/pedra): devolve id do bloco e distância à junta.
vec3 blocos(vec2 uv, vec2 tam, float irregular) {
	float linha = floor(uv.y / tam.y);
	uv.x += mod(linha, 2.0) * 0.5 * tam.x + hash2(vec2(linha, 3.0)) * irregular * tam.x;
	vec2 celula = vec2(floor(uv.x / tam.x), linha);
	vec2 f = fract(uv / tam) * tam;
	float junta = min(min(f.x, tam.x - f.x), min(f.y, tam.y - f.y));
	return vec3(celula, junta);
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pos_local = VERTEX;
	normal_local = NORMAL;
	// +1 quando o eixo X local sobe a água do telhado, -1 quando desce.
	sentido = MODEL_MATRIX[0].y >= 0.0 ? 1.0 : -1.0;
}

void fragment() {
	vec3 c = cor;
	float rug = 0.9;
	vec3 p = pos_mundo * escala;
	vec3 n = normal_mundo;
	float relevo = 0.0; // sombreamento extra (junta, borda de telha)

	if (tipo == 0) {
		// Reboco pintado: manchas grandes, grão fino e pintura gasta.
		float manchas = fbm(p * 0.9);
		float grao = ruido(p * 38.0);
		c *= 0.86 + 0.24 * manchas + 0.09 * (grao - 0.5);
		// Escorridos de chuva verticais, mais fortes no alto da parede.
		float escorrido = ruido(vec3(plano(p, n).x * 7.0, p.y * 0.35, 0.0));
		c *= 1.0 - desgaste * 0.16 * smoothstep(0.5, 0.85, escorrido);
		rug = 0.93;
	} else if (tipo == 1) {
		// Telhas de barro em fileiras sobrepostas (coordenadas do próprio telhado:
		// x desce a água do telhado, z corre ao longo da casa).
		vec2 uv = vec2(pos_local.z, pos_local.x * sentido) * escala;
		float altura_fileira = 0.24;
		float largura = 0.21;
		float linha = floor(uv.y / altura_fileira);
		float u = uv.x / largura + mod(linha, 2.0) * 0.5;
		float coluna = floor(u);
		float fu = fract(u);
		float fv = fract(uv.y / altura_fileira);
		// Telha curva: clara no meio, escura nas bordas (canal e capa).
		float curva = sin(fu * 3.14159);
		// A borda de baixo de cada telha fica clara; logo abaixo dela, a sombra
		// que ela faz na fileira de baixo (topo da fileira anterior).
		float sombra = 1.0 - smoothstep(0.70, 1.0, fv);
		float id = hash2(vec2(coluna, linha));
		c *= 0.80 + 0.30 * id;
		c = mix(c, c * vec3(1.08, 0.92, 0.82), step(0.86, hash2(vec2(linha, coluna) + 7.0)) * 0.6);
		c *= mix(0.55, 1.0, sombra) * (0.72 + 0.34 * curva);
		// Musgo e sujeira na parte baixa das telhas.
		float musgo = smoothstep(0.55, 0.8, fbm(pos_mundo * 1.7)) * desgaste * (1.0 - fv);
		c = mix(c, vec3(0.30, 0.34, 0.18), musgo * 0.45);
		c *= 0.94 + 0.1 * ruido(pos_mundo * 30.0);
		rug = 0.78;
		relevo = (curva - 0.5) * 0.6 + (sombra - 1.0) * 0.8;
	} else if (tipo == 2 || tipo == 3) {
		// Pedra (fundação) ou tijolo (chaminé).
		bool pedra = tipo == 2;
		vec2 tam = pedra ? vec2(0.42, 0.17) : vec2(0.21, 0.075);
		vec3 b = blocos(plano(p, n), tam, pedra ? 0.35 : 0.0);
		float id = hash2(b.xy);
		float espessura = pedra ? 0.018 : 0.010;
		float junta = smoothstep(espessura * 0.6, espessura, b.z);
		vec3 bloco = c * (0.78 + 0.36 * id);
		if (pedra) {
			bloco *= 0.85 + 0.3 * fbm(p * 9.0);
		} else {
			bloco = mix(bloco, bloco * vec3(0.75, 0.6, 0.55), step(0.8, id) * 0.6);
			bloco *= 0.9 + 0.12 * ruido(p * 40.0);
		}
		vec3 argamassa = vec3(0.70, 0.67, 0.60) * (0.9 + 0.1 * ruido(p * 60.0));
		c = mix(argamassa * 0.85, bloco, junta);
		rug = 0.95;
		relevo = (junta - 1.0) * 0.9;
	} else {
		// Madeira: tábuas verticais com veios.
		vec2 uv = plano(p, n);
		float tabua = floor(uv.x / 0.14);
		float ft = fract(uv.x / 0.14);
		float id = hash2(vec2(tabua, 1.0));
		float veio = ruido(vec3(uv.x * 40.0, uv.y * 2.5, tabua));
		veio = 0.5 + 0.5 * sin(veio * 18.0 + uv.x * 60.0);
		c *= (0.82 + 0.25 * id) * (0.9 + 0.12 * veio);
		float fresta = smoothstep(0.0, 0.06, ft) * smoothstep(1.0, 0.94, ft);
		c *= mix(0.6, 1.0, fresta);
		rug = 0.8;
		relevo = (fresta - 1.0) * 0.7;
	}

	// Sujeira de respingo de chuva perto do chão.
	float acima = pos_mundo.y - chao_y;
	float sujeira = (1.0 - smoothstep(0.1, 1.0, acima)) * desgaste;
	sujeira *= 0.6 + 0.4 * ruido(pos_mundo * 4.0);
	c = mix(c, c * vec3(0.58, 0.50, 0.40), sujeira * 0.85);

	// Paredes molhadas na chuva: mais escuras e um pouco brilhantes.
	float molhado = clamp(chuva_forca, 0.0, 1.0) * (abs(n.y) > 0.5 ? 1.0 : 0.65);
	c *= 1.0 - 0.28 * molhado;
	rug = mix(rug, 0.35, molhado * 0.8);

	// Relevo falso: inclina a normal conforme juntas e curvas.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	float r = relevo * 0.35;
	vec3 grad = vec3(dFdx(r), dFdy(r), 0.0);
	NORMAL = normalize(NORMAL - (grad.x * normalize(dx) + grad.y * normalize(dy)) * 4.0);

	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = rug;
	SPECULAR = 0.35;
	AO = mix(1.0, 0.55, clamp(-relevo, 0.0, 1.0));
	AO_LIGHT_AFFECT = 0.4;
}
