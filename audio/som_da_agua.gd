extends Node3D
## Som da água do Vale do Sol.
##
## O ribeirão usa um único som que acompanha o ponto do rio mais próximo da câmera:
## perto da margem fica alto, longe vai sumindo.
## Lagos, poços e fontes: qualquer MeshInstance3D no grupo "agua" ganha um som
## posicionado na borda mais próxima da câmera. A "Água da fonte" da praça entra
## nesse grupo automaticamente.

const Relief = preload("res://tools/relevo.gd")

@export var som: AudioStream = preload("res://audio/agua_rio.ogg")
@export var barramento: StringName = &"Ambiente"

@export_group("Ribeirão")
@export var tocar_rio: bool = true
@export var volume_rio_db: float = 0.0
## Distância (m) em que o rio toca no volume normal; mais perto fica mais alto.
@export var distancia_referencia_rio: float = 6.0
## Além desta distância (m) o rio não é mais ouvido.
@export var alcance_rio: float = 70.0

@export_group("Lagos e fontes (grupo \"agua\")")
@export var volume_lagos_db: float = -6.0
@export var distancia_referencia_lagos: float = 3.0
@export var alcance_lagos: float = 28.0
## Água pequena soa mais aguda que a do rio.
@export var tom_lagos: float = 1.12

@export_group("Cena")
@export var vilarejo: NodePath = ^"../Vilarejo"

var _rio: AudioStreamPlayer3D
var _lagos: Array[AudioStreamPlayer3D] = []
var _malhas_lagos: Array[MeshInstance3D] = []


func _ready() -> void:
	if som is AudioStreamOggVorbis:
		(som as AudioStreamOggVorbis).loop = true
	elif som is AudioStreamWAV:
		(som as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD

	var vila := get_node_or_null(vilarejo)
	if vila:
		var fonte := vila.get_node_or_null("Praça da Fonte/Água da fonte")
		if fonte and not fonte.is_in_group("agua"):
			fonte.add_to_group("agua")

	if tocar_rio:
		_rio = _novo_tocador("Som do ribeirão", volume_rio_db, distancia_referencia_rio, alcance_rio, 1.0)
	for agua in get_tree().get_nodes_in_group("agua"):
		if agua is MeshInstance3D:
			var nome := "Som de %s" % agua.name
			_lagos.append(_novo_tocador(nome, volume_lagos_db, distancia_referencia_lagos, alcance_lagos, tom_lagos))
			_malhas_lagos.append(agua)
	_atualizar_posicoes(true)


func _novo_tocador(nome: String, volume: float, referencia: float, alcance: float, tom: float) -> AudioStreamPlayer3D:
	var tocador := AudioStreamPlayer3D.new()
	tocador.name = nome
	tocador.stream = som
	tocador.bus = barramento
	tocador.volume_db = volume
	tocador.unit_size = referencia
	tocador.max_distance = alcance
	tocador.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	tocador.max_db = 3.0
	tocador.pitch_scale = tom
	tocador.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(tocador)
	# Cada fonte começa num ponto diferente do loop para os sons iguais não se reforçarem.
	var duracao := som.get_length() if som else 0.0
	tocador.play(randf() * duracao if duracao > 0.0 else 0.0)
	return tocador


func _process(delta: float) -> void:
	_atualizar_posicoes(false, delta)


func _atualizar_posicoes(imediato: bool, delta: float = 0.0) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var ouvinte := camera.global_position
	# Suaviza o movimento do som quando a câmera troca (Vista <-> Explorador).
	var suavizar := 1.0 if imediato else clampf(delta * 8.0, 0.0, 1.0)

	if _rio:
		_rio.global_position = _rio.global_position.lerp(ponto_mais_proximo_do_rio(ouvinte), suavizar)

	for i in _lagos.size():
		var malha := _malhas_lagos[i]
		if not is_instance_valid(malha):
			continue
		var caixa := malha.global_transform * malha.get_aabb()
		var p := ouvinte.clamp(caixa.position, caixa.end)
		p.y = caixa.end.y
		_lagos[i].global_position = _lagos[i].global_position.lerp(p, suavizar)


## Ponto da superfície do ribeirão mais próximo de uma posição.
static func ponto_mais_proximo_do_rio(posicao: Vector3) -> Vector3:
	var melhor_z := clampf(posicao.z, -69.0, 69.0)
	var melhor := INF
	# Busca grossa (1 m) e depois fina (5 cm) ao longo do curso do rio.
	for passo in [1.0, 0.05]:
		var centro := melhor_z
		var raio := 40.0 if passo == 1.0 else 1.0
		var z := maxf(centro - raio, -69.0)
		while z <= minf(centro + raio, 69.0):
			var q := Vector3(Relief.river_x(z), Relief.water_y(z), z)
			var d := q.distance_squared_to(posicao)
			if d < melhor:
				melhor = d
				melhor_z = z
			z += passo
	return Vector3(Relief.river_x(melhor_z), Relief.water_y(melhor_z) + 0.2, melhor_z)
