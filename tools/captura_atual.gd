extends SceneTree
func _initialize() -> void:
    call_deferred("capturar")
func capturar() -> void:
    var mundo := (load("res://vale.tscn") as PackedScene).instantiate() as Node3D
    root.add_child(mundo)
    var camera := mundo.get_node("Vista") as Camera3D
    camera.position = Vector3(28.0, 18.0, 31.0)
    camera.look_at(Vector3(17.0, -0.2, 10.0))
    mundo.get_node("Relevo").set_camera(camera)
    await RenderingServer.frame_post_draw
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("/workspace/work/rio_gerstner.png")
    print("CAPTURA_OK")
    quit()
