@tool
extends Node3D

func _process(delta: float) -> void:
	if not Engine.is_editor_hint():
		rotation.z -= delta * 0.47
