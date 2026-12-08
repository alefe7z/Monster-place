shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_lambert;

// Rio estilo anime: centro profundo, rasos turquesa nas margens,
// espuma só junto às bordas e reflexos alongados no sentido da corrente.
uniform vec4 fundo : source_color = vec4(0.02, 0.10, 0.30, 1.0);
uniform vec4 meio : source_color = vec4(0.04, 0.24, 0.52, 1.0);
uniform vec4 raso : source_color = vec4(0.30, 0.66, 0.70, 1.0);
uniform vec4 margem_umida : source_color = vec4(0.36, 0.42, 0.30, 1.0);
uniform vec4 espuma_clara : source_color = vec4(0.86, 0.95, 0.96, 1.0);
uniform float velocidade = 0.9;
// Textura fotográfica da água (ocean-wave): usada só como detalhe de luz e
// sombra sobre a paleta anime, em duas camadas que correm em velocidades diferentes.
uniform sampler2D textura_agua : source_color, repeat_enable, filter_linear_mipmap;
uniform float escala_textura = 0.35;
uniform float forca_textura : hint_range(0.0, 2.0) = 1.1;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float margem = abs(UV.x * 2.0 - 1.0);          // 0 no centro, 1 na borda
	float t = TIME * velocidade;
	vec2 p = vec2(UV.x * 6.0, UV.y * 14.0 - t);

	// Borda irregular para não parecer fita recortada.
	float borda = 0.90 + (ruido(vec2(UV.y * 9.0, UV.x > 0.5 ? 3.0 : 7.0)) - 0.5) * 0.10;

	vec3 cor = mix(fundo.rgb, meio.rgb, smoothstep(0.0, 0.55, margem));
	cor = mix(cor, raso.rgb, smoothstep(0.55, borda - 0.04, margem));
	cor = mix(cor, margem_umida.rgb, smoothstep(borda, 1.0, margem));

	vec2 uv_t = vec2(UV.x * 0.6, UV.y * escala_textura);
	float a = dot(texture(textura_agua, uv_t + vec2(0.0, -t * 0.08)).rgb, vec3(0.333));
	float b = dot(texture(textura_agua, uv_t * 1.7 + vec2(0.37, -t * 0.13)).rgb, vec3(0.333));
	float detalhe = (a * 0.6 + b * 0.4) / 0.32;           // média da textura ~0.32
	cor *= mix(1.0, detalhe, forca_textura * (1.0 - smoothstep(0.85, 1.0, margem)));

	// Reflexos alongados da corrente (finos, esparsos).
	float r = ruido(p * vec2(1.0, 0.35)) * 0.6 + ruido(p * vec2(2.3, 0.8) + 4.0) * 0.4;
	float brilho = smoothstep(0.70, 0.80, r) * (1.0 - smoothstep(0.6, 0.85, margem));
	cor = mix(cor, mix(raso.rgb, espuma_clara.rgb, 0.6), brilho * 0.45);

	// Espuma acompanhando a margem.
	float e = ruido(vec2(UV.y * 30.0 - t * 2.0, UV.x * 8.0));
	float espuma = (1.0 - smoothstep(0.0, 0.035, abs(margem - (borda - 0.03)))) * smoothstep(0.35, 0.65, e);
	cor = mix(cor, espuma_clara.rgb, espuma * 0.8);

	// Fresnel leve: água mais clara olhando rasante.
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	cor = mix(cor, vec3(0.62, 0.80, 0.95), fres * 0.35 * (1.0 - margem));

	ALBEDO = cor;
	ROUGHNESS = 0.12;
	SPECULAR = 0.55;
}
