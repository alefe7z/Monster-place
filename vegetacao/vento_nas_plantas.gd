extends Node
## Faz toda a vegetação que ainda não balançava reagir ao vento.
##
## Troca o material de cada planta por vento_plantas.gdshader, copiando cor, textura,
## recorte e cor por vértice do material original: o visual fica igual, só ganha movimento.
##
## Recebem vento automaticamente:
##  - a vegetação da cena do Blender (copas, troncos e flores do jardim da Casa Azul);
##  - as árvores da praça, as flores silvestres e as mudas das lavouras;
##  - qualquer MeshInstance3D ou MultiMeshInstance3D colocado no grupo "planta".
## As árvores e moitas do bosque e a grama do Terrain3D já têm vento próprio.
## A força geral é o global vento_forca (Configurações do Projeto > Globais do Shader).

const SHADER_OPACO := preload("res://vegetacao/vento_plantas.gdshader")
const SHADER_RECORTE := preload("res://vegetacao/vento_plantas_recorte.gdshader")
const ALTURA_CHAO := preload("res://vegetacao/altura_chao.res")

@export var cenario_blender: NodePath = ^"../CenarioBlender"
@export var vilarejo: NodePath = ^"../Vilarejo"

@export_group("Árvores")
@export var altura_arvore: float = 3.5
@export var amplitude_arvore: float = 0.12
@export var detalhe_arvore: float = 0.03

@export_group("Flores e mudas")
@export var altura_flor: float = 0.25
@export var amplitude_flor: float = 0.04
@export var detalhe_flor: float = 0.012

var plantas_com_vento := 0
var _convertidos := {}


func _ready() -> void:
	var cena := get_node_or_null(cenario_blender)
	if cena:
		for malha in cena.find_children("*", "MeshInstance3D", true, false):
			_vento_por_superficie(malha as MeshInstance3D)

	var vila := get_node_or_null(vilarejo)
	if vila:
		for no in vila.find_children("Árvore da praça*", "MeshInstance3D", true, false):
			_vento_por_superficie(no as MeshInstance3D, true)
		for no in vila.find_children("Flores silvestres*", "MeshInstance3D", true, false):
			_vento_no_material_override(no as GeometryInstance3D, false)
		var mudas := vila.get_node_or_null("Lavouras em fileiras/Mudas") as GeometryInstance3D
		if mudas:
			_vento_no_material_override(mudas, false)

	for no in get_tree().get_nodes_in_group("planta"):
		if no is MeshInstance3D and (no as MeshInstance3D).material_override == null:
			_vento_por_superficie(no as MeshInstance3D, true)
		elif no is GeometryInstance3D:
			_vento_no_material_override(no as GeometryInstance3D, true)


func _vento_por_superficie(malha: MeshInstance3D, forcar_arvore := false) -> void:
	if malha.mesh == null:
		return
	var mudou := false
	for s in malha.mesh.get_surface_count():
		if malha.get_surface_override_material(s) != null and not forcar_arvore:
			continue  # já trocado por outro sistema (ex.: janelas acesas)
		var original := malha.mesh.surface_get_material(s) as BaseMaterial3D
		if original == null:
			continue
		var nome := original.resource_name
		var arvore := forcar_arvore or nome.begins_with("Folhas") or nome.begins_with("Troncos")
		var flor := nome.begins_with("Flores")
		if not (arvore or flor):
			continue
		malha.set_surface_override_material(s, _material_com_vento(original, arvore))
		mudou = true
	if mudou:
		malha.extra_cull_margin = maxf(malha.extra_cull_margin, 0.5)
		plantas_com_vento += 1


func _vento_no_material_override(no: GeometryInstance3D, arvore: bool) -> void:
	var original := no.material_override as BaseMaterial3D
	if original == null:
		return
	no.material_override = _material_com_vento(original, arvore)
	no.extra_cull_margin = maxf(no.extra_cull_margin, 0.3)
	plantas_com_vento += 1


func _material_com_vento(original: BaseMaterial3D, arvore: bool) -> ShaderMaterial:
	var chave := [original, arvore]
	if _convertidos.has(chave):
		return _convertidos[chave]
	var recorte := original.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var material := ShaderMaterial.new()
	material.shader = SHADER_RECORTE if recorte else SHADER_OPACO
	material.set_shader_parameter("cor_base", original.albedo_color)
	material.set_shader_parameter("usar_textura", original.albedo_texture != null)
	if original.albedo_texture:
		material.set_shader_parameter("textura", original.albedo_texture)
	material.set_shader_parameter("usar_cor_vertice", original.vertex_color_use_as_albedo)
	material.set_shader_parameter("escala_uv", Vector2(original.uv1_scale.x, original.uv1_scale.y))
	material.set_shader_parameter("rugosidade", original.roughness)
	material.set_shader_parameter("corte_alpha", original.alpha_scissor_threshold)
	material.set_shader_parameter("altura_chao", ALTURA_CHAO)
	material.set_shader_parameter("altura_planta", altura_arvore if arvore else altura_flor)
	material.set_shader_parameter("amplitude", amplitude_arvore if arvore else amplitude_flor)
	material.set_shader_parameter("detalhe", detalhe_arvore if arvore else detalhe_flor)
	_convertidos[chave] = material
	return material
