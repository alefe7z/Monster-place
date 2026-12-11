extends Node3D
## Ciclo de dia e noite do Vale do Sol.
##
## Move o sol e a lua, troca o céu, a luz ambiente, a neblina e o brilho,
## acende janelas, lampiões e postes à noite e solta vagalumes.
## Teclas: N  pula para o dia ou para a noite  ·  T  acelera o tempo.

const Relief = preload("res://tools/relevo.gd")
const CEU_SHADER := preload("res://ciclo_dia_noite/ceu_dia_noite.gdshader")

@export_range(0.0, 24.0, 0.05) var hora: float = 12.0
## Duração de um dia inteiro (24 h do jogo) em segundos reais.
@export var duracao_do_dia: float = 720.0
@export var pausado: bool = false
@export var acelerado: float = 30.0

@export_group("Cena")
@export var mundo_anime: NodePath = ^"../MundoAnime"
@export var vilarejo: NodePath = ^"../Vilarejo"
@export var cenario_blender: NodePath = ^"../CenarioBlender"
@export var relevo: NodePath = ^"../Relevo"
@export var interface: NodePath = ^"../Interface"
@export var vista: NodePath = ^"../Vista"
## À noite a Vista inclina um pouco para cima para mostrar a lua e as estrelas.
@export var enquadrar_vista_a_noite: bool = true

## Número máximo de postes com luz real (OmniLight3D). Os demais só brilham.
@export var postes_com_luz: int = 10

# Direção em que a câmera principal olha (horizontal); o pôr do sol e a lua ficam à frente dela.
const FRENTE := Vector3(-0.50, 0.0, -0.86)

var _sol: DirectionalLight3D
var _env: Environment
var _ceu: ShaderMaterial
var _agua: ShaderMaterial
var _grama: ShaderMaterial
var _relogio: Label

var _materiais_janela: Array[StandardMaterial3D] = []
var _materiais_lampada: Array[StandardMaterial3D] = []
var _luzes: Array[OmniLight3D] = []
var _energia_luzes: Array[float] = []
var _material_vagalume: StandardMaterial3D
var _vagalumes: Array[CPUParticles3D] = []

var _destino := -1.0
var _rapido := false

var noite := 0.0
var crepusculo := 0.0

# Clima (definido pelo nó Clima): 0 = céu limpo, 1 = tempestade.
var nublado := 0.0
var relampago := 0.0
var dir_relampago := Vector3(0.3, 0.5, -0.8)
var texto_clima := ""


func _ready() -> void:
	var mundo := get_node_or_null(mundo_anime)
	_sol = mundo.get_node("SolAnime") as DirectionalLight3D
	_env = (mundo.get_node("AmbienteAnime") as WorldEnvironment).environment
	_criar_ceu()
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_sol.shadow_blur = 1.5

	var vila := get_node_or_null(vilarejo)
	if vila:
		var agua := vila.get_node_or_null("Ribeirão") as MeshInstance3D
		if agua:
			_agua = agua.material_override as ShaderMaterial
		_acender_janelas(vila)
		_criar_lampioes_das_casas(vila)
		_iluminar_praca_e_moinho(vila)
	_acender_janelas_casa_azul()
	var terreno := get_node_or_null(relevo)
	if terreno and terreno.get("assets"):
		var grama = terreno.assets.get_mesh_asset(0)
		if grama:
			_grama = grama.material_override as ShaderMaterial
	_criar_postes()
	_criar_vagalumes()
	_criar_relogio()
	_atualizar()


func _process(delta: float) -> void:
	if _destino >= 0.0:
		var passo := delta * 3.0  # horas do jogo por segundo durante a transição
		var falta := fposmod(_destino - hora, 24.0)
		if falta <= passo:
			hora = _destino
			_destino = -1.0
		else:
			hora = fposmod(hora + passo, 24.0)
	elif not pausado:
		var escala := acelerado if _rapido else 1.0
		hora = fposmod(hora + delta * 24.0 / duracao_do_dia * escala, 24.0)
	_atualizar()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_N:
			pular_para_proximo_periodo()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_T:
			_rapido = not _rapido
			get_viewport().set_input_as_handled()


## Avança o relógio, com transição visível, até a noite (21:30) ou a manhã (8:00).
func pular_para_proximo_periodo() -> void:
	_destino = 8.0 if (hora >= 18.0 or hora < 6.0) else 21.5


## Define a hora imediatamente, sem transição.
func definir_hora(nova_hora: float) -> void:
	hora = fposmod(nova_hora, 24.0)
	_destino = -1.0
	_atualizar()


# ---------------------------------------------------------------------------
# Posição do sol e da lua
# ---------------------------------------------------------------------------

func _direcao(guinada: float, elevacao: float) -> Vector3:
	# guinada em graus a partir da direção em que a Vista olha; elevação em graus acima do horizonte.
	var h := FRENTE.rotated(Vector3.UP, deg_to_rad(guinada))
	var e := deg_to_rad(elevacao)
	return (h * cos(e) + Vector3.UP * sin(e)).normalized()


static func _interpolar(chaves: Array, h: float) -> Vector2:
	# chaves: [[hora, guinada, elevação], ...] em ordem de hora; o fim liga ao início (+24 h).
	var n := chaves.size()
	for i in n:
		var a: Array = chaves[i]
		var b: Array = chaves[(i + 1) % n]
		var ha: float = a[0]
		var hb: float = b[0] + (24.0 if i == n - 1 else 0.0)
		var hh := h if h >= ha else h + 24.0
		if hh >= ha and hh <= hb:
			var t := smoothstep(0.0, 1.0, (hh - ha) / (hb - ha))
			t = lerpf((hh - ha) / (hb - ha), t, 0.5)
			return Vector2(lerpf(a[1], b[1], t), lerpf(a[2], b[2], t))
	var c: Array = chaves[0]
	return Vector2(c[1], c[2])


var _chaves_sol: Array = []
# [hora, guinada, elevação]: a lua nasce à esquerda, às 21h30 aparece baixa na frente da Vista
# e sobe durante a madrugada. De dia fica abaixo do horizonte.
var _chaves_lua: Array = [
	[0.5, 4.0, 18.0],
	[3.0, 30.0, 26.0],
	[5.5, 72.0, -4.0],
	[12.0, 7.0, -40.0],
	[18.5, -58.0, -4.0],
	[21.5, -14.0, 2.5],
]


func direcao_sol(h: float) -> Vector3:
	if _chaves_sol.is_empty():
		# Ao meio-dia o sol fica exatamente onde estava no cenário original (rotação -39°, -32°).
		var para_sol := -(Basis.from_euler(Vector3(deg_to_rad(-39.0), deg_to_rad(-32.0), 0.0)) * Vector3.FORWARD)
		var horiz := Vector3(para_sol.x, 0.0, para_sol.z).normalized()
		var guinada_meio_dia := rad_to_deg(FRENTE.signed_angle_to(horiz, Vector3.UP))
		var elev_meio_dia := rad_to_deg(asin(para_sol.y))
		var sinal := signf(guinada_meio_dia)
		var poente := 18.0 * sinal  # o sol se põe quase na frente da Vista
		var nascente := 2.0 * guinada_meio_dia - poente
		_chaves_sol = [
			[6.0, nascente, -4.0],
			[12.0, guinada_meio_dia, elev_meio_dia],
			[18.0, poente, -4.0],
			[0.0 + 23.99, (poente + nascente) * 0.5 + 180.0 * sinal, -45.0],
		]
		_chaves_sol.sort_custom(func(a, b): return a[0] < b[0])
	var g := _interpolar(_chaves_sol, h)
	return _direcao(g.x, g.y)


func direcao_lua(h: float) -> Vector3:
	var g := _interpolar(_chaves_lua, h)
	return _direcao(g.x, g.y)


# ---------------------------------------------------------------------------
# Atualização por frame
# ---------------------------------------------------------------------------

func _atualizar() -> void:
	var s := direcao_sol(hora)
	var m := direcao_lua(hora)
	noite = 1.0 - smoothstep(-0.14, 0.06, s.y)
	crepusculo = (1.0 - smoothstep(0.02, 0.36, absf(s.y + 0.03))) * (1.0 - noite * 0.65)

	# Luz direcional: sol de dia, luar à noite. A troca acontece com as duas quase apagadas.
	var energia_sol := 0.76 * smoothstep(-0.03, 0.16, s.y) * lerpf(1.0, 0.16, nublado)
	var energia_lua := 0.46 * noite * smoothstep(-0.02, 0.14, m.y) * lerpf(1.0, 0.08, nublado)
	var cor_sol := Color(1.0, 0.96, 0.88).lerp(Color(1.0, 0.56, 0.32), crepusculo)
	if energia_sol >= energia_lua:
		_apontar_luz(s)
		_sol.light_color = cor_sol
		_sol.light_energy = energia_sol
	else:
		_apontar_luz(m)
		_sol.light_color = Color(0.66, 0.75, 1.0)
		_sol.light_energy = energia_lua
	_sol.visible = _sol.light_energy > 0.004

	# Céu
	_ceu.set_shader_parameter("dir_sol", s)
	_ceu.set_shader_parameter("dir_lua", m)
	_ceu.set_shader_parameter("noite", noite)
	_ceu.set_shader_parameter("crepusculo", crepusculo)
	_ceu.set_shader_parameter("chuva", nublado)
	_ceu.set_shader_parameter("relampago", relampago)
	_ceu.set_shader_parameter("dir_relampago", dir_relampago)

	# Ambiente, exposição, brilho e neblina
	var amb_dia := Color(0.62, 0.74, 0.92)
	var amb_tarde := Color(0.80, 0.62, 0.66)
	var amb_noite := Color(0.30, 0.37, 0.62)
	var amb := amb_dia.lerp(amb_tarde, crepusculo).lerp(amb_noite, noite)
	# Céu fechado: a luz vem difusa de todos os lados, cinza-azulada.
	var amb_chuva := Color(0.56, 0.61, 0.70).lerp(Color(0.24, 0.28, 0.40), noite)
	amb = amb.lerp(amb_chuva, nublado * 0.85).lerp(Color(0.80, 0.86, 1.0), clampf(relampago, 0.0, 1.0))
	_env.ambient_light_color = amb
	_env.ambient_light_energy = lerpf(0.62, 0.80, noite) * lerpf(1.0, 1.12 - noite * 0.3, nublado) + relampago * 2.6
	_env.tonemap_exposure = lerpf(0.82, 1.05, noite)
	_env.adjustment_saturation = lerpf(1.14, 1.0, noite) * lerpf(1.0, 0.74, nublado)
	_env.adjustment_contrast = lerpf(1.15, 1.08, noite) * lerpf(1.0, 0.95, nublado)
	_env.glow_bloom = lerpf(0.06, 0.10, noite)
	_env.glow_intensity = lerpf(0.8, 1.25, noite)
	_env.glow_hdr_threshold = lerpf(1.05, 0.75, noite)
	var neblina_dia := Color("#9DB6E2")
	var neblina_tarde := Color("#E6A592")
	var neblina_noite := Color("#1A2B5C")
	var neblina := neblina_dia.lerp(neblina_tarde, crepusculo).lerp(neblina_noite, noite)
	# Cortina de chuva: o fundo some numa névoa cinza, mais perto na tempestade.
	var neblina_chuva := Color(0.55, 0.59, 0.65).lerp(Color(0.10, 0.12, 0.17), noite)
	_env.fog_light_color = neblina.lerp(neblina_chuva, nublado).lerp(Color(0.7, 0.75, 0.9), relampago * 0.6)
	_env.fog_depth_begin = lerpf(lerpf(55.0, 38.0, noite), 4.0, nublado)
	_env.fog_depth_end = lerpf(lerpf(315.0, 250.0, noite), 95.0, nublado)

	# Água: o reflexo do céu acompanha a hora
	if _agua:
		var reflexo := Color(0.75, 0.92, 1.0).lerp(Color(1.0, 0.72, 0.62), crepusculo).lerp(Color(0.16, 0.25, 0.50), noite)
		reflexo = reflexo.lerp(Color(0.55, 0.60, 0.66).lerp(Color(0.12, 0.15, 0.22), noite), nublado * 0.8)
		_agua.set_shader_parameter("sky_tint", reflexo)
		_agua.set_shader_parameter("shallow_color", Color(0.38, 0.82, 0.88).lerp(Color(0.14, 0.34, 0.52), noite))
		_agua.set_shader_parameter("deep_color", Color(0.06, 0.34, 0.60).lerp(Color(0.02, 0.08, 0.22), noite))

	if _grama:
		var tom := Color(1, 1, 1).lerp(Color(0.92, 0.74, 0.70), crepusculo).lerp(Color(0.26, 0.36, 0.54), noite)
		# Grama molhada e sem sol direto: mais escura e menos amarela.
		tom = tom.lerp(tom * Color(0.70, 0.78, 0.80), nublado)
		tom = tom.lerp(Color(0.85, 0.9, 1.0), relampago * 0.5)
		_grama.set_shader_parameter("tom_luz", tom)

	# Luzes do vilarejo: acendem no fim da tarde, com pequeno atraso entre elas
	# Na tempestade o dia escurece e as casas acendem as luzes mais cedo.
	var acesas := maxf(smoothstep(0.25, 0.75, noite), smoothstep(0.55, 0.95, nublado) * 0.7)
	for material in _materiais_janela:
		material.emission_energy_multiplier = acesas * float(material.get_meta("forca", 1.0))
	for material in _materiais_lampada:
		material.emission_energy_multiplier = acesas * 2.4
	for i in _luzes.size():
		_luzes[i].light_energy = _energia_luzes[i] * acesas
		_luzes[i].visible = acesas > 0.01

	var vagalumes := smoothstep(0.55, 0.95, noite) * (1.0 - smoothstep(0.05, 0.3, nublado))
	if _material_vagalume:
		_material_vagalume.albedo_color.a = vagalumes
	for emissor in _vagalumes:
		emissor.visible = vagalumes > 0.01

	var camera := get_node_or_null(vista) as Camera3D
	if camera and enquadrar_vista_a_noite:
		var inclinar := smoothstep(0.2, 0.9, noite)
		camera.look_at(Vector3(7.0, lerpf(-0.4, 17.0, inclinar), -8.0))

	if _relogio:
		var h := int(hora)
		var mi := int((hora - h) * 60.0)
		var periodo := "Noite" if noite > 0.6 else ("Entardecer" if hora >= 12.0 and crepusculo > 0.3 else ("Amanhecer" if crepusculo > 0.3 else "Dia"))
		_relogio.text = "%02d:%02d  ·  %s%s%s" % [h, mi, periodo, ("  ·  " + texto_clima) if texto_clima != "" else "", "  ·  ▶▶" if (_rapido or _destino >= 0.0) else ""]


func _apontar_luz(para: Vector3) -> void:
	# A luz direcional brilha ao longo de -Z; aponte para o sentido oposto da fonte.
	var alvo := -para
	var cima := Vector3.UP if absf(alvo.y) < 0.98 else Vector3.FORWARD
	_sol.global_basis = Basis.looking_at(alvo, cima)


# ---------------------------------------------------------------------------
# Construção
# ---------------------------------------------------------------------------

func _criar_ceu() -> void:
	var antigo := _env.sky.sky_material as ShaderMaterial
	_ceu = ShaderMaterial.new()
	_ceu.shader = CEU_SHADER
	if antigo:
		_ceu.set_shader_parameter("textura_ruido", antigo.get_shader_parameter("textura_ruido"))
	_env.sky.sky_material = _ceu


func _material_emissivo(cor: Color, emissao: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.6
	material.emission_enabled = true
	material.emission = emissao
	material.emission_energy_multiplier = 0.0
	return material


func _acender_janelas(vila: Node) -> void:
	# Três tons quentes; algumas casas ficam mais fracas, como se fossem velas.
	var tons := [Color(1.0, 0.74, 0.36), Color(1.0, 0.82, 0.50), Color(1.0, 0.64, 0.30)]
	var forcas := [2.6, 2.0, 1.4]
	var por_casa := {}
	for vidro in vila.find_children("Vidro*", "MeshInstance3D", true, false):
		var casa: Node = vidro.get_parent()
		if not por_casa.has(casa):
			var i := absi(hash(String(casa.name))) % 3
			var base := vidro.material_override as StandardMaterial3D
			var cor := base.albedo_color if base else Color(0.25, 0.52, 0.62)
			var material := _material_emissivo(cor, tons[i])
			material.set_meta("forca", forcas[i])
			_materiais_janela.append(material)
			por_casa[casa] = material
		(vidro as MeshInstance3D).material_override = por_casa[casa]


func _acender_janelas_casa_azul() -> void:
	var cena := get_node_or_null(cenario_blender)
	if cena == null:
		return
	var material: StandardMaterial3D
	for malha in cena.find_children("*", "MeshInstance3D", true, false):
		var mi := malha as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var original := mi.mesh.surface_get_material(s)
			if original and original.resource_name.begins_with("Vidro"):
				if material == null:
					var base := original as StandardMaterial3D
					material = _material_emissivo(base.albedo_color if base else Color(0.3, 0.5, 0.7), Color(1.0, 0.76, 0.42))
					material.set_meta("forca", 2.4)
					_materiais_janela.append(material)
				mi.set_surface_override_material(s, material)


func _altura(x: float, z: float) -> float:
	var terreno := get_node_or_null(relevo)
	if terreno and terreno.get("data"):
		var h: float = terreno.data.get_height(Vector3(x, 0.0, z))
		if not is_nan(h) and absf(h) < 1000.0:
			return h
	return Relief.height(x, -z)


func _novo_lampiao(raiz: Node3D, posicao: Vector3, altura_poste: float, com_luz: bool, alcance: float, energia: float) -> void:
	var madeira := StandardMaterial3D.new()
	madeira.albedo_color = Color(0.22, 0.15, 0.11)
	madeira.roughness = 0.9
	var lampada := _material_emissivo(Color(1.0, 0.86, 0.6), Color(1.0, 0.70, 0.36))
	_materiais_lampada.append(lampada)

	var no := Node3D.new()
	no.name = "Lampião"
	raiz.add_child(no)
	no.position = posicao

	if altura_poste > 0.0:
		var poste := MeshInstance3D.new()
		var cil := CylinderMesh.new()
		cil.top_radius = 0.05
		cil.bottom_radius = 0.07
		cil.height = altura_poste
		cil.radial_segments = 8
		poste.mesh = cil
		poste.material_override = madeira
		poste.position.y = altura_poste * 0.5
		no.add_child(poste)

	var lanterna := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = Vector3(0.22, 0.30, 0.22)
	lanterna.mesh = caixa
	lanterna.material_override = lampada
	lanterna.position.y = altura_poste + 0.12
	no.add_child(lanterna)

	var chapeu := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.2
	cone.height = 0.16
	cone.radial_segments = 4
	chapeu.mesh = cone
	chapeu.material_override = madeira
	chapeu.position.y = altura_poste + 0.35
	chapeu.rotation.y = PI * 0.25
	no.add_child(chapeu)

	if com_luz:
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.70, 0.40)
		luz.omni_range = alcance
		luz.omni_attenuation = 1.4
		luz.shadow_enabled = false
		luz.position.y = altura_poste + 0.1
		no.add_child(luz)
		_luzes.append(luz)
		_energia_luzes.append(energia)


func _criar_lampioes_das_casas(vila: Node) -> void:
	# Um lampião ao lado de cada porta, com uma luz suave que banha a fachada.
	for porta in vila.find_children("Porta", "MeshInstance3D", true, false):
		var casa := porta.get_parent() as Node3D
		var local: Vector3 = (porta as Node3D).position + Vector3(0.62, 0.95, 0.18)
		var ponto := Node3D.new()
		ponto.name = "Lampião da porta"
		casa.add_child(ponto)
		ponto.position = local
		_novo_lampiao(ponto, Vector3.ZERO, 0.0, true, 5.5, 0.8)


func _iluminar_praca_e_moinho(vila: Node) -> void:
	var praca := vila.get_node_or_null("Praça da Fonte") as Node3D
	if praca:
		var raiz := Node3D.new()
		raiz.name = "Luzes da praça"
		praca.add_child(raiz)
		for i in 4:
			var ang := TAU * (float(i) + 0.5) / 4.0
			var p := Vector3(cos(ang), 0.0, sin(ang)) * 3.4
			_novo_lampiao(raiz, p + Vector3(0, 0.1, 0), 2.1, i % 2 == 0, 8.0, 1.5)
		var fonte := OmniLight3D.new()
		fonte.light_color = Color(0.55, 0.80, 1.0)
		fonte.omni_range = 4.0
		fonte.position.y = 0.9
		raiz.add_child(fonte)
		_luzes.append(fonte)
		_energia_luzes.append(0.9)
	var moinho := vila.get_node_or_null("Moinho do Mirante") as Node3D
	if moinho:
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.68, 0.38)
		luz.omni_range = 7.0
		luz.position = Vector3(0.0, 2.2, 2.6)
		moinho.add_child(luz)
		_luzes.append(luz)
		_energia_luzes.append(1.4)


func _criar_postes() -> void:
	var raiz := Node3D.new()
	raiz.name = "Postes dos caminhos"
	add_child(raiz)
	var pontos: Array[Vector3] = []
	var lado := 1.0
	for caminho in Relief.ROADS:
		var acumulado := 3.0
		for i in range(caminho.size() - 1):
			var a: Vector2 = caminho[i]
			var b: Vector2 = caminho[i + 1]
			var seg := b - a
			var compr := seg.length()
			var t := acumulado
			while t < compr:
				var p := a + seg * (t / compr)
				var normal := Vector2(-seg.y, seg.x).normalized() * 1.75 * lado
				var q := p + normal
				lado = -lado
				t += 9.0
				if absf(q.x - Relief.river_x(q.y)) < 5.5 or Relief.under_house(q.x, -q.y):
					continue
				var perto := false
				for outro in pontos:
					if Vector2(outro.x, outro.z).distance_to(q) < 6.5:
						perto = true
						break
				if perto:
					continue
				pontos.append(Vector3(q.x, _altura(q.x, q.y), q.y))
			acumulado = t - compr
	# Os postes mais próximos do centro do vilarejo recebem luz real.
	var centro := Vector3(5.0, 0.0, 0.0)
	pontos.sort_custom(func(a, b): return a.distance_squared_to(centro) < b.distance_squared_to(centro))
	for i in pontos.size():
		_novo_lampiao(raiz, pontos[i], 2.3, i < postes_com_luz, 9.0, 1.6)


func _criar_vagalumes() -> void:
	var textura := GradientTexture2D.new()
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	textura.width = 32
	textura.height = 32
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.25, Color(1, 1, 1, 0.75))
	textura.gradient = grad

	_material_vagalume = StandardMaterial3D.new()
	_material_vagalume.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material_vagalume.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material_vagalume.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material_vagalume.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_material_vagalume.vertex_color_use_as_albedo = true
	_material_vagalume.albedo_texture = textura
	_material_vagalume.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	_material_vagalume.no_depth_test = false

	var quad := QuadMesh.new()
	quad.size = Vector2(0.24, 0.24)
	quad.material = _material_vagalume

	var piscar := Gradient.new()
	piscar.offsets = PackedFloat32Array([0.0, 0.15, 0.3, 0.45, 0.6, 0.8, 1.0])
	piscar.colors = PackedColorArray([
		Color(0.8, 1.0, 0.35, 0.0), Color(1.0, 1.0, 0.5, 1.0), Color(0.7, 0.95, 0.3, 0.15),
		Color(1.0, 1.0, 0.55, 1.0), Color(0.7, 0.95, 0.3, 0.1), Color(1.0, 1.0, 0.5, 0.9),
		Color(0.8, 1.0, 0.35, 0.0)])

	# Margens do ribeirão, a praça, os pomares e as lavouras
	var areas: Array = []
	for z in [-30.0, -12.0, 4.0, 20.0, 36.0, 52.0]:
		areas.append([Vector2(Relief.river_x(z), z), Vector3(7.0, 1.0, 9.0), 70])
	areas.append([Relief.PLAZA, Vector3(8.0, 1.0, 8.0), 40])
	areas.append([Vector2(-5.0, 8.0), Vector3(10.0, 1.0, 10.0), 50])
	areas.append([Vector2(-30.0, -18.0), Vector3(14.0, 1.0, 12.0), 60])
	areas.append([Vector2(40.0, 22.0), Vector3(14.0, 1.0, 12.0), 60])
	areas.append([Vector2(10.0, 32.0), Vector3(10.0, 1.0, 8.0), 40])
	areas.append([Vector2(30.0, -15.0), Vector3(12.0, 1.0, 12.0), 50])

	var raiz := Node3D.new()
	raiz.name = "Vagalumes"
	add_child(raiz)
	for area in areas:
		var c: Vector2 = area[0]
		var emissor := CPUParticles3D.new()
		emissor.amount = area[2]
		emissor.lifetime = 7.0
		emissor.preprocess = 7.0
		emissor.mesh = quad
		emissor.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		emissor.emission_box_extents = area[1]
		emissor.direction = Vector3(0, 1, 0)
		emissor.spread = 180.0
		emissor.gravity = Vector3.ZERO
		emissor.initial_velocity_min = 0.05
		emissor.initial_velocity_max = 0.35
		emissor.angular_velocity_min = 0.0
		emissor.damping_min = 0.0
		emissor.scale_amount_min = 0.6
		emissor.scale_amount_max = 1.3
		emissor.color_ramp = piscar
		emissor.local_coords = false
		emissor.extra_cull_margin = 16.0
		raiz.add_child(emissor)
		var y := maxf(_altura(c.x, c.y), Relief.water_y(c.y) if absf(c.x - Relief.river_x(c.y)) < 4.0 else -100.0)
		emissor.global_position = Vector3(c.x, y + 1.3, c.y)
		_vagalumes.append(emissor)


func _criar_relogio() -> void:
	var ui := get_node_or_null(interface)
	if ui == null:
		return
	_relogio = Label.new()
	_relogio.name = "Relógio"
	_relogio.anchor_left = 1.0
	_relogio.anchor_right = 1.0
	_relogio.offset_left = -360.0
	_relogio.offset_right = -22.0
	_relogio.offset_top = 18.0
	_relogio.offset_bottom = 50.0
	_relogio.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_relogio.add_theme_color_override("font_color", Color(1, 0.99, 0.92))
	_relogio.add_theme_color_override("font_outline_color", Color(0.05, 0.11, 0.08, 0.88))
	_relogio.add_theme_constant_override("outline_size", 6)
	_relogio.add_theme_font_size_override("font_size", 18)
	ui.add_child(_relogio)
	ui.move_child(_relogio, 1)
