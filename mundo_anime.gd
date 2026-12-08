@tool
extends Node3D

@export_group("Ações")
@export var reconstruir_tudo: bool = false:
	set(value):
		if value and is_inside_tree():
			_construir_mundo.call_deferred()
		reconstruir_tudo = false

@export_group("Aplicar Materiais Automaticamente (Opcional)")
@export var terreno_terrain3d: Node3D
@export var malha_terreno: MeshInstance3D
@export var malhas_vegetacao: Array[MeshInstance3D] = []

@export_group("Texturas Customizadas (Opcional - deixe vazio para procedural)")
@export var tex_grama_custom: Texture2D
@export var tex_terra_custom: Texture2D
@export var tex_barranco_custom: Texture2D
@export var tex_folha_custom: Texture2D

# Materiais gerados (podem ser acessados via código por outros scripts)
var material_terreno: ShaderMaterial
var material_vegetacao: ShaderMaterial

# ==============================================================================
# 1. SHADER DO CÉU ANIME
# ==============================================================================
const SKY_SHADER_CODE := """
shader_type sky;

uniform vec3 cor_zenite : source_color = vec3(0.05, 0.25, 0.75);
uniform vec3 cor_meio : source_color = vec3(0.20, 0.60, 0.95);
uniform vec3 cor_horizonte : source_color = vec3(0.42, 0.73, 0.94);
uniform vec3 cor_chao : source_color = vec3(0.15, 0.25, 0.40);

uniform vec3 cor_sol : source_color = vec3(1.0, 0.95, 0.8);
uniform float tamanho_sol : hint_range(0.001, 0.2) = 0.04;
uniform float brilho_sol : hint_range(0.1, 10.0) = 3.0;

uniform sampler2D textura_ruido : repeat_enable;
uniform vec3 cor_nuvem_luz : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cor_nuvem_sombra : source_color = vec3(0.45, 0.60, 0.85);
uniform float cobertura_nuvens : hint_range(0.0, 1.0) = 0.38;
uniform float suavidade_nuvens : hint_range(0.01, 0.5) = 0.15;
uniform float velocidade_nuvens : hint_range(0.0, 0.1) = 0.01;
uniform float escala_nuvens : hint_range(0.1, 5.0) = 1.2;

void sky() {
	vec3 dir = normalize(EYEDIR);
	float altura = clamp((dir.y + 0.17) / 1.17, 0.0, 1.0);
	
	vec3 ceu = mix(cor_horizonte, cor_meio, smoothstep(0.0, 0.25, altura));
	ceu = mix(ceu, cor_zenite, smoothstep(0.25, 0.9, altura));
	ceu = mix(cor_chao, ceu, smoothstep(-0.42, -0.13, dir.y));
	
	float sol_dot = LIGHT0_ENABLED ? max(dot(dir, LIGHT0_DIRECTION), 0.0) : 0.0;
	float disco_sol = smoothstep(1.0 - tamanho_sol * 0.05, 1.0 - tamanho_sol * 0.04, sol_dot);
	float halo_sol = pow(sol_dot, 16.0) * 0.5 + pow(sol_dot, 128.0) * 1.5;
	ceu += cor_sol * (disco_sol * brilho_sol + halo_sol);
	
	if (dir.y > -0.20) {
		float altitude_nuvem = dir.y + 0.20;
		vec2 uv_nuvem = dir.xz / (altitude_nuvem + 0.19) * escala_nuvens;
		vec2 movimento = vec2(TIME * velocidade_nuvens, TIME * velocidade_nuvens * 0.3);
		
		float r1 = texture(textura_ruido, uv_nuvem * 0.2 + movimento).r;
		float r2 = texture(textura_ruido, uv_nuvem * 0.5 - movimento * 0.7).r;
		float forma = r1 * 0.65 + r2 * 0.35;
		
		float mascara = smoothstep(cobertura_nuvens, cobertura_nuvens + suavidade_nuvens, forma);
		float sombra_fator = smoothstep(cobertura_nuvens, cobertura_nuvens + 0.35, forma);
		vec3 cor_final_nuvem = mix(cor_nuvem_sombra, cor_nuvem_luz, sombra_fator);
		
		float borda_sol = pow(sol_dot, 6.0) * (1.0 - mascara * 0.5);
		cor_final_nuvem += cor_sol * borda_sol * 0.8;
		
		float fade_horizonte = smoothstep(0.0, 0.09, altitude_nuvem);
		ceu = mix(ceu, cor_final_nuvem, mascara * fade_horizonte);
	}
	COLOR = ceu;
}
"""

# ==============================================================================
# 2. SHADER DO TERRENO (GRAMA, TERRA E BARRANCO AUTOMÁTICO)
# ==============================================================================
const TERRAIN_SHADER_CODE := """
shader_type spatial;

uniform sampler2D tex_grama : source_color, repeat_enable;
uniform sampler2D tex_terra : source_color, repeat_enable;
uniform sampler2D tex_barranco : source_color, repeat_enable;
uniform float escala_uv = 8.0;
uniform float limite_inclinacao : hint_range(0.0, 1.0) = 0.75;

varying vec3 normal_mundo;

void vertex() {
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv_ajustada = UV * escala_uv;
	vec3 grama = texture(tex_grama, uv_ajustada).rgb;
	vec3 terra = texture(tex_terra, uv_ajustada).rgb;
	vec3 barranco = texture(tex_barranco, uv_ajustada).rgb;
	
	float mascara_caminho = smoothstep(0.3, 0.7, clamp(COLOR.r - COLOR.g, 0.0, 1.0));
	vec3 cor_chao = mix(grama, terra, mascara_caminho);
	
	float mascara_barranco = smoothstep(limite_inclinacao - 0.1, limite_inclinacao + 0.1, normalize(normal_mundo).y);
	ALBEDO = mix(barranco, cor_chao, mascara_barranco);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

# ==============================================================================
# 3. SHADER DA VEGETAÇÃO (CEL-SHADING + VENTO)
# ==============================================================================
const FOLIAGE_SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D textura_folha : source_color, filter_linear_mipmap;
uniform bool usar_textura_alpha = false;
uniform vec3 cor_luz : source_color = vec3(0.45, 0.85, 0.25);
uniform vec3 cor_meio : source_color = vec3(0.094, 0.420, 0.133);
uniform vec3 cor_sombra : source_color = vec3(0.031, 0.169, 0.149);
uniform float corte_alpha : hint_range(0.0, 1.0) = 0.5;
uniform bool grama_curta = false;
uniform float forca_vento : hint_range(0.0, 0.5) = 0.08;

void vertex() {
	vec3 raiz = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float onda = sin(TIME * 2.0 + raiz.x * 0.42 + raiz.z * 0.36);
	VERTEX.x += onda * forca_vento * UV.y * UV.y;
}

void fragment() {
	if (usar_textura_alpha) {
		vec4 tex = texture(textura_folha, UV);
		if (tex.a < corte_alpha) {
			discard;
		}
		ALBEDO = tex.rgb;
	} else {
		ALBEDO = grama_curta ? mix(vec3(0.40, 0.59, 0.18), vec3(0.78, 0.92, 0.40), UV.y) : vec3(1.0);
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float luz_final = ndotl * ATTENUATION;
	
	vec3 cor_iluminada = mix(cor_sombra, cor_meio, smoothstep(0.25, 0.45, luz_final));
	cor_iluminada = mix(cor_iluminada, cor_luz, smoothstep(0.60, 0.78, luz_final));
	
	DIFFUSE_LIGHT += ALBEDO * cor_iluminada * LIGHT_COLOR * (grama_curta ? 0.42 : 1.0);
}
"""

func _ready() -> void:
	_construir_mundo()

func _construir_mundo() -> void:
	_configurar_sol()
	_configurar_ceu_e_ambiente()
	_criar_material_terreno()
	_criar_material_vegetacao()
	_aplicar_nas_malhas()
	_aplicar_vento_arvores()

# --- SOL ---
func _configurar_sol() -> void:
	var sol := get_node_or_null("SolAnime") as DirectionalLight3D
	if not sol:
		sol = DirectionalLight3D.new()
		sol.name = "SolAnime"
		add_child(sol)
		if Engine.is_editor_hint() and get_tree().edited_scene_root:
			sol.owner = get_tree().edited_scene_root
	
	sol.rotation_degrees = Vector3(-39, -32, 0)
	sol.light_color = Color(1.0, 0.96, 0.88)
	sol.light_energy = 0.76
	sol.shadow_enabled = true

# --- CÉU + PÓS-PROCESSAMENTO ---
func _configurar_ceu_e_ambiente() -> void:
	var world_env := get_node_or_null("AmbienteAnime") as WorldEnvironment
	if not world_env:
		world_env = WorldEnvironment.new()
		world_env.name = "AmbienteAnime"
		add_child(world_env)
		if Engine.is_editor_hint() and get_tree().edited_scene_root:
			world_env.owner = get_tree().edited_scene_root
	
	var sky_shader := Shader.new()
	sky_shader.code = SKY_SHADER_CODE
	
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = sky_shader
	sky_mat.set_shader_parameter("textura_ruido", _gerar_ruido_seamless(0.012, 5))
	sky_mat.set_shader_parameter("cor_zenite", Color("#0735B8"))
	sky_mat.set_shader_parameter("cor_meio", Color("#0F6BD6"))
	sky_mat.set_shader_parameter("cor_horizonte", Color("#7AC9F5"))
	sky_mat.set_shader_parameter("cobertura_nuvens", 0.42)
	sky_mat.set_shader_parameter("suavidade_nuvens", 0.12)
	
	var sky := Sky.new()
	sky.sky_material = sky_mat
	
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_energy = 0.65

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.82
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.15
	env.adjustment_saturation = 1.14

	env.glow_enabled = true
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.05

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#9DB6E2")
	env.fog_sky_affect = 0.0
	env.fog_depth_begin = 55.0
	env.fog_depth_end = 315.0

	world_env.environment = env

# --- MATERIAL DO TERRENO ---
func _criar_material_terreno() -> void:
	var shader := Shader.new()
	shader.code = TERRAIN_SHADER_CODE
	
	material_terreno = ShaderMaterial.new()
	material_terreno.shader = shader
	
	var t_grama := tex_grama_custom if tex_grama_custom else _gerar_textura_pintada(Color("#5CC738"), Color("#8BE046"), 0.04)
	var t_terra := tex_terra_custom if tex_terra_custom else _gerar_textura_pintada(Color("#D9B88C"), Color("#9E7449"), 0.03)
	var t_barranco := tex_barranco_custom if tex_barranco_custom else _gerar_textura_pintada(Color("#8C5332"), Color("#5C321C"), 0.06)
	
	material_terreno.set_shader_parameter("tex_grama", t_grama)
	material_terreno.set_shader_parameter("tex_terra", t_terra)
	material_terreno.set_shader_parameter("tex_barranco", t_barranco)

# --- MATERIAL DA VEGETAÇÃO ---
func _criar_material_vegetacao() -> void:
	var shader := Shader.new()
	shader.code = FOLIAGE_SHADER_CODE
	
	material_vegetacao = ShaderMaterial.new()
	material_vegetacao.shader = shader
	
	if tex_folha_custom:
		material_vegetacao.set_shader_parameter("usar_textura_alpha", true)
		material_vegetacao.set_shader_parameter("textura_folha", tex_folha_custom)
	else:
		material_vegetacao.set_shader_parameter("usar_textura_alpha", false)

# --- APLICAR NAS MALHAS ARRASTADAS NO INSPECTOR ---
func _aplicar_nas_malhas() -> void:
	if DisplayServer.get_name() != "headless" and is_instance_valid(terreno_terrain3d) and terreno_terrain3d.is_class("Terrain3D"):
		var assets := terreno_terrain3d.get("assets") as Resource
		var grama := assets.call("get_mesh_asset", 0) as Resource if assets else null
		if grama and grama.get("material_override") == null:
			var material_grama := material_vegetacao.duplicate() as ShaderMaterial
			material_grama.set_shader_parameter("grama_curta", true)
			material_grama.set_shader_parameter("forca_vento", 0.013)
			grama.set("material_override", material_grama)
	if malha_terreno:
		malha_terreno.material_override = material_terreno
	for veg in malhas_vegetacao:
		if is_instance_valid(veg):
			veg.material_override = material_vegetacao


# Mantém as malhas originais e anima troncos e copas das árvores instanciadas.
func _aplicar_vento_arvores() -> void:
	var bosque := get_node_or_null("../Vilarejo/Pomar e árvores do ribeirão")
	if bosque == null:
		return
	var shader := load("res://vilarejo/folhas_vento.gdshader") as Shader
	for arvore in bosque.get_children():
		if not arvore is MultiMeshInstance3D or arvore.multimesh == null:
			continue
		var malha := arvore.multimesh.mesh as ArrayMesh
		if malha == null:
			continue
		for superficie in malha.get_surface_count():
			var anterior := malha.surface_get_material(superficie) as StandardMaterial3D
			if anterior == null:
				continue
			var material := ShaderMaterial.new()
			material.shader = shader
			material.set_shader_parameter("cor_base", anterior.albedo_color)
			material.set_shader_parameter("forca_vento", 0.012 if superficie == 0 else 0.025)
			material.set_shader_parameter("detalhe_folhas", 0.0 if superficie == 0 else 0.008)
			malha.surface_set_material(superficie, material)
		arvore.extra_cull_margin = 0.8

# --- GERADORES DE TEXTURA PROCEDURAL ---
func _gerar_ruido_seamless(frequencia: float, oitavas: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequencia
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = oitavas
	
	var tex := NoiseTexture2D.new()
	tex.seamless = true
	tex.noise = noise
	return tex

func _gerar_textura_pintada(cor_a: Color, cor_b: Color, frequencia: float) -> NoiseTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, cor_a)
	grad.set_color(1, cor_b)
	
	var tex := _gerar_ruido_seamless(frequencia, 4)
	tex.color_ramp = grad
	return tex
