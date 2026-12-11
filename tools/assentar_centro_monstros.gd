extends SceneTree
## Aplaina o terreno sob o Centro dos Monstros e tira a grama que ficaria dentro dele.
## Uso: godot --headless --script res://tools/assentar_centro_monstros.gd
## Refaz só a área do prédio com a mesma regra de relevo.gd (Relief.height), sem refazer o resto.

const Relief = preload("res://tools/relevo.gd")
const DATA := "res://terrain"
const RAIO := 9.0

func _initialize() -> void:
	call_deferred("_assentar")

func _assentar() -> void:
	var cena := (load("res://vale.tscn") as PackedScene).instantiate()
	root.add_child(cena)
	var terrain := cena.get_node("Relevo") as Terrain3D
	await process_frame
	var centro: Vector2 = Relief.CENTRO_MONSTROS[0]
	var tamanho: Vector2 = Relief.CENTRO_MONSTROS[1]
	var alterados := 0
	var x := centro.x - tamanho.x * 0.5 - RAIO
	while x <= centro.x + tamanho.x * 0.5 + RAIO:
		var z := centro.y - tamanho.y * 0.5 - RAIO
		while z <= centro.y + tamanho.y * 0.5 + RAIO:
			var p := Vector3(x, 0.0, z)
			var novo := Relief.height(x, -z)
			if absf(terrain.data.get_height(p) - novo) > 0.0005:
				terrain.data.set_height(p, novo)
				alterados += 1
			z += Relief.SPACING
		x += Relief.SPACING
	print("Vértices ajustados: ", alterados)

	# Grama: remove dentro do prédio e reassenta a de volta no chão novo.
	var removidas := 0
	var reassentadas := 0
	for loc in terrain.data.get_region_locations():
		var regiao: Terrain3DRegion = terrain.data.get_region(loc)
		var instancias: Dictionary = regiao.instances
		var origem := Vector3(loc.x, 0, loc.y) * float(terrain.region_size) * terrain.vertex_spacing
		for malha in instancias.keys():
			var celulas: Dictionary = instancias[malha]
			for celula in celulas.keys():
				var dados: Array = celulas[celula]
				var transformacoes: Array = dados[0]
				var cores: PackedColorArray = dados[1]
				var novas: Array[Transform3D] = []
				var novas_cores := PackedColorArray()
				var mudou := false
				for i in transformacoes.size():
					var t: Transform3D = transformacoes[i]
					var g := origem + t.origin
					var dentro := (Vector2(g.x, g.z) - centro).abs() - tamanho * 0.5
					if maxf(dentro.x, dentro.y) < 0.4:
						removidas += 1
						mudou = true
						continue
					if maxf(dentro.x, dentro.y) < RAIO:
						var h := terrain.data.get_height(Vector3(g.x, 0.0, g.z)) - 0.008
						if absf(h - g.y) > 0.002:
							t.origin.y = h - origem.y
							reassentadas += 1
							mudou = true
					novas.append(t)
					novas_cores.append(cores[i] if i < cores.size() else Color.WHITE)
				if mudou:
					celulas[celula] = [novas, novas_cores, true]
		regiao.instances = instancias
		regiao.calc_height_range()
		regiao.modified = true
	print("Grama removida: ", removidas, "  reassentada: ", reassentadas)
	terrain.data.update_maps()
	terrain.data.save_directory(DATA)
	print("Terreno salvo em ", DATA)
	quit()
