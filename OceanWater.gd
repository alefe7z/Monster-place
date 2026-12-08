@tool
extends MeshInstance3D
class_name OceanWater

## Controlador do material de rio. Preserva a malha curva e seus UVs.
const WATER_SHADER := preload("res://river_water.gdshader")
const Relief := preload("res://tools/relevo.gd")

@export_group("Correnteza")
@export var use_uv_flow := true
@export var flow_direction := Vector2(0.0, 1.0)
@export_range(0.0, 5.0) var flow_speed := 0.8
@export var uv_scale := 10.0
@export var time_scale := 1.0

@export_group("Superfície")
@export_range(0.0, 0.5) var wave_height := 0.025
@export_range(0.0, 3.0) var ripple_strength := 0.55
@export_range(0.0, 0.1) var refraction := 0.02
@export_range(0.0, 1.0) var roughness := 0.06

@export_group("Cores e margens")
@export var shallow_color := Color(0.38, 0.82, 0.88)
@export var deep_color := Color(0.06, 0.34, 0.60)
@export_range(0.05, 10.0) var depth_distance := 1.2
@export_range(0.0, 1.0) var clarity := 0.42
@export_range(0.0, 2.0) var foam_width := 0.30
@export_range(0.0, 1.0) var foam_streaks := 0.18
@export var river_half_width := 3.0
@export var sky_tint := Color(0.75, 0.92, 1.0)
@export_range(0.01, 0.5) var edge_fade := 0.08
@export_range(0.0, 1.0) var foam_lines := 0.65
@export_range(0.0, 1.0) var specular_value := 0.55
@export_range(0.05, 5.0) var ripple_scale := 0.85

var _material: ShaderMaterial
var _time := 0.0

func _ready() -> void:
    _material = ShaderMaterial.new()
    _material.shader = WATER_SHADER
    material_override = _material
    extra_cull_margin = 0.25
    _apply()

func _process(delta: float) -> void:
    _time += delta * time_scale
    if _material:
        _material.set_shader_parameter("wave_time", _time)

func _apply() -> void:
    if _material == null:
        return
    var parametros := {
        "use_uv_flow": use_uv_flow,
        "flow_direction": flow_direction,
        "flow_speed": flow_speed,
        "uv_scale": uv_scale,
        "wave_height": wave_height,
        "ripple_strength": ripple_strength,
        "refraction_strength": refraction,
        "roughness_value": roughness,
        "shallow_color": shallow_color,
        "deep_color": deep_color,
        "depth_distance": depth_distance,
        "clarity": clarity,
        "foam_width": foam_width,
        "foam_streaks": foam_streaks,
        "river_half_width": river_half_width,
        "sky_tint": sky_tint,
        "edge_fade": edge_fade,
        "foam_lines": foam_lines,
        "specular_value": specular_value,
        "ripple_scale": ripple_scale,
    }
    for chave in parametros:
        _material.set_shader_parameter(chave, parametros[chave])

func get_displacement(p: Vector2) -> Vector3:
    var center := Relief.river_x(p.y)
    var across := clampf((p.x - center) / (2.0 * river_half_width) + 0.5, 0.0, 1.0)
    var shore := absf(across * 2.0 - 1.0)
    var edge := 1.0 - smoothstep(0.70, 0.98, shore)
    var along := p.y if use_uv_flow else p.dot(flow_direction.normalized())
    var transverse := across * uv_scale if use_uv_flow else p.dot(Vector2(-flow_direction.y, flow_direction.x))
    var height := (sin(along * 1.3 - _time * flow_speed * 2.5) * 0.6
        + sin(along * 0.7 + transverse * 1.9 - _time * flow_speed * 1.7) * 0.4) * wave_height * edge
    return Vector3(0.0, height, 0.0)

func get_height(world_position: Vector3) -> float:
    return Relief.water_y(world_position.z) + get_displacement(Vector2(world_position.x, world_position.z)).y
