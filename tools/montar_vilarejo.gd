extends SceneTree

const Relief = preload("res://tools/relevo.gd")
const Water = preload("res://river_water.gdshader")
const Rotor = preload("res://vilarejo/pa_do_moinho.gd")
var village: Node3D
var materials := {}
var rng := RandomNumberGenerator.new()
var tree_locations: Array = []
var imported_stones: Array[PackedScene] = []

func _initialize() -> void:
	call_deferred("_build")

func _build() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("A montagem precisa do renderizador para salvar as transformações das lavouras e das árvores.")
		quit(1)
		return
	for name in ["rock1a", "rock2a", "rock3a", "rock4a", "rock5a", "rock6a", "rock7a", "stone_3"]:
		var resource := load("res://assets/rochas/%s.glb" % name) as PackedScene
		if resource == null:
			push_error("Importe as rochas GLB no editor antes de montar o vilarejo.")
			quit(1)
			return
		imported_stones.append(resource)
	rng.seed = 704
	village = Node3D.new()
	village.name = "Vilarejo"
	root.add_child(village)
	for entry in Relief.HOUSES:
		_house(entry)
	_plaza()
	_bridge()
	_mill()
	_water()
	_fields()
	_orchard()
	var packed := PackedScene.new()
	assert(packed.pack(village) == OK)
	assert(ResourceSaver.save(packed, "res://vilarejo/ruas_e_construcoes.tscn") == OK)
	_export_layout()
	print("Vilarejo salvo com ", village.get_child_count(), " grupos editáveis.")
	quit()

func _group(title: String, at := Vector3.ZERO, parent: Node3D = village) -> Node3D:
	var group := Node3D.new()
	_attach(parent, group, title, at)
	return group

func _attach(parent: Node3D, node: Node3D, title: String, position: Vector3) -> void:
	node.name = title.validate_node_name()
	parent.add_child(node, true)
	node.owner = village
	node.position = position

func _mat(html: String) -> StandardMaterial3D:
	if not materials.has(html):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(html)
		material.roughness = 0.88
		materials[html] = material
	return materials[html]

func _mesh(parent: Node3D, title: String, at: Vector3, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	_attach(parent, node, title, at)
	return node

func _box(parent: Node3D, title: String, at: Vector3, dimensions: Vector3, hex: String, collides := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var piece := _mesh(parent, title, at, mesh, _mat(hex))
	if collides:
		var body := StaticBody3D.new()
		_attach(piece, body, "Colisão", Vector3.ZERO)
		var shape := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = dimensions
		shape.shape = bounds
		_attach(body, shape, "Forma", Vector3.ZERO)
	return piece

func _cylinder(parent: Node3D, title: String, at: Vector3, r0: float, r1: float, height: float, hex: String) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.bottom_radius = r0
	shape.top_radius = r1
	shape.height = height
	shape.radial_segments = 13
	shape.rings = 1
	return _mesh(parent, title, at, shape, _mat(hex))

func _y(point: Vector2) -> float:
	return Relief.height(point.x, -point.y)

func _on_ground(point: Vector2, offset := 0.0) -> Vector3:
	return Vector3(point.x, _y(point) + offset, point.y)

func _house(entry: Array) -> void:
	var center: Vector2 = entry[0]
	var w: float = entry[1]
	var d: float = entry[2]
	var title: String = entry[3]
	var wall: String = entry[4]
	var roof: String = entry[5]
	var store := title == "Armazém"
	var house := _group(title, _on_ground(center))
	var wall_h := 2.62 if store else 2.33
	var rise := w * 0.33
	_box(house, "Fundação", Vector3(0, 0.08, 0), Vector3(w + 0.16, 0.22, d + 0.17), "#9d987c")
	_box(house, "Paredes", Vector3(0, wall_h * 0.5 + 0.12, 0), Vector3(w, wall_h, d), wall, true)
	var slope := atan2(rise, w * 0.5)
	for side in [-1, 1]:
		var roof_x: float = float(side) * (w + 0.56) * 0.25
		var length := sqrt(pow(w * 0.5 + 0.27, 2) + pow(rise + 0.18, 2))
		var slab := _box(house, "Telhado", Vector3(roof_x, wall_h + 0.27 + rise * 0.5, 0), Vector3(length, 0.16, d + 0.64), roof)
		slab.rotation.z = -float(side) * slope
		for row in range(1, 6):
			var t := float(row) / 6.0
			var tile := _box(house, "Fileira da cobertura", Vector3(float(side) * (w * 0.5 + 0.23) * t, wall_h + 0.35 + rise * (1.0 - t), 0), Vector3(0.07, 0.04, d + 0.64), Color(roof).lightened(0.045).to_html(false))
			tile.rotation.z = slab.rotation.z
		for end in [-1, 1]:
			var finish := _box(house, "Testeira", slab.position + Vector3(0, -0.015, float(end) * (d * 0.5 + 0.33)), Vector3(length, 0.13, 0.14), "#855044")
			finish.rotation.z = slab.rotation.z
	_box(house, "Cumeeira", Vector3(0, wall_h + rise + 0.31, 0), Vector3(0.19, 0.13, d + 0.67), roof)
	for sign_value in [-1, 1]:
		var z := float(sign_value) * d * 0.5
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var verts := [Vector3(-w * 0.5, wall_h + 0.10, z), Vector3(w * 0.5, wall_h + 0.10, z), Vector3(0, wall_h + rise + 0.20, z)]
		var winding := [0, 2, 1] if sign_value > 0 else [0, 1, 2]
		for i in winding:
			surface.add_vertex(verts[i])
		surface.generate_normals()
		_mesh(house, "Empena", Vector3.ZERO, surface.commit(), _mat(wall))
	var front := d * 0.5
	_box(house, "Porta", Vector3(0, 1.01, front + 0.04), Vector3(0.83, 1.78, 0.10), "#466778")
	_box(house, "Soleira", Vector3(0, 0.16, front + 0.29), Vector3(1.24, 0.24, 0.62), "#b6a98a")
	for k in range(1, 10):
		_box(house, "Revestimento", Vector3(0, 0.12 + k * wall_h / 10.0, front + 0.018), Vector3(w, 0.024, 0.029), Color(wall).darkened(0.15).to_html(false))
	for side in [-1, 1]:
		var window_x: float = float(side) * w * 0.29
		var glass_width := 1.50 if store else 0.92
		_window(house, Vector3(window_x, 1.40, front + 0.068), glass_width)
	_box(house, "Chaminé", Vector3(w * 0.20, wall_h + rise - 0.03, -d * 0.29), Vector3(0.42, 0.98, 0.48), "#9f7771")
	if store:
		for j in 14:
			var width := w / 14.0
			var stripe := "#bc5146" if j % 2 == 0 else "#e9c670"
			var awning := _box(house, "Toldo listrado", Vector3(-w / 2.0 + (j + 0.5) * width, 2.49, front + 0.55), Vector3(width, 0.10, 1.08), stripe)
			awning.rotation.x = 0.23
		var label := Label3D.new()
		label.text = "ARMAZÉM"
		label.font_size = 52
		label.pixel_size = 0.009
		label.modulate = Color("#fff0b9")
		label.outline_size = 7
		_attach(house, label, "Letreiro", Vector3(0, 3.04, front + 0.11))

func _window(house: Node3D, p: Vector3, width: float) -> void:
	_box(house, "Caixilho", p, Vector3(width + 0.14, 0.86, 0.11), "#f6edce")
	_box(house, "Vidro", p + Vector3(0, 0, 0.064), Vector3(width, 0.72, 0.033), "#40849d")
	_box(house, "Travessa", p + Vector3(0, 0, 0.089), Vector3(width, 0.045, 0.032), "#f5eccd")
	_box(house, "Montante", p + Vector3(0, 0, 0.095), Vector3(0.046, 0.74, 0.035), "#f5eccd")
	_box(house, "Peitoril", p + Vector3(0, -0.46, 0.037), Vector3(width + 0.21, 0.085, 0.21), "#f5eccd")

func _plaza() -> void:
	var plaza := _group("Praça da Fonte", _on_ground(Relief.PLAZA))
	_cylinder(plaza, "Base circular", Vector3(0, 0.16, 0), 1.17, 1.17, 0.31, "#a49d8b")
	_cylinder(plaza, "Borda de pedra", Vector3(0, 0.44, 0), 0.93, 1.01, 0.26, "#bcb39a")
	_cylinder(plaza, "Água da fonte", Vector3(0, 0.583, 0), 0.80, 0.80, 0.026, "#54a3ad")
	_cylinder(plaza, "Pedestal", Vector3(0, 0.83, 0), 0.26, 0.16, 0.54, "#c2b9a6")
	_cylinder(plaza, "Bacia superior", Vector3(0, 1.14, 0), 0.17, 0.37, 0.16, "#c2b9a6")
	for i in 16:
		var theta := TAU * float(i) / 16.0
		var around := Vector2(cos(theta), sin(theta)) * 2.45
		var p := Relief.PLAZA + around
		var stone := _box(plaza, "Pavimento", Vector3(around.x, _y(p) - plaza.position.y + 0.075, around.y), Vector3(0.76, 0.14, 0.39), "#c4ac87")
		stone.rotation.y = PI * 0.5 - theta

func _bridge() -> void:
	var river := Relief.river_x(Relief.BRIDGE_Z)
	var bridge := _group("Ponte do Ribeirão", Vector3(river, 0.0, Relief.BRIDGE_Z))
	var deck_y := 0.58
	_box(bridge, "Tabuleiro", Vector3(0, deck_y - 0.09, 0), Vector3(6.30, 0.18, 3.16), "#8f623b", true)
	for i in 21:
		_box(bridge, "Tábuas do piso", Vector3(-3.10 + i * 0.31, deck_y + 0.010, 0), Vector3(0.27, 0.05, 3.14), "#ba894f")
	for sign_value in [-1, 1]:
		var direction := float(sign_value)
		var end := Vector2(river + direction * 6.1, Relief.BRIDGE_Z)
		var end_height := _y(end) + 0.035
		var ramp := _box(bridge, "Acesso inclinado", Vector3(direction * 4.6, (deck_y + end_height) * 0.5 - 0.09, 0), Vector3(Vector2(3.0, deck_y - end_height).length(), 0.18, 3.07), "#b18e60", true)
		ramp.rotation.z = direction * atan2(end_height - deck_y, 3.0)
		var rail_z := direction * 1.55
		_box(bridge, "Guarda-corpo", Vector3(0, deck_y + 0.85, rail_z), Vector3(6.51, 0.11, 0.13), "#d2a36a", true)
		_box(bridge, "Travessa baixa", Vector3(0, deck_y + 0.28, rail_z), Vector3(6.47, 0.10, 0.11), "#b18551")
		for i in 11:
			_box(bridge, "Poste do guarda-corpo", Vector3(-3.1 + i * 0.62, deck_y + 0.45, rail_z), Vector3(0.10, 0.89, 0.10), "#a57546")

func _mill() -> void:
	var mill := _group("Moinho do Mirante", _on_ground(Relief.MILL))
	_cylinder(mill, "Embasamento", Vector3(0, 0.20, 0), 1.84, 1.82, 0.42, "#8c887a")
	_cylinder(mill, "Torre rebocada", Vector3(0, 2.80, 0), 1.66, 1.31, 5.09, "#eadbb0")
	_cylinder(mill, "Telhado cônico", Vector3(0, 6.21, 0), 1.68, 0.11, 1.83, "#9a5451")
	_box(mill, "Entrada da torre", Vector3(0, 0.94, 1.61), Vector3(0.77, 1.67, 0.15), "#70574a")
	_window(mill, Vector3(0.60, 2.37, 1.34), 0.44)
	var rotor := _group("Pás giratórias", Vector3(0, 4.06, 1.42), mill)
	rotor.set_script(Rotor)
	for i in 4:
		var arm := _group("Braço", Vector3.ZERO, rotor)
		arm.rotation.z = 0.32 + (PI / 2.0) * float(i)
		_box(arm, "Longarina", Vector3(0, 1.43, 0), Vector3(0.13, 2.86, 0.13), "#946d44")
		_box(arm, "Vela de madeira", Vector3(0.20, 1.91, 0), Vector3(0.38, 1.89, 0.08), "#eac478")
	_box(rotor, "Cubo", Vector3.ZERO, Vector3(0.36, 0.36, 0.33), "#795e4e")
	for i in 12:
		var theta := TAU * float(i) / 12.0
		var p := Relief.MILL + Vector2(cos(theta), sin(theta)) * 2.88
		var offset := _on_ground(p) - mill.position
		var stone := _box(mill, "Pedra do mirante", offset + Vector3(0, 0.04, 0), Vector3(0.74, 0.12, 0.46), "#b6ac86")
		stone.rotation.y = PI * 0.5 - theta

func _water() -> void:
	var row := SurfaceTool.new()
	row.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 256:
		var a := -72.0 + float(i) * 0.55
		var b := a + 0.55
		var left_a := _water_edge(a, -1.0)
		var right_a := _water_edge(a, 1.0)
		var left_b := _water_edge(b, -1.0)
		var right_b := _water_edge(b, 1.0)
		for vertex in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)]:
			var z := lerpf(a, b, vertex.y)
			var x := lerpf(lerpf(left_a, right_a, vertex.x), lerpf(left_b, right_b, vertex.x), vertex.y)
			row.set_uv(Vector2(vertex.x, z * 0.1))
			row.set_normal(Vector3.UP)
			row.add_vertex(Vector3(x, Relief.water_y(z), z))
	var shader := ShaderMaterial.new()
	shader.shader = Water
	var rio := _mesh(village, "Ribeirão", Vector3.ZERO, row.commit(), shader)
	rio.set_script(preload("res://OceanWater.gd"))

func _water_edge(z: float, direction: float) -> float:
	var center := Relief.river_x(z)
	var level := Relief.water_y(z)
	var low := 2.0
	var high := 5.15
	for i in 7:
		var distance := (low + high) * 0.5
		if Relief.height(center + distance * direction, -z) < level:
			low = distance
		else:
			high = distance
	return center + (high + 0.16) * direction

func _fields() -> void:
	var group := _group("Lavouras em fileiras")
	var soil := SurfaceTool.new()
	soil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plant_transforms: Array[Transform3D] = []
	var plant_colors := PackedColorArray()
	for index in Relief.FIELDS.size():
		var plot: Rect2 = Relief.FIELDS[index]
		var crop := [Color("#3f8a36"), Color("#5a9a3e"), Color("#74a84a"), Color("#6fa88a"), Color("#c7a940"), Color("#6e9a3c"), Color("#b9b04a"), Color("#3f8a5a")][index % 8] as Color
		# Terra arada cobrindo toda a lavoura, em malha de 0,5 m que acompanha o relevo.
		# Os sulcos são ondulações entre as fileiras (0,85 m).
		var nx := int(plot.size.x / 0.425)
		var nz := int(plot.size.y / 0.5)
		for i in nx:
			for j in nz:
				var c := [Vector2(i, j), Vector2(i + 1, j), Vector2(i, j + 1), Vector2(i + 1, j + 1)]
				for vi in [0, 1, 2, 2, 1, 3]:
					var g: Vector2 = c[vi]
					var p := plot.position + Vector2(g.x * plot.size.x / nx, g.y * plot.size.y / nz)
					var sulco := 0.09 * cos((p.x - plot.position.x) / 0.85 * TAU)
					soil.set_uv(p * 0.25)
					soil.set_normal(Vector3(sin((p.x - plot.position.x) / 0.85 * TAU) * 0.5, 1, 0).normalized())
					soil.add_vertex(_on_ground(p, 0.05 + sulco))
		for row in range(1, int(plot.size.x / 0.85)):
			var x := plot.position.x + 0.85 * row - 0.425
			for j in range(1, int(plot.size.y / 0.45)):
				var z := plot.position.y + float(j) * 0.45
				var plant := Vector2(x + rng.randf_range(-0.06, 0.06), z + rng.randf_range(-0.05, 0.05))
				var size := rng.randf_range(0.75, 1.25)
				var transform := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), _on_ground(plant, 0.12))
				plant_transforms.append(transform)
				plant_colors.append(crop.lightened(rng.randf_range(-0.08, 0.14)))
	var terra := StandardMaterial3D.new()
	terra.albedo_texture = load("res://assets/lavoura/terra.jpg")
	terra.albedo_color = Color(0.95, 0.85, 0.78)
	terra.roughness = 1.0
	soil.generate_tangents()
	_mesh(group, "Terra arada", Vector3.ZERO, soil.commit(), terra)
	_batch(group, "Mudas", _muda(), plant_transforms, plant_colors)

# Muda de hortaliça: roseta de folhas curvas (sem textura, barata para milhares de cópias).
func _muda() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var folhas := 7
	for k in folhas:
		var ang := float(k) / folhas * TAU + (0.3 if k % 2 else 0.0)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var lado := Vector3(-dir.z, 0, dir.x)
		var comp := 0.42 if k % 2 == 0 else 0.32
		var largura := 0.13
		var incl := 1.0 if k % 2 == 0 else 1.6
		# folha com 3 segmentos ao longo do comprimento, curvando para fora
		var pts: Array[Vector3] = []
		for t: float in [0.0, 0.35, 0.7, 1.0]:
			var w: float = largura * sin(PI * clampf(t, 0.0, 1.0)) + (0.015 if t == 0.0 else 0.0)
			var meio: Vector3 = dir * comp * t + Vector3.UP * comp * incl * t * (1.0 - 0.55 * t)
			pts.append(meio - lado * w)
			pts.append(meio + lado * w)
		for seg in 3:
			var i := seg * 2
			var tri := [pts[i], pts[i + 2], pts[i + 1], pts[i + 2], pts[i + 3], pts[i + 1]]
			for v in tri:
				var n := (Vector3.UP * 0.9 + dir * 0.3).normalized()
				st.set_normal(n)
				st.add_vertex(v)
	return st.commit()

func _batch(parent: Node3D, title: String, mesh: Mesh, transforms: Array[Transform3D], colors: PackedColorArray) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
		batch.set_instance_color(i, colors[i])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.93
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = material
	_attach(parent, node, title, Vector3.ZERO)

func _orchard() -> void:
	var forest := _group("Pomar e árvores do ribeirão")
	var leaves := SphereMesh.new()
	leaves.radius = 1.0
	leaves.height = 2.0
	leaves.radial_segments = 8
	leaves.rings = 4
	var transforms: Array[Transform3D] = []
	var colors := PackedColorArray()
	var palette := [Color("#164739"), Color("#186b22"), Color("#2e773b"), Color("#4a9139")]
	var points: Array[Vector2] = []
	for i in 150:
		var p := Vector2(rng.randf_range(-95.0, 95.0), rng.randf_range(-70.0, 60.0))
		if i % 3 == 0:
			p.y = rng.randf_range(-45.0, 43.0)
			p.x = Relief.river_x(p.y) + rng.randf_range(5.0, 12.0) * (-1.0 if i % 2 == 0 else 1.0)
		points.append(p)
	var bosques := [
		Vector2(-36, -13), Vector2(-17, -19), Vector2(6, -20), Vector2(7, -41),
		Vector2(32, -36), Vector2(49, -38), Vector2(47, -19), Vector2(54, -29),
		Vector2(-38, 24), Vector2(5, 34), Vector2(25, 34), Vector2(-38, -35), Vector2(-24, -43), Vector2(32, 18),
		# bosques novos, nas encostas e entre os sítios
		Vector2(-58, -20), Vector2(-62, 8), Vector2(-55, 30), Vector2(-70, -40), Vector2(-48, 42),
		Vector2(66, -8), Vector2(70, 20), Vector2(62, 36), Vector2(75, -35), Vector2(58, -48),
		Vector2(-10, 45), Vector2(18, 48), Vector2(-28, -55), Vector2(10, -55), Vector2(35, -52),
		Vector2(-80, 15), Vector2(85, 5), Vector2(-12, 30), Vector2(40, 44)
	]
	for center in bosques:
		var count := rng.randi_range(13, 19)
		var bearing := rng.randf() * TAU
		for i in count:
			var angle := bearing + i * 2.39996
			var distance := sqrt(float(i) / count) * rng.randf_range(3.0, 5.3)
			points.append(center + Vector2.from_angle(angle) * distance)
	# Árvores do pacote (assets/arvores/*.res): malhas com base na origem e 1 m de altura.
	# [arquivo, altura mínima, altura máxima, peso no sorteio]
	var especies := [
		["oak", 5.0, 7.5, 4], ["beech", 5.5, 8.0, 3], ["walnut", 4.5, 6.5, 2], ["hornbeam", 4.0, 6.0, 3],
		["plane", 6.0, 8.5, 1], ["birch", 5.0, 7.0, 2], ["poplar", 7.0, 9.5, 1],
		["fruit_tree", 3.0, 4.2, 2], ["hazel", 1.8, 2.8, 2], ["bush", 1.0, 1.8, 3],
	]
	var verdes := [Color("#1f5a2e"), Color("#2a6f2c"), Color("#3c8a35"), Color("#255f45"), Color("#4f9a3a")]
	var por_especie := {}
	for e in especies + [["willow", 0, 0, 0]]:
		por_especie[e[0]] = [[], PackedColorArray()]
	var total_peso := 0
	for e in especies:
		total_peso += e[3]
	for p in points:
		if (absf(p.x) < 7.0 and absf(p.y) < 9.0) or Relief.under_house(p.x, -p.y) or Relief.road_mask(p.x, -p.y) > 0.09 or p.distance_to(Relief.PLAZA) < 5.3:
			continue
		tree_locations.append([p.x, p.y])
		var escolha: Array = especies[0]
		var perto_do_rio := absf(p.x - Relief.river_x(p.y)) < 9.0 and absf(p.y) < 60.0
		if perto_do_rio and rng.randf() < 0.35:
			escolha = ["willow", 4.5, 6.5, 0]
		else:
			var sorteio := rng.randi_range(1, total_peso)
			for e in especies:
				sorteio -= e[3]
				if sorteio <= 0:
					escolha = e
					break
		var altura := rng.randf_range(escolha[1], escolha[2])
		var largura := altura * rng.randf_range(0.9, 1.15)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(largura, altura, largura))
		var lista: Array = por_especie[escolha[0]]
		lista[0].append(Transform3D(basis, _on_ground(p, -0.05)))
		var tom: Color = verdes[rng.randi_range(0, verdes.size() - 1)]
		lista[1].append(tom.lightened(rng.randf_range(-0.05, 0.12)))
	for nome in por_especie:
		var dados: Array = por_especie[nome]
		if dados[0].size() > 0:
			_batch_arvore(forest, "Árvores - " + nome, nome, dados[0], dados[1])
	# Moitas: arbustos baixos em tufos, na beira das estradas, cercas e bosques.
	var moitas: Array = []
	var cores_moita := PackedColorArray()
	var nomes_moita := ["bush", "hazel"]
	var moitas_por := {"bush": [[], PackedColorArray()], "hazel": [[], PackedColorArray()]}
	for k in 140:
		var centro := Vector2(rng.randf_range(-85.0, 85.0), rng.randf_range(-60.0, 55.0))
		if k % 3 == 0 and points.size() > 0:
			centro = points[rng.randi_range(0, points.size() - 1)] + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
		for j in rng.randi_range(2, 5):
			var q := centro + Vector2(rng.randf_range(-2.2, 2.2), rng.randf_range(-2.2, 2.2))
			if Relief.under_house(q.x, -q.y) or Relief.road_mask(q.x, -q.y) > 0.05 or q.distance_to(Relief.PLAZA) < 5.0 or (absf(q.x) < 7.0 and absf(q.y) < 9.0):
				continue
			var nome: String = nomes_moita[rng.randi_range(0, 1)]
			var h := rng.randf_range(0.7, 1.4) * (1.5 if nome == "hazel" else 1.0)
			var bas := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h * 1.3, h, h * 1.3))
			moitas_por[nome][0].append(Transform3D(bas, _on_ground(q, -0.05)))
			var tom: Color = verdes[rng.randi_range(0, verdes.size() - 1)]
			moitas_por[nome][1].append(tom.lightened(rng.randf_range(0.0, 0.18)))
	for nome in moitas_por:
		if moitas_por[nome][0].size() > 0:
			_batch_arvore(forest, "Moitas - " + nome, nome, moitas_por[nome][0], moitas_por[nome][1])
	# Árvores de destaque (Urban Tree): poucas, pois a malha é pesada.
	var urbana := (load("res://assets/arvores/urbana.res") as ArrayMesh).duplicate() as ArrayMesh
	var folhagem := StandardMaterial3D.new()
	folhagem.albedo_texture = load("res://assets/arvores/urbana_folhagem.png")
	folhagem.albedo_color = Color(0.85, 1.0, 0.8)
	folhagem.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	folhagem.alpha_scissor_threshold = 0.5
	folhagem.cull_mode = BaseMaterial3D.CULL_DISABLED
	folhagem.backlight_enabled = true
	folhagem.backlight = Color(0.25, 0.35, 0.1)
	var tronco := StandardMaterial3D.new()
	tronco.albedo_texture = load("res://assets/arvores/urbana_tronco.jpg")
	urbana.surface_set_material(0, folhagem)
	urbana.surface_set_material(1, tronco)
	for ponto in [Relief.PLAZA + Vector2(6.5, 2.0), Relief.PLAZA + Vector2(-6.0, -3.5), Vector2(-14, 4), Vector2(20, -2)]:
		if Relief.under_house(ponto.x, -ponto.y) or Relief.road_mask(ponto.x, -ponto.y) > 0.09:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = urbana
		mi.scale = Vector3.ONE * rng.randf_range(6.0, 7.5)
		mi.rotation.y = rng.randf() * TAU
		_attach(forest, mi, "Árvore da praça", _on_ground(ponto, -0.05))
	_roadside_details(forest)

func _batch_arvore(parent: Node3D, title: String, nome: String, transforms: Array, colors: PackedColorArray) -> void:
	var fonte := load("res://assets/arvores/%s.res" % nome) as ArrayMesh
	var mesh := fonte.duplicate() as ArrayMesh
	for s in mesh.get_surface_count():
		var original := mesh.surface_get_material(s) as BaseMaterial3D
		var mat := StandardMaterial3D.new()
		if original:
			mat.albedo_texture = original.albedo_texture
			mat.normal_enabled = original.normal_enabled
			mat.normal_texture = original.normal_texture
		var folha := original != null and original.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		if folha:
			# Textura das folhas é cinza: a cor vem da instância (paleta do vale).
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.5
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.vertex_color_use_as_albedo = true
			mat.albedo_color = Color(1.25, 1.25, 1.2)
			mat.roughness = 0.9
			mat.backlight_enabled = true
			mat.backlight = Color(0.25, 0.35, 0.1)
		else:
			mat.albedo_color = Color("#8a6a48")
			mat.roughness = 1.0
		mesh.surface_set_material(s, mat)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
		batch.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	_attach(parent, node, title, Vector3.ZERO)

func _roadside_details(group: Node3D) -> void:
	for center in [Vector2(-11, 7), Vector2(3, 9), Vector2(29, 13), Vector2(42, -25), Vector2(-29, 12)]:
		for i in 13:
			var point: Vector2 = center + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-0.7, 0.7))
			if Relief.road_mask(point.x, -point.y) > 0.15 or Relief.under_house(point.x, -point.y):
				continue
			var color := "#e8cf61" if i % 2 == 0 else "#f1b4ad"
			_cylinder(group, "Flores silvestres", _on_ground(point, 0.14), 0.065, 0.115, 0.22, color)
	var stones := [
		Vector2(-33, -17), Vector2(-17, 12), Vector2(10, 18), Vector2(29, 2),
		Vector2(45, -22), Vector2(-27, 14), Vector2(32, -26), Vector2(46, -26)
	]
	for i in stones.size():
		var size := 2.35 if i == 7 else rng.randf_range(0.86, 1.64)
		_imported_stone(group, i, stones[i], size)
	for i in 28:
		var z := -51.0 + i * 3.48 + rng.randf_range(-1.1, 1.1)
		if absf(z - Relief.BRIDGE_Z) < 3.5:
			continue
		var side := -1.0 if i % 3 == 0 else 1.0
		var x := _water_edge(z, side) + side * rng.randf_range(0.16, 0.82)
		_imported_stone(group, i % imported_stones.size(), Vector2(x, z), rng.randf_range(0.28, 1.17))
	for i in 6:
		var p := Vector2(-28.0 + i * 1.0, -24.6)
		_box(group, "Poste da horta", _on_ground(p, 0.46), Vector3(0.13, 0.94, 0.13), "#986f49")
		if i < 5:
			_box(group, "Travessa da horta", _on_ground(p + Vector2(0.5, 0), 0.59), Vector3(1.08, 0.12, 0.11), "#b18a5d")
	for point in [Vector2(39, 35), Vector2(41, 36), Vector2(-29, -29)]:
		var bale := _cylinder(group, "Fardo de feno", _on_ground(point, 0.42), 0.42, 0.42, 0.72, "#ad8b4e")
		bale.rotation.z = PI * 0.5

	var house_stones := _group("Rochas da Casa Azul", Vector3.ZERO, group)
	_imported_stone(house_stones, 7, Vector2(-4.0, 8.3), 1.14)
	_imported_stone(house_stones, 2, Vector2(2.8, 4.85), 0.83)
	_imported_stone(house_stones, 4, Vector2(7.9, 9.8), 1.05)
	_imported_stone(house_stones, 5, Vector2(-7.7, 3.57), 1.28)

func _imported_stone(group: Node3D, variant: int, point: Vector2, size: float) -> void:
	var stone := imported_stones[variant].instantiate() as Node3D
	_attach(group, stone, "Rocha dos modelos STL", _on_ground(point, -0.045 * size))
	stone.scale = Vector3.ONE * size
	stone.rotation.y = rng.randf_range(0.0, TAU)

func _export_layout() -> void:
	var roads: Array = []
	var primary: Array = []
	for x in range(-64, 66, 2):
		primary.append([x, -Relief.road_y(x)])
	roads.append(primary)
	for path in Relief.ROADS:
		var coordinates: Array = []
		for p in path:
			coordinates.append([p.x, p.y])
		roads.append(coordinates)
	var houses: Array = []
	for h in Relief.HOUSES:
		houses.append([h[0].x, h[0].y, h[1], h[2], h[3], h[5]])
	houses.append([0, -1, 6.5, 4.8, "Casa Azul", "#a4523a"])
	var river: Array = []
	for z in range(-64, 58, 2):
		river.append([Relief.river_x(z), z])
	var fields: Array = []
	for patch in Relief.FIELDS:
		fields.append([patch.position.x, patch.position.y, patch.size.x, patch.size.y])
	var destination := OS.get_environment("VALE_MAP_LAYOUT")
	if destination.is_empty():
		return
	var map := FileAccess.open(destination, FileAccess.WRITE)
	if map == null:
		push_error("Não foi possível exportar as coordenadas.")
		return
	var elevations: Array = []
	for z in range(-60, 47, 2):
		var row: Array = []
		for x in range(-60, 67, 2):
			row.append(snappedf(_y(Vector2(x, z)), 0.01))
		elevations.append(row)
	map.store_string(JSON.stringify({
		"roads": roads, "houses": houses, "river": river, "fields": fields,
		"trees": tree_locations, "elevation": elevations,
		"bridge": [Relief.river_x(Relief.BRIDGE_Z), Relief.BRIDGE_Z],
		"plaza": [Relief.PLAZA.x, Relief.PLAZA.y],
		"mill": [Relief.MILL.x, Relief.MILL.y]
	}))
