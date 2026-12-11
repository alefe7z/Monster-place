extends SceneTree
## Uso: godot --headless --script res://tools/assar_altura_chao.gd  (rode depois de mudar o relevo)
# Gera vegetacao/altura_chao.res: altura do terreno a cada 1 m, de -128 a +128 em X e Z.
func _initialize() -> void:
	call_deferred("assar")
func assar() -> void:
	var mundo := (load("res://vale.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mundo)
	await process_frame
	var terreno = mundo.get_node("Relevo")
	var Relief = load("res://tools/relevo.gd")
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RF)
	var falhas := 0
	var maxdif := 0.0
	for j in n:
		for i in n:
			var x := -128.0 + i + 0.5
			var z := -128.0 + j + 0.5
			var h: float = terreno.data.get_height(Vector3(x, 0, z))
			if is_nan(h) or absf(h) > 1000.0:
				h = Relief.height(x, -z)
				falhas += 1
			else:
				maxdif = maxf(maxdif, absf(h - Relief.height(x, -z)))
			img.set_pixel(i, j, Color(h, 0, 0))
	var tex := ImageTexture.create_from_image(img)
	print("SALVO ", ResourceSaver.save(tex, "res://vegetacao/altura_chao.res"), " falhas=", falhas, " maior diferenca terreno x relevo=", maxdif)
	OS.kill(OS.get_process_id())
