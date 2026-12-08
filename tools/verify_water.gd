extends SceneTree
func _initialize() -> void:
    call_deferred("check")
func check() -> void:
    var world := (load("res://vale.tscn") as PackedScene).instantiate()
    root.add_child(world)
    var river := world.get_node("Vilarejo/Ribeirão") as OceanWater
    assert(river != null and river.mesh is ArrayMesh)
    assert(river.material_override is ShaderMaterial)
    var sample := Vector3(17.4, 0.0, 11.25)
    var height := river.get_height(sample)
    assert(is_finite(height) and absf(height - river.Relief.water_y(sample.z)) < 0.2)
    river._process(0.25)
    assert(river.get_displacement(Vector2(sample.x, sample.z)).length() > 0.0)
    print("WATER_OK: malha curva, ondas, material e altura CPU")
    quit()
