extends Node3D
## Centro dos Monstros: o modelo enviado pelo criador (FBX convertido em GLB),
## com fachada de vidro, portas duplas que abrem e fecham (tecla E) e luz
## integrada ao ciclo de dia e noite.
##
## As medidas abaixo estão nas unidades do modelo original (1 unidade = largura
## do prédio) e são multiplicadas por `escala` ao montar a cena.

const MODELO := preload("res://centro_monstros/centro_monstros.glb")
const BRILHO := preload("res://centro_monstros/centro_monstros_brilho.png")
const SHADER := preload("res://centro_monstros/centro_monstros.gdshader")

@export var escala := 8.0
@export var explorador: NodePath = ^"../Explorador"
@export var ciclo_dia_noite: NodePath = ^"../CicloDiaNoite"
@export var interface: NodePath = ^"../Interface"
## Distância (m) do jogador até o centro das portas para poder abrir ou fechar.
@export var distancia_interacao := 3.6
@export_range(30.0, 120.0) var angulo_abertura := 96.0
@export var duracao_abertura := 0.85
@export var portas_abertas := false

# Medidas da fachada, em unidades do modelo (eixo +Z = frente do prédio).
const FACHADA_Z := 0.112
const PISO := 0.057
const TETO := 0.467
const MEIA_LARGURA := 0.366
const PORTA_LARGURA := 0.2
const PORTA_ALTURA := 0.33
const ESPESSURA := 0.03

var _material: ShaderMaterial
var _dobradicas: Array[Node3D] = []
var _tween: Tween
var _aviso: Label
var _luzes_internas: Array[OmniLight3D] = []
var _luz_entrada: OmniLight3D
var _ciclo: Node
var _jogador: Node3D
var _olhos: Camera3D


func _ready() -> void:
	var modelo := MODELO.instantiate() as Node3D
	modelo.name = "Modelo"
	modelo.scale = Vector3.ONE * escala
	add_child(modelo)

	var predio := modelo.find_child("Predio", true, false) as MeshInstance3D
	var folha := modelo.find_child("FolhaPorta", true, false) as MeshInstance3D
	_material = _criar_material(predio.mesh.surface_get_material(0))
	predio.material_override = _material

	var corpo := StaticBody3D.new()
	corpo.name = "Colisão"
	var forma := CollisionShape3D.new()
	forma.shape = predio.mesh.create_trimesh_shape()
	corpo.add_child(forma)
	predio.add_child(corpo)

	folha.visible = false
	_montar_piso()
	_montar_fachada(folha.mesh)
	_montar_rampa()
	_montar_luzes()

	_ciclo = get_node_or_null(ciclo_dia_noite)
	_jogador = get_node_or_null(explorador) as Node3D
	if _jogador:
		_olhos = _jogador.find_child("Olhos", true, false) as Camera3D
	_criar_aviso()
	_aplicar_portas(portas_abertas, false)
	_liberar_area.call_deferred()


func _criar_material(original: Material) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.resource_name = "CentroMonstros"
	material.shader = SHADER
	var base := original as BaseMaterial3D
	if base:
		material.set_shader_parameter("textura", base.albedo_texture)
	material.set_shader_parameter("brilho", BRILHO)
	return material


func _montar_fachada(malha: Mesh) -> void:
	var caixa := malha.get_aabb()
	var fachada := Node3D.new()
	fachada.name = "Fachada"
	add_child(fachada)

	# Duas folhas que abrem para dentro, presas nas laterais do vão central.
	for lado: float in [-1.0, 1.0]:
		var dobradica := Node3D.new()
		dobradica.name = "Porta esquerda" if lado < 0.0 else "Porta direita"
		dobradica.position = Vector3(lado * PORTA_LARGURA, PISO, FACHADA_Z) * escala
		dobradica.set_meta("lado", lado)
		fachada.add_child(dobradica)
		var centro := Vector3(-lado * PORTA_LARGURA * 0.5, PORTA_ALTURA * 0.5, 0.0) * escala
		var vidro := _painel(malha, caixa, PORTA_LARGURA, PORTA_ALTURA)
		vidro.position = centro
		if lado < 0.0:
			vidro.rotation.y = PI
		dobradica.add_child(vidro)
		var corpo := AnimatableBody3D.new()
		corpo.sync_to_physics = false
		var forma := CollisionShape3D.new()
		var caixa_porta := BoxShape3D.new()
		caixa_porta.size = Vector3(PORTA_LARGURA, PORTA_ALTURA, ESPESSURA) * escala
		forma.shape = caixa_porta
		forma.position = centro
		corpo.add_child(forma)
		dobradica.add_child(corpo)
		_dobradicas.append(dobradica)

	# Vitrines fixas dos dois lados das portas.
	var paredes := StaticBody3D.new()
	paredes.name = "Vitrines"
	fachada.add_child(paredes)
	var largura_lateral := MEIA_LARGURA - PORTA_LARGURA
	for lado: float in [-1.0, 1.0]:
		var x: float = lado * (PORTA_LARGURA + largura_lateral * 0.5)
		var painel := _painel(malha, caixa, largura_lateral, PORTA_ALTURA)
		painel.position = Vector3(x, PISO + PORTA_ALTURA * 0.5, FACHADA_Z) * escala
		if lado < 0.0:
			painel.rotation.y = PI
		fachada.add_child(painel)
		_caixa_de_colisao(paredes, Vector3(x, PISO + PORTA_ALTURA * 0.5, FACHADA_Z), Vector3(largura_lateral, PORTA_ALTURA, ESPESSURA))

	# Verga branca entre o topo das portas e o teto, com friso vermelho.
	var altura_verga := TETO - PISO - PORTA_ALTURA + 0.004
	var y_verga := PISO + PORTA_ALTURA + altura_verga * 0.5 - 0.002
	var verga := _caixa_visual(Vector3(MEIA_LARGURA * 2.0, altura_verga, ESPESSURA * 1.3), Color(0.90, 0.91, 0.93))
	verga.position = Vector3(0.0, y_verga, FACHADA_Z) * escala
	fachada.add_child(verga)
	var friso := _caixa_visual(Vector3(MEIA_LARGURA * 2.0, 0.012, ESPESSURA * 1.5), Color(0.78, 0.13, 0.12))
	friso.position = Vector3(0.0, PISO + PORTA_ALTURA + 0.014, FACHADA_Z) * escala
	fachada.add_child(friso)
	_caixa_de_colisao(paredes, Vector3(0.0, y_verga, FACHADA_Z), Vector3(MEIA_LARGURA * 2.0, altura_verga, ESPESSURA))


func _painel(malha: Mesh, caixa: AABB, largura: float, altura: float) -> Node3D:
	# A folha original (vidro azul com moldura) esticada para a largura e altura pedidas.
	var raiz := Node3D.new()
	var painel := MeshInstance3D.new()
	painel.mesh = malha
	painel.material_override = _material
	painel.scale = Vector3(largura / caixa.size.x, altura / caixa.size.y, ESPESSURA / caixa.size.z) * escala
	painel.position = -caixa.get_center() * painel.scale
	raiz.add_child(painel)
	# A moldura original é vazada: um vidro azul translúcido fecha o painel.
	var vidro := MeshInstance3D.new()
	var placa := BoxMesh.new()
	placa.size = Vector3(largura * 0.9, altura * 0.93, 0.004) * escala
	vidro.mesh = placa
	vidro.material_override = _material_vidro()
	vidro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(vidro)
	return raiz


var _vidro: StandardMaterial3D

func _material_vidro() -> StandardMaterial3D:
	if _vidro == null:
		_vidro = StandardMaterial3D.new()
		_vidro.resource_name = "Vidro das portas"
		_vidro.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_vidro.albedo_color = Color(0.55, 0.86, 0.96, 0.32)
		_vidro.roughness = 0.08
		_vidro.metallic_specular = 0.9
		_vidro.cull_mode = BaseMaterial3D.CULL_DISABLED
		_vidro.emission_enabled = true
		_vidro.emission = Color(1.0, 0.86, 0.62)
		_vidro.emission_energy_multiplier = 0.0
	return _vidro


func _caixa_visual(tamanho: Vector3, cor: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = tamanho * escala
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.7
	caixa.material = material
	mi.mesh = caixa
	return mi


func _caixa_de_colisao(corpo: StaticBody3D, centro: Vector3, tamanho: Vector3) -> void:
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = tamanho * escala
	forma.shape = caixa
	forma.position = centro * escala
	corpo.add_child(forma)


func _montar_piso() -> void:
	# O piso do modelo só cobre a faixa da entrada; o resto do salão ganha um
	# piso claro no mesmo nível (sem ele, o chão de grama aparecia lá dentro).
	var fundo := -0.44
	var centro := Vector3(0.0, PISO - 0.03, (fundo + FACHADA_Z) * 0.5)
	var tamanho := Vector3(MEIA_LARGURA * 2.0 + 0.04, 0.06 - 0.0015, FACHADA_Z - fundo)
	var piso := _caixa_visual(tamanho, Color(0.86, 0.81, 0.70))
	piso.name = "Piso do salão"
	piso.position = centro * escala - Vector3(0.0, 0.0015 * escala * 0.5, 0.0)
	add_child(piso)
	var corpo := StaticBody3D.new()
	corpo.name = "Colisão do piso"
	add_child(corpo)
	_caixa_de_colisao(corpo, centro, tamanho)


func _montar_rampa() -> void:
	# Os degraus da entrada são baixos demais para a cápsula subir sozinha:
	# uma rampa invisível leva do chão até o piso interno.
	var inicio := Vector3(0.0, -0.004, 0.64)
	var fim := Vector3(0.0, PISO + 0.002, 0.30)
	var corpo := StaticBody3D.new()
	corpo.name = "Rampa da entrada"
	add_child(corpo)
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	var comprimento := Vector2(inicio.z - fim.z, fim.y - inicio.y).length()
	caixa.size = Vector3(0.5, 0.01, comprimento) * escala
	forma.shape = caixa
	forma.position = (inicio + fim) * 0.5 * escala - Vector3(0.0, 0.005 * escala, 0.0)
	forma.rotation.x = atan2(fim.y - inicio.y, inicio.z - fim.z)
	corpo.add_child(forma)


func _montar_luzes() -> void:
	# Luz interna branca-quente: sempre acesa, mais forte à noite.
	for x: float in [-0.2, 0.2]:
		var luz := OmniLight3D.new()
		luz.name = "Luz interna"
		luz.light_color = Color(1.0, 0.92, 0.80)
		luz.omni_range = 0.62 * escala
		luz.omni_attenuation = 1.4
		luz.position = Vector3(x, 0.40, 0.0) * escala
		luz.shadow_enabled = false
		add_child(luz)
		_luzes_internas.append(luz)
	# Lâmpada sobre a entrada, no mesmo tom dos lampiões do vilarejo.
	_luz_entrada = OmniLight3D.new()
	_luz_entrada.name = "Luz da entrada"
	_luz_entrada.light_color = Color(1.0, 0.80, 0.55)
	_luz_entrada.omni_range = 0.8 * escala
	_luz_entrada.position = Vector3(0.0, 0.50, 0.26) * escala
	add_child(_luz_entrada)


func _liberar_area() -> void:
	# Árvores e moitas geradas em MultiMesh que caíram dentro do prédio ou na escada somem.
	var cena := get_tree().current_scene if get_tree().current_scene else get_parent()
	var removidas := 0
	for no in cena.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := no as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.is_ancestor_of(self) or is_ancestor_of(mmi):
			continue
		var mm := mmi.multimesh
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			var local := to_local(mmi.global_transform * t.origin) / escala
			if absf(local.x) < 0.56 and local.z > -0.5 and local.z < 0.66:
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), t.origin))
				removidas += 1
	if removidas:
		print_verbose("Centro dos Monstros: ", removidas, " plantas removidas da área do prédio")


func _process(_delta: float) -> void:
	var noite := float(_ciclo.get("noite")) if _ciclo else 0.0
	var nublado := float(_ciclo.get("nublado")) if _ciclo and _ciclo.get("nublado") != null else 0.0
	var acesas := maxf(smoothstep(0.25, 0.75, noite), smoothstep(0.55, 0.95, nublado) * 0.7)
	_material.set_shader_parameter("energia_brilho", acesas * 0.95)
	if _vidro:
		_vidro.emission_energy_multiplier = acesas * 0.35
	for luz in _luzes_internas:
		luz.light_energy = lerpf(0.6, 0.55, acesas)
	_luz_entrada.light_energy = 1.3 * acesas
	_luz_entrada.visible = acesas > 0.01

	if _aviso:
		var perto := _jogador_perto()
		_aviso.visible = perto
		if perto:
			_aviso.text = "E  Fechar as portas" if portas_abertas else "E  Abrir as portas"


func _jogador_perto() -> bool:
	if _jogador == null or _olhos == null or not _olhos.current:
		return false
	var entrada := to_global(Vector3(0.0, PISO + PORTA_ALTURA * 0.5, FACHADA_Z) * escala)
	var delta := _jogador.global_position + Vector3(0.0, 1.0, 0.0) - entrada
	return delta.length() < distancia_interacao


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		if _jogador_perto():
			alternar_portas()
			get_viewport().set_input_as_handled()


func alternar_portas() -> void:
	_aplicar_portas(not portas_abertas, true)


func _aplicar_portas(abrir: bool, animar: bool) -> void:
	portas_abertas = abrir
	if _tween:
		_tween.kill()
	if animar:
		_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	for dobradica in _dobradicas:
		# Para dentro do prédio (-Z): a folha da direita gira no sentido horário.
		var lado: float = dobradica.get_meta("lado")
		var alvo := -deg_to_rad(angulo_abertura) * lado if abrir else 0.0
		if animar:
			_tween.tween_property(dobradica, "rotation:y", alvo, duracao_abertura)
		else:
			dobradica.rotation.y = alvo


func _criar_aviso() -> void:
	var ui := get_node_or_null(interface)
	if ui == null:
		return
	_aviso = Label.new()
	_aviso.name = "Aviso das portas"
	_aviso.anchor_left = 0.5
	_aviso.anchor_right = 0.5
	_aviso.anchor_top = 0.5
	_aviso.anchor_bottom = 0.5
	_aviso.offset_left = -220.0
	_aviso.offset_right = 220.0
	_aviso.offset_top = 70.0
	_aviso.offset_bottom = 104.0
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.add_theme_color_override("font_color", Color(1, 0.99, 0.92))
	_aviso.add_theme_color_override("font_outline_color", Color(0.05, 0.11, 0.08, 0.88))
	_aviso.add_theme_constant_override("outline_size", 6)
	_aviso.add_theme_font_size_override("font_size", 22)
	_aviso.visible = false
	ui.add_child(_aviso)
	ui.move_child(_aviso, 1)
