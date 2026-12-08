extends SceneTree

const Relief = preload("res://tools/relevo.gd")
const DATA := "res://terrain"

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var terrain := Terrain3D.new()
	terrain.region_size = 256
	terrain.vertex_spacing = Relief.SPACING
	terrain.show_checkered = false
	terrain.collision_mode = 0
	terrain.free_editor_textures = false
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	root.add_child(terrain)
	await process_frame
	var assets := Terrain3DAssets.new()
	terrain.assets = assets
	assets.set_texture_asset(0, _texture("Prado", Color("#527439"), Color("#77974b"), 0.20, 41))
	assets.set_texture_asset(1, _texture("Terra batida", Color("#a8774b"), Color("#dfb077"), 0.32, 44))
	assets.set_texture_asset(2, _texture("Rocha da serra", Color("#6a6e90"), Color("#a3a8c6"), 0.10, 88))
	assets.set_texture_asset(3, _texture("Barranco ocre", Color("#74513b"), Color("#b1855b"), 0.16, 63))
	assets.set_texture_asset(4, _texture("Margem úmida", Color("#595246"), Color("#8a8270"), 0.28, 72))
	var grass_scene := load("res://assets/grama/touceira.glb") as PackedScene
	assert(grass_scene != null)
	var leaf_material := ShaderMaterial.new()
	leaf_material.shader = load("res://terrain/grama.gdshader")
	leaf_material.set_shader_parameter("folha", load("res://assets/grama/folha.png"))
	var grass := Terrain3DMeshAsset.new()
	grass.scene_file = grass_scene
	grass.name = "Patch of Grass"
	grass.material_override = leaf_material
	grass.lod0_range = 10.0
	grass.lod1_range = 24.0
	grass.lod2_range = 42.0
	grass.fade_margin = 3.0
	assets.set_mesh_asset(0, grass)
	terrain.material.world_background = 0
	terrain.material.show_checkered = false
	var height := Image.create_empty(Relief.SIDE, Relief.SIDE, false, Image.FORMAT_RF)
	var control_bytes := PackedByteArray()
	control_bytes.resize(Relief.SIDE * Relief.SIDE * 4)
	var colors := Image.create_empty(Relief.SIDE, Relief.SIDE, false, Image.FORMAT_RGBA8)
	for j in Relief.SIDE:
		var z: float = Relief.ORIGIN + float(j) * Relief.SPACING
		for i in Relief.SIDE:
			var x: float = Relief.ORIGIN + float(i) * Relief.SPACING
			var h: float = Relief.height(x, -z)
			height.set_pixel(i, j, Color(h, 0.0, 0.0))
			var rock := smoothstep(0.5, 11.0, h) * smoothstep(38.0, 57.0, -z)
			var dy: float = Relief.height(x, -z + 0.5) - h
			var dx: float = Relief.height(x + 0.5, -z) - h
			var slope := Vector2(dx, dy).length() / Relief.SPACING
			var clay := smoothstep(0.24, 0.52, slope) * smoothstep(11.0, 20.0, -z) * (1.0 - smoothstep(41.0, 60.0, -z))
			var road: float = Relief.road_mask(x, -z)
			var distance := absf(x - Relief.river_x(z))
			var river_extent := smoothstep(-74.0, -67.0, z) * (1.0 - smoothstep(63.0, 71.0, z))
			var riverbank := (1.0 - smoothstep(3.10, 5.12, distance)) * river_extent
			var mill_distance := Vector2(x, z).distance_to(Relief.MILL)
			clay *= lerpf(0.38, 1.0, smoothstep(3.0, 15.5, mill_distance))
			road *= smoothstep(2.75, 3.90, distance)
			var id := 2 if rock >= clay else 3
			var weight := maxf(rock, clay)
			if riverbank > weight:
				id = 4
				weight = riverbank
			if road > 0.0 and road >= weight:
				id = 1
				weight = road
			var blend := roundi(255.0 * weight)
			var mask: int = Terrain3DUtil.enc_base(0) | Terrain3DUtil.enc_overlay(id) | Terrain3DUtil.enc_blend(blend)
			control_bytes.encode_u32((j * Relief.SIDE + i) * 4, mask)
			var patch := sin(x * 0.13 + z * 0.09) * cos(z * 0.16 - x * 0.038)
			var shadow := smoothstep(0.12, 0.48, slope) * 0.12
			var tint := 0.89 + 0.09 * patch - shadow
			colors.set_pixel(i, j, Color(tint + 0.025 * patch, tint, tint - 0.027 * patch, 0.5))
	var control := Image.create_from_data(Relief.SIDE, Relief.SIDE, false, Image.FORMAT_RF, control_bytes)
	var maps: Array[Image] = [height, control, colors]
	terrain.data.import_images(maps, Vector3(Relief.ORIGIN, 0.0, Relief.ORIGIN))
	_paint_grass(terrain)
	assert(absf(terrain.data.get_height(Vector3(0, 0, -85)) - Relief.height(0, 85)) < 0.05)
	assert(terrain.data.get_control_overlay_id(Vector3(0, 0, 6)) == 1)
	terrain.data.save_directory(DATA)
	assert(ResourceSaver.save(assets, DATA + "/materiais.tres") == OK)
	assert(ResourceSaver.save(terrain.material, DATA + "/superficie.tres") == OK)
	assert(terrain.data.get_region_count() == 4)
	print("Regiões Terrain3D: ", terrain.data.get_region_count())
	quit()

func _texture(label: String, dark: Color, light: Color, scale: float, seed_number: int) -> Terrain3DTextureAsset:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	var normal := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = seed_number
	noise.frequency = 0.09
	var seamless: Image = noise.get_seamless_image(64, 64)
	for y in 64:
		for x in 64:
			var value := seamless.get_pixel(x, y).r
			var color := dark.lerp(light, value)
			color.a = 0.92
			image.set_pixel(x, y, color)
			var dx := seamless.get_pixel((x + 1) % 64, y).r - value
			var dy := seamless.get_pixel(x, (y + 1) % 64).r - value
			var direction := Vector3(-dx * 1.05, -dy * 1.05, 1.0).normalized()
			normal.set_pixel(x, y, Color(direction.x * 0.5 + 0.5, direction.y * 0.5 + 0.5, direction.z * 0.5 + 0.5, 0.5))
	image.generate_mipmaps()
	normal.generate_mipmaps()
	var asset := Terrain3DTextureAsset.new()
	asset.name = label
	asset.uv_scale = scale
	asset.albedo_texture = _save_texture(image, "%s-albedo" % seed_number)
	asset.normal_texture = _save_texture(normal, "%s-normal" % seed_number)
	return asset

func _save_texture(image: Image, file_name: String) -> Texture2D:
	var file_path := DATA + "/" + file_name + ".res"
	assert(ResourceSaver.save(ImageTexture.create_from_image(image), file_path, ResourceSaver.FLAG_COMPRESS) == OK)
	return load(file_path)

func _paint_grass(terrain: Terrain3D) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 23071
	var transforms: Array[Transform3D] = []
	var tint := PackedColorArray()
	for j in 140:
		for i in 169:
			var x := -37.0 + (float(i) + 0.5 + random.randf_range(-0.24,0.24)) * 0.44
			var z := -33.0 + (float(j) + 0.5 + random.randf_range(-0.24,0.24)) * 0.44
			var road := Relief.road_mask(x, -z)
			var edge := smoothstep(0.01, 0.11, road)
			var patch := sin(x * 1.19 + z * 0.87) * cos(z * 1.05 - x * 0.39)
			var density := 0.94 + 0.06 * patch - 0.08 * edge
			if random.randf() > density or Relief.under_house(x, -z) or road > 0.13:
				continue
			var h := terrain.data.get_height(Vector3(x, 0.0, z))
			if absf(x - Relief.river_x(z)) < 5.15 and h < Relief.water_y(z) + 0.14:
				continue
			var scale := random.randf_range(0.92, 1.12) * lerpf(1.03, 0.58, edge)
			var basis := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * scale)
			transforms.append(Transform3D(basis, Vector3(x, h - 0.008, z)))
			var shade := random.randf_range(0.82, 1.0)
			tint.append(Color(shade, shade, shade))
	terrain.instancer.add_transforms(0, transforms, tint, true)
	print("Touceiras de grama: ", transforms.size())
