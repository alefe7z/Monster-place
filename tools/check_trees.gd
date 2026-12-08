extends SceneTree
func _initialize() -> void: call_deferred("check")
func check() -> void:
 var world := (load("res://vale.tscn") as PackedScene).instantiate()
 root.add_child(world)
 var grove := world.get_node("Vilarejo/Pomar e árvores do ribeirão")
 for node in grove.get_children():
  if node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
   var mesh: Mesh = node.multimesh.mesh
   var info := []
   for i in mesh.get_surface_count():
    var mat: Material = mesh.surface_get_material(i)
    info.append([mesh.surface_get_name(i),mat.get_class() if mat else "none",mat.albedo_texture.resource_path if mat is StandardMaterial3D and mat.albedo_texture else "",mat.transparency if mat is StandardMaterial3D else -1, mat.albedo_color if mat is StandardMaterial3D else null])
   print(node.name,": ",info," aabb=",mesh.get_aabb())
 quit()
