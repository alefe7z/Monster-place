extends Node3D
## Clima do Vale do Sol: chuva leve que cresce até virar tempestade pesada.
##
## Fases: céu limpo → chuva leve → tempestade (com relâmpagos e trovões) →
## chuva passando → céu limpo. Tecla C avança para a próxima fase; com
## `evolucao_automatica` a chuva leve vira tempestade e depois passa sozinha.
##
## Gotas e respingos são partículas de GPU em volta da câmera que somem ao
## tocar o chão, a água ou um telhado (não chove dentro das casas).

const Relief = preload("res://tools/relevo.gd")
const ALTURA_CHAO := preload("res://vegetacao/altura_chao.res")
const SHADER_GOTAS := preload("res://clima/chuva_gotas.gdshader")
const SHADER_RESPINGOS := preload("res://clima/chuva_respingos.gdshader")
const SHADER_GOTA := preload("res://clima/gota.gdshader")
const SHADER_RESPINGO := preload("res://clima/respingo.gdshader")
const SOM_LEVE := preload("res://clima/sons/chuva_leve.ogg")
const SOM_FORTE := preload("res://clima/sons/chuva_forte.ogg")
const SOM_VENTO := preload("res://clima/sons/vento_forte.ogg")
const FOLHA := preload("res://clima/folha.png")
const TROVOES := {
	"perto": preload("res://clima/sons/trovao_perto.ogg"),
	"medio": preload("res://clima/sons/trovao_medio.ogg"),
	"longe": preload("res://clima/sons/trovao_longe.ogg"),
}

enum Fase { LIMPO, CHUVA_LEVE, TEMPESTADE, PASSANDO }
const NOMES := ["", "Chuva leve", "Tempestade", "Chuva passando"]
# Intensidade da chuva e cobertura de nuvens de cada fase.
const ALVO_CHUVA := [0.0, 0.3, 1.0, 0.14]
const ALVO_NUVENS := [0.0, 0.6, 1.0, 0.45]

@export var ciclo_dia_noite: NodePath = ^"../CicloDiaNoite"
@export var fase_inicial: Fase = Fase.LIMPO
## A chuva leve vira tempestade e depois passa, sem precisar apertar C.
@export var evolucao_automatica := true
@export var duracao_chuva_leve := 70.0
@export var duracao_tempestade := 150.0
@export var duracao_passando := 35.0
## Segundos para a chuva ir de nada até tempestade cheia.
@export var tempo_de_transicao := 28.0
@export_group("Vento")
## Quanto o balanço das plantas aumenta na tempestade (1 = o dobro do normal).
@export_range(0.0, 5.0, 0.05) var vento_extra_tempestade := 2.4
## Força das rajadas por cima disso.
@export_range(0.0, 3.0, 0.05) var forca_rajadas := 1.6
## Quanto as plantas deitam no sentido do vento na tempestade (0 = nada).
@export_range(0.0, 3.0, 0.05) var inclinacao_tempestade := 1.3
## Vento horizontal das gotas na tempestade (m/s); inclina a chuva.
@export_range(0.0, 15.0, 0.1) var vento_nas_gotas := 8.0
## Folhas arrancadas voando com o vento durante a tempestade.
@export var folhas_voando := 220
@export_group("Partículas")
@export var gotas_maximas := 14000
@export var respingos_maximos := 1600
@export var barramento := &"Chuva"

var fase: Fase = Fase.LIMPO
var chuva := 0.0     # intensidade atual da chuva (0..1)
var nuvens := 0.0    # cobertura atual de nuvens (0..1)
var relampago := 0.0

var _tempo_fase := 0.0
var _ciclo: Node
var _gotas: GPUParticles3D
var _respingos: GPUParticles3D
var _mat_gotas: ShaderMaterial
var _mat_respingos: ShaderMaterial
var _mat_gota: ShaderMaterial
var _mat_respingo: ShaderMaterial
var _som_leve: AudioStreamPlayer
var _som_forte: AudioStreamPlayer
var _trovoes: Array[AudioStreamPlayer] = []
var _abafador: AudioEffectLowPassFilter
var _indice_barramento := -1
var _coberto := 0.0
var _proximo_relampago := 8.0
var _pulsos: Array[Vector2] = []   # (instante, força) de cada clarão do relâmpago atual
var _tempo_relampago := 0.0
var _rajada := 0.0
var _rng := RandomNumberGenerator.new()
var _sob_teto := false
var _luz_relampago: DirectionalLight3D
var _folhas: GPUParticles3D
var _som_vento: AudioStreamPlayer


func _ready() -> void:
	_rng.randomize()
	_ciclo = get_node_or_null(ciclo_dia_noite)
	_criar_barramento()
	_criar_particulas()
	_criar_sons()
	_criar_folhas()
	_luz_relampago = DirectionalLight3D.new()
	_luz_relampago.name = "Luz do relâmpago"
	_luz_relampago.light_color = Color(0.82, 0.87, 1.0)
	_luz_relampago.shadow_enabled = false
	_luz_relampago.visible = false
	add_child(_luz_relampago)
	definir_fase(fase_inicial, true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_C:
		proxima_fase()
		get_viewport().set_input_as_handled()


## Avança: limpo → chuva leve → tempestade → passando → limpo.
func proxima_fase() -> void:
	definir_fase((fase + 1) % 4 as Fase)


func definir_fase(nova: Fase, imediato := false) -> void:
	fase = nova
	_tempo_fase = 0.0
	if imediato:
		chuva = ALVO_CHUVA[fase]
		nuvens = ALVO_NUVENS[fase]
	_proximo_relampago = _rng.randf_range(4.0, 9.0)


func _process(delta: float) -> void:
	_tempo_fase += delta
	if evolucao_automatica:
		if fase == Fase.CHUVA_LEVE and _tempo_fase > duracao_chuva_leve:
			definir_fase(Fase.TEMPESTADE)
		elif fase == Fase.TEMPESTADE and _tempo_fase > duracao_tempestade:
			definir_fase(Fase.PASSANDO)
		elif fase == Fase.PASSANDO and _tempo_fase > duracao_passando:
			definir_fase(Fase.LIMPO)

	# As nuvens chegam antes da chuva e vão embora depois dela.
	var passo := delta / maxf(tempo_de_transicao, 0.1)
	nuvens = move_toward(nuvens, ALVO_NUVENS[fase], passo * 1.4)
	var alvo_chuva: float = ALVO_CHUVA[fase] * smoothstep(0.25, 0.6, nuvens)
	chuva = move_toward(chuva, alvo_chuva, passo)

	_atualizar_relampagos(delta)
	_atualizar_vento(delta)
	_atualizar_particulas()
	_atualizar_sons(delta)

	if _ciclo:
		_ciclo.nublado = nuvens
		_ciclo.relampago = relampago
		_ciclo.texto_clima = NOMES[fase]
	RenderingServer.global_shader_parameter_set("chuva_forca", chuva)


# ---------------------------------------------------------------------------
# Partículas
# ---------------------------------------------------------------------------

func _criar_particulas() -> void:
	_mat_gotas = ShaderMaterial.new()
	_mat_gotas.shader = SHADER_GOTAS
	_mat_respingos = ShaderMaterial.new()
	_mat_respingos.shader = SHADER_RESPINGOS
	_configurar_telhados([_mat_gotas, _mat_respingos])

	_mat_gota = ShaderMaterial.new()
	_mat_gota.shader = SHADER_GOTA
	var traco := QuadMesh.new()
	traco.size = Vector2.ONE
	traco.material = _mat_gota

	_gotas = GPUParticles3D.new()
	_gotas.name = "Gotas"
	_gotas.amount = gotas_maximas
	_gotas.lifetime = 2.1
	_gotas.preprocess = 2.0
	_gotas.local_coords = false
	_gotas.process_material = _mat_gotas
	_gotas.draw_pass_1 = traco
	_gotas.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 60, 80))
	_gotas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_gotas)

	_mat_respingo = ShaderMaterial.new()
	_mat_respingo.shader = SHADER_RESPINGO
	var placa := QuadMesh.new()
	placa.size = Vector2(0.38, 0.38)
	placa.material = _mat_respingo

	_respingos = GPUParticles3D.new()
	_respingos.name = "Respingos"
	_respingos.amount = respingos_maximos
	_respingos.lifetime = 0.34
	_respingos.local_coords = false
	_respingos.process_material = _mat_respingos
	_respingos.draw_pass_1 = placa
	_respingos.visibility_aabb = AABB(Vector3(-20, -12, -20), Vector3(40, 24, 40))
	_respingos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_respingos)


func _configurar_telhados(materiais: Array) -> void:
	# Retângulos dos telhados (x, z, meia largura, meia profundidade) e altura do
	# beiral + subida até a cumeeira. As casas do vilarejo vêm de relevo.gd.
	var caixas := PackedVector4Array()
	var topos := PackedVector2Array()
	for casa in Relief.HOUSES:
		var c: Vector2 = casa[0]
		var w: float = casa[1]
		var d: float = casa[2]
		var base := Relief.height(c.x, -c.y)
		var parede := 2.62 if casa[3] == "Armazém" else 2.33
		caixas.append(Vector4(c.x, c.y, (w + 0.56) * 0.5, (d + 0.64) * 0.5))
		topos.append(Vector2(base + parede + 0.25, w * 0.33 + 0.1))
	# Casa Azul (cenário do Blender), Centro dos Monstros e moinho.
	caixas.append(Vector4(0.0, -1.0, 3.9, 3.0))
	topos.append(Vector2(Relief.height(0.0, 1.0) + 3.1, 1.9))
	var centro: Vector2 = Relief.CENTRO_MONSTROS[0]
	caixas.append(Vector4(centro.x, centro.y, 3.55, 4.05))
	topos.append(Vector2(float(Relief.CENTRO_MONSTROS[2]) + 4.6, 0.0))
	caixas.append(Vector4(Relief.MILL.x, Relief.MILL.y, 2.4, 2.4))
	topos.append(Vector2(Relief.height(Relief.MILL.x, -Relief.MILL.y) + 6.0, 0.0))
	for m: ShaderMaterial in materiais:
		m.set_shader_parameter("altura_chao", ALTURA_CHAO)
		m.set_shader_parameter("num_telhados", caixas.size())
		m.set_shader_parameter("telhados", caixas)
		m.set_shader_parameter("topos", topos)


func _atualizar_particulas() -> void:
	var camera := get_viewport().get_camera_3d()
	var ativo := chuva > 0.003
	_gotas.emitting = ativo
	_respingos.emitting = ativo and chuva > 0.05
	if camera:
		_gotas.global_position = camera.global_position
		_respingos.global_position = camera.global_position
	_gotas.amount_ratio = clampf(chuva, 0.0, 1.0)
	_respingos.amount_ratio = clampf(chuva * 1.1, 0.0, 1.0)

	var vento := _direcao_vento() * (0.5 + vento_nas_gotas * pow(chuva, 1.4)) * (1.0 + _rajada * 0.5)
	_mat_gotas.set_shader_parameter("vento", vento)
	_mat_gotas.set_shader_parameter("velocidade", lerpf(8.0, 11.5, chuva))

	var noite: float = _ciclo.noite if _ciclo else 0.0
	var cor := Color(0.80, 0.84, 0.90).lerp(Color(0.44, 0.50, 0.62), noite).lerp(Color(0.92, 0.95, 1.0), relampago)
	_mat_gota.set_shader_parameter("cor", Color(cor, lerpf(0.42, 0.55, chuva) * lerpf(1.0, 0.8, noite) + relampago * 0.25))
	_mat_gota.set_shader_parameter("comprimento", lerpf(0.75, 1.15, chuva))
	_mat_respingo.set_shader_parameter("cor", Color(cor, lerpf(0.75, 0.55, noite) + relampago * 0.25))

	# Folhas: nascem contra o vento, à frente da câmera, e são levadas por ele.
	var tempestade := smoothstep(0.55, 1.0, chuva)
	_folhas.emitting = tempestade > 0.01
	_folhas.amount_ratio = tempestade
	if camera:
		var d := _direcao_vento()
		_folhas.global_position = camera.global_position - Vector3(d.x, 0.0, d.y) * 14.0 + Vector3(0.0, 1.5, 0.0)
	var pm := _folhas.process_material as ParticleProcessMaterial
	pm.direction = Vector3(_direcao_vento().x, 0.15, _direcao_vento().y)
	pm.initial_velocity_min = 7.0 + _rajada * 5.0
	pm.initial_velocity_max = 13.0 + _rajada * 7.0


func _criar_folhas() -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16.0, 3.0, 16.0)
	pm.spread = 25.0
	pm.gravity = Vector3(0.0, -1.2, 0.0)
	pm.damping_min = 0.5
	pm.damping_max = 1.5
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 3.0
	pm.turbulence_noise_scale = 4.0
	pm.turbulence_influence_min = 0.15
	pm.turbulence_influence_max = 0.35
	pm.angular_velocity_min = -540.0
	pm.angular_velocity_max = 540.0
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var cores := Gradient.new()
	cores.set_color(0, Color(0.30, 0.48, 0.16))
	cores.set_color(1, Color(0.62, 0.58, 0.22))
	cores.add_point(0.5, Color(0.45, 0.60, 0.20))
	var rampa := GradientTexture1D.new()
	rampa.gradient = cores
	pm.color_initial_ramp = rampa
	var material := StandardMaterial3D.new()
	material.albedo_texture = FOLHA
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.4
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.9
	var placa := QuadMesh.new()
	placa.size = Vector2(0.09, 0.09)
	placa.material = material
	_folhas = GPUParticles3D.new()
	_folhas.name = "Folhas ao vento"
	_folhas.amount = folhas_voando
	_folhas.lifetime = 4.0
	_folhas.local_coords = false
	_folhas.process_material = pm
	_folhas.draw_pass_1 = placa
	_folhas.visibility_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 40, 120))
	_folhas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_folhas)


func _direcao_vento() -> Vector2:
	return Vector2(0.85, 0.53)


func _atualizar_vento(delta: float) -> void:
	# Rajadas irregulares durante a tempestade; as plantas usam o mesmo vento.
	var t := Time.get_ticks_msec() * 0.001
	var alvo := (sin(t * 0.37) * 0.5 + sin(t * 0.91 + 1.7) * 0.3 + sin(t * 2.3) * 0.2) * smoothstep(0.4, 1.0, chuva)
	_rajada = lerpf(_rajada, maxf(alvo, 0.0), clampf(delta * 1.5, 0.0, 1.0))
	var tempestade := smoothstep(0.3, 1.0, chuva)
	RenderingServer.global_shader_parameter_set("vento_forca", 1.0 + tempestade * vento_extra_tempestade + _rajada * forca_rajadas)
	RenderingServer.global_shader_parameter_set("vento_inclinacao", (tempestade + _rajada * 0.6) * inclinacao_tempestade)
	RenderingServer.global_shader_parameter_set("vento_direcao", _direcao_vento())


# ---------------------------------------------------------------------------
# Relâmpagos e trovões
# ---------------------------------------------------------------------------

func _atualizar_relampagos(delta: float) -> void:
	if fase == Fase.TEMPESTADE and chuva > 0.7:
		_proximo_relampago -= delta
		if _proximo_relampago <= 0.0:
			_disparar_relampago()
			_proximo_relampago = _rng.randf_range(6.0, 18.0)
	relampago = 0.0
	if _pulsos.size() > 0:
		_tempo_relampago += delta
		var fim := true
		for p in _pulsos:
			var dt := _tempo_relampago - p.x
			if dt >= 0.0:
				relampago = maxf(relampago, p.y * exp(-dt / 0.08))
			if dt < 0.4:
				fim = false
		if fim:
			_pulsos.clear()
	_luz_relampago.visible = relampago > 0.01
	_luz_relampago.light_energy = relampago * 2.4


func _disparar_relampago() -> void:
	var distancia := _rng.randf_range(250.0, 3200.0)
	var forca := clampf(1.25 - distancia / 3200.0, 0.25, 1.0)
	_pulsos.clear()
	_tempo_relampago = 0.0
	var t := 0.0
	for i in _rng.randi_range(2, 4):
		_pulsos.append(Vector2(t, forca * _rng.randf_range(0.5, 1.0) * (1.0 if i == 0 else 0.8)))
		t += _rng.randf_range(0.05, 0.16)
	var ang := _rng.randf() * TAU
	var dir := Vector3(cos(ang), _rng.randf_range(0.25, 0.6), sin(ang)).normalized()
	_luz_relampago.global_basis = Basis.looking_at(-dir, Vector3.UP)
	if _ciclo:
		_ciclo.dir_relampago = dir
	# O som viaja a ~343 m/s: o trovão chega depois do clarão.
	var nome := "perto" if distancia < 800.0 else ("medio" if distancia < 1900.0 else "longe")
	var volume := lerpf(0.0, -9.0, clampf(distancia / 3200.0, 0.0, 1.0))
	get_tree().create_timer(distancia / 343.0).timeout.connect(_tocar_trovao.bind(nome, volume))


func _tocar_trovao(nome: String, volume: float) -> void:
	for p in _trovoes:
		if not p.playing:
			p.stream = TROVOES[nome]
			p.volume_db = volume
			p.pitch_scale = _rng.randf_range(0.9, 1.08)
			p.play()
			return


# ---------------------------------------------------------------------------
# Som
# ---------------------------------------------------------------------------

func _criar_barramento() -> void:
	_indice_barramento = AudioServer.get_bus_index(barramento)
	if _indice_barramento < 0:
		AudioServer.add_bus()
		_indice_barramento = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_indice_barramento, barramento)
		var destino := &"Ambiente" if AudioServer.get_bus_index(&"Ambiente") >= 0 else &"Master"
		AudioServer.set_bus_send(_indice_barramento, destino)
	# Dentro de casa o som da chuva chega abafado.
	_abafador = AudioEffectLowPassFilter.new()
	_abafador.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(_indice_barramento, _abafador)


func _criar_sons() -> void:
	_som_leve = _novo_tocador(SOM_LEVE)
	_som_forte = _novo_tocador(SOM_FORTE)
	_som_vento = _novo_tocador(SOM_VENTO)
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.bus = barramento
		add_child(p)
		_trovoes.append(p)


func _novo_tocador(som: AudioStreamOggVorbis) -> AudioStreamPlayer:
	var copia := som.duplicate() as AudioStreamOggVorbis
	copia.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = copia
	p.bus = barramento
	p.volume_db = -80.0
	add_child(p)
	return p


func _atualizar_sons(delta: float) -> void:
	var leve := (1.0 - smoothstep(0.35, 0.85, chuva)) * smoothstep(0.0, 0.12, chuva)
	var forte := smoothstep(0.3, 0.9, chuva)
	_ajustar(_som_leve, leve * 0.9)
	_ajustar(_som_forte, forte)
	# Uivo do vento: aparece na tempestade e cresce nas rajadas.
	_ajustar(_som_vento, smoothstep(0.5, 1.0, chuva) * (0.55 + 0.45 * _rajada))
	_coberto = move_toward(_coberto, 1.0 if _sob_teto else 0.0, delta * 3.0)
	_abafador.cutoff_hz = lerpf(20000.0, 650.0, _coberto)
	AudioServer.set_bus_volume_db(_indice_barramento, lerpf(0.0, -7.0, _coberto))


func _ajustar(p: AudioStreamPlayer, ganho: float) -> void:
	if ganho > 0.002:
		p.volume_db = linear_to_db(ganho)
		if not p.playing:
			p.play(_rng.randf() * 20.0)
	elif p.playing:
		p.stop()


func _physics_process(_delta: float) -> void:
	_sob_teto = _camera_coberta()


func _camera_coberta() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null or chuva <= 0.0:
		return false
	var espaco := get_world_3d().direct_space_state
	var origem := camera.global_position
	var consulta := PhysicsRayQueryParameters3D.create(origem, origem + Vector3.UP * 20.0)
	return not espaco.intersect_ray(consulta).is_empty()
