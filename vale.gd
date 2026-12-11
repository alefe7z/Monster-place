extends Node3D

const Relief = preload("res://tools/relevo.gd")
var return_to_exploration := false

@onready var terrain: Terrain3D = $Relevo
@onready var vista: Camera3D = $Vista
@onready var player: CharacterBody3D = $Explorador
@onready var eyes: Camera3D = $Explorador/Olhos
@onready var map_overlay: ColorRect = $Interface/Mapa
@onready var shortcut: Label = $Interface/Controles

func _ready() -> void:
	vista.look_at(Vector3(7.0, -0.4, -8.0))
	terrain.set_camera(vista)
	_set_exploration(false)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_M or (event.physical_keycode == KEY_ESCAPE and map_overlay.visible):
			_toggle_map()
			get_viewport().set_input_as_handled()
			return
		if map_overlay.visible:
			return
		if event.physical_keycode == KEY_TAB:
			_set_exploration(not eyes.current)
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_ESCAPE:
			_set_exploration(false)
	if eyes.current and not map_overlay.visible and event is InputEventMouseMotion:
		player.rotate_y(-event.relative.x * 0.0022)
		eyes.rotation.x = clampf(eyes.rotation.x - event.relative.y * 0.0022, -1.35, 1.35)

func _set_exploration(active: bool) -> void:
	var camera := eyes if active else vista
	camera.make_current()
	terrain.set_camera(camera)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if active else Input.MOUSE_MODE_VISIBLE
	shortcut.text = "WASD  Caminhar    ·    E  Portas    ·    M  Mapa    ·    N  Dia/Noite    ·    C  Chuva    ·    T  Acelerar    ·    Esc  Vista" if active else "Tab  Explorar o vilarejo    ·    M  Mapa    ·    N  Dia/Noite    ·    C  Chuva    ·    T  Acelerar"

func _toggle_map() -> void:
	if not map_overlay.visible:
		return_to_exploration = eyes.current
		map_overlay.show()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		map_overlay.hide()
		_set_exploration(return_to_exploration)

func _physics_process(delta: float) -> void:
	var movement := Vector3.ZERO
	if eyes.current and not map_overlay.visible:
		movement.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		movement.z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	movement = player.basis * movement.normalized()
	player.velocity.x = movement.x * 4.6
	player.velocity.z = movement.z * 4.6
	player.velocity.y = player.velocity.y - 21.0 * delta if not player.is_on_floor() else 0.0
	player.move_and_slide()
	var p := player.position
	var in_river := absf(p.x - Relief.river_x(p.z)) < 2.8 and absf(p.z) < 69.0 and p.y < Relief.water_y(p.z) - 0.24
	if in_river or player.position.y < -22.0 or absf(player.position.x) > 116.0 or absf(player.position.z) > 116.0:
		player.position = Vector3(0.4, 1.0, 9.8)
		player.velocity = Vector3.ZERO
