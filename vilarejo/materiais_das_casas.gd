@tool
extends Node
## Dá textura realista às casas do vilarejo, sem mudar as cores escolhidas.
##
## Troca o material liso de cada peça por vilarejo/casa_material.gdshader:
##  - paredes e empenas: reboco pintado com manchas, escorridos e sujeira no pé;
##  - telhado: telhas de barro curvas em fileiras, com variação de cor e musgo;
##  - fundação e soleira: pedra; chaminé: tijolos; porta e testeiras: tábuas de madeira.
## As janelas (vidro) continuam com o material que o ciclo de dia e noite acende.
## Funciona no editor e no jogo. Para voltar ao visual liso, desligue "ativo".

const SHADER := preload("res://vilarejo/casa_material.gdshader")
const Relief := preload("res://tools/relevo.gd")

@export var vilarejo: NodePath = ^"../Vilarejo"
@export var ativo: bool = true:
	set(valor):
		ativo = valor
		if is_inside_tree():
			_aplicar()
## 0 = casas novas, 1 = bem gastas (sujeira, musgo e escorridos).
@export_range(0.0, 1.0) var desgaste: float = 0.6:
	set(valor):
		desgaste = valor
		for m in _criados:
			m.set_shader_parameter("desgaste", valor)

# Peça -> tipo de material do shader (0 reboco, 1 telha, 2 pedra, 3 tijolo, 4 madeira).
const TIPOS := {
	"Paredes": 0, "Empena": 0, "Revestimento": 0, "Cumeeira": 0,
	"Caixilho": 0, "Travessa": 0, "Montante": 0, "Peitoril": 0,
	"Telhado": 1,
	"Fundação": 2, "Soleira": 2,
	"Chaminé": 3,
	"Porta": 4, "Testeira": 4,
}

var _originais := {}
var _criados: Array[ShaderMaterial] = []

func _ready() -> void:
	_aplicar()

func _aplicar() -> void:
	var vila := get_node_or_null(vilarejo)
	if vila == null:
		return
	var nomes := {}
	for casa in Relief.HOUSES:
		nomes[String(casa[3]).validate_node_name()] = true
	_criados.clear()
	for casa in vila.get_children():
		if not nomes.has(String(casa.name)):
			continue
		var cache := {}
		for peca in casa.get_children():
			if not peca is MeshInstance3D:
				continue
			var base := String(peca.name).rstrip("0123456789")
			if base == "Fileira da cobertura":
				# As fileiras de telhas agora estão no próprio telhado.
				peca.visible = not ativo
				continue
			if not TIPOS.has(base):
				continue
			if not _originais.has(peca):
				_originais[peca] = peca.material_override
			var original: Material = _originais[peca]
			if not ativo:
				peca.material_override = original
				continue
			var cor := Color.WHITE
			if original is StandardMaterial3D:
				cor = original.albedo_color
			var chave := "%s|%s" % [base, cor.to_html(false)]
			if not cache.has(chave):
				var m := ShaderMaterial.new()
				m.shader = SHADER
				m.set_shader_parameter("tipo", TIPOS[base])
				m.set_shader_parameter("cor", cor)
				m.set_shader_parameter("chao_y", (casa as Node3D).global_position.y)
				m.set_shader_parameter("desgaste", desgaste)
				cache[chave] = m
				_criados.append(m)
			peca.material_override = cache[chave]
