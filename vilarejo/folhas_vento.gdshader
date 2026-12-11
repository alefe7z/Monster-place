shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

// Força geral do vento: Configurações do Projeto > Globais do Shader > vento_forca
global uniform float vento_forca;
uniform vec4 cor_base : source_color = vec4(1.0);
uniform float forca_vento : hint_range(0.0, 0.08) = 0.025;
uniform float detalhe_folhas : hint_range(0.0, 0.03) = 0.008;

void vertex() {
    vec3 origem = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
    float altura = clamp(VERTEX.y, 0.0, 1.0);
    float topo = altura * altura * (3.0 - 2.0 * altura);
    float rajada = (0.70 + 0.30 * sin(TIME * 0.66 + origem.x * 0.11 + origem.z * 0.07)) * vento_forca;
    float fase = TIME * 1.35 + origem.x * 0.17 + origem.z * 0.13;
    VERTEX.x += sin(fase + altura * 1.4) * topo * forca_vento * rajada;
    VERTEX.z += cos(fase * 0.84 + altura * 1.2) * topo * forca_vento * 0.58 * rajada;
    float folhas = smoothstep(0.35, 0.85, altura);
    VERTEX.x += sin(TIME * 3.2 + origem.x * 0.4 + VERTEX.x * 11.0) * detalhe_folhas * folhas * vento_forca;
}

void fragment() {
    ALBEDO = cor_base.rgb * COLOR.rgb;
    ALPHA = cor_base.a * COLOR.a;
    ALPHA_SCISSOR_THRESHOLD = 0.38;
    ROUGHNESS = 0.94;
    SPECULAR = 0.10;
}
