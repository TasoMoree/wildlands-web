extends Node3D

const JoystickScript = preload("res://scripts/virtual_joystick.gd")
const Rules = preload("res://scripts/game_rules.gd")

const MATCH_LENGTH := 120.0
const ARENA_HALF := 54.0
const PICKUP_TARGET := 72
const PLAYER_SPEED := 9.4
const PLAYER_PLOT := Vector3(-32.0, 0.0, 32.0)
const PLOT_POSITIONS := [
	Vector3(-32.0, 0.0, 32.0),
	Vector3(32.0, 0.0, 32.0),
	Vector3(-32.0, 0.0, -32.0),
	Vector3(32.0, 0.0, -32.0),
	Vector3(0.0, 0.0, 40.0),
	Vector3(40.0, 0.0, 0.0),
	Vector3(0.0, 0.0, -40.0),
	Vector3(-40.0, 0.0, 0.0)
]
const HOUSE_SLOTS := [
	Vector2(-1.5, -1.5), Vector2(-0.5, -1.5), Vector2(0.5, -1.5), Vector2(1.5, -1.5),
	Vector2(1.5, -0.5), Vector2(1.5, 0.5), Vector2(1.5, 1.5), Vector2(0.5, 1.5),
	Vector2(-0.5, 1.5), Vector2(-1.5, 1.5), Vector2(-1.5, 0.5), Vector2(-1.5, -0.5)
]
const OUTFIT_COLORS := [
	Color("#35a7a0"), Color("#f29f58"), Color("#758be8"), Color("#b17ed5"),
	Color("#e16f78"), Color("#e0bd54"), Color("#55a8ce"), Color("#86bd72")
]
const HOUSE_COLORS := [
	Color("#83c78a"), Color("#f3b36b"), Color("#83aee8"), Color("#cc91d4"),
	Color("#e28b91"), Color("#ddc76e"), Color("#72b8d0"), Color("#9fc77b")
]
const BLOCK_COLORS := [
	Color("#40c6b7"), Color("#f3b84d"), Color("#ef806e"), Color("#8c9feb"), Color("#e8e7d5")
]

var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _spawn_clock := 0.0
var _hud_clock := 0.0
var _remaining_time := MATCH_LENGTH
var _match_active := false
var _game_over := false

var _world_root: Node3D
var _camera: Camera3D
var _player: CharacterBody3D
var _player_house: Dictionary = {}
var _bots: Array = []
var _pickups: Array = []

var _joystick_direction := Vector2.ZERO
var _carried_blocks := 0
var _player_build_clock := 0.0
var _credits := 0
var _last_pickup_value := 0

var _ui_layer: CanvasLayer
var _ui_root: Control
var _joystick: Control
var _overlay: Control
var _timer_label: Label
var _blocks_label: Label
var _house_label: Label
var _credits_label: Label
var _leaderboard_label: Label
var _hint_label: Label
var _toast_label: Label
var _steal_button: Button
var _steal_target_index := -1
var _steal_cooldown := 0.0
var _toast_time := 0.0

func _ready() -> void:
	_rng.randomize()
	_load_profile()
	_build_world()
	_build_competitors()
	_build_pickups()
	_build_camera()
	_build_ui()
	_update_hud()
	_show_start_overlay()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_profile()
		_joystick_direction = Vector2.ZERO

func _process(delta: float) -> void:
	_clock += delta
	if _steal_cooldown > 0.0:
		_steal_cooldown = maxf(0.0, _steal_cooldown - delta)
	_update_camera(delta)
	_update_pickup_animation(delta)
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0 and is_instance_valid(_toast_label):
			_toast_label.text = ""
	if not _match_active:
		return

	_remaining_time = maxf(0.0, _remaining_time - delta)
	_spawn_clock += delta
	_hud_clock += delta
	_update_player_building(delta)
	_update_bots(delta)
	if _spawn_clock >= 0.78:
		_spawn_clock = 0.0
		if _pickups.size() < PICKUP_TARGET:
			_spawn_pickup()
	if _hud_clock >= 0.12:
		_hud_clock = 0.0
		_update_hud()
	if _remaining_time <= 0.0:
		_finish_match()

func _physics_process(_delta: float) -> void:
	if not _match_active or not is_instance_valid(_player):
		return
	var input_vector := _joystick_direction
	var keyboard := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		keyboard.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		keyboard.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		keyboard.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		keyboard.y += 1.0
	if keyboard.length() > 0.05:
		input_vector = keyboard.normalized()
	var movement := Vector3(input_vector.x, 0.0, input_vector.y)
	if movement.length() > 1.0:
		movement = movement.normalized()
	_player.velocity = Vector3(movement.x * PLAYER_SPEED, 0.0, movement.z * PLAYER_SPEED)
	if movement.length() > 0.08:
		_player.rotation.y = atan2(-movement.x, -movement.z)
	_player.move_and_slide()
	_player.global_position.x = clampf(_player.global_position.x, -ARENA_HALF + 1.0, ARENA_HALF - 1.0)
	_player.global_position.z = clampf(_player.global_position.z, -ARENA_HALF + 1.0, ARENA_HALF - 1.0)
	_collect_for_player()

func _build_world() -> void:
	_world_root = Node3D.new()
	_world_root.name = "World"
	add_child(_world_root)

	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#8ac8e7")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d8e9f2")
	environment.ambient_light_energy = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	_world_root.add_child(environment_node)

	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	sunlight.light_color = Color("#fff1d5")
	sunlight.light_energy = 1.15
	sunlight.shadow_enabled = true
	sunlight.directional_shadow_max_distance = 74.0
	_world_root.add_child(sunlight)

	var ground := PlaneMesh.new()
	ground.size = Vector2(112.0, 112.0)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = ground
	floor_mesh.material_override = _mat(Color("#7fc66c"))
	floor_mesh.position.y = -0.04
	_world_root.add_child(floor_mesh)

	_add_box(_world_root, Vector3(112.0, 0.24, 3.8), Vector3(0, 0.04, 0), _mat(Color("#d7c7a2")))
	_add_box(_world_root, Vector3(3.8, 0.25, 112.0), Vector3(0, 0.05, 0), _mat(Color("#d7c7a2")))
	_add_box(_world_root, Vector3(112.0, 0.02, 0.12), Vector3(0, 0.18, 0), _mat(Color("#fff0c8")))
	_add_box(_world_root, Vector3(0.12, 0.02, 112.0), Vector3(0, 0.19, 0), _mat(Color("#fff0c8")))

	for side in [-1.0, 1.0]:
		_add_box(_world_root, Vector3(112.0, 0.8, 0.7), Vector3(0, 0.35, side * 55.6), _mat(Color("#4e9e63")))
		_add_box(_world_root, Vector3(0.7, 0.8, 112.0), Vector3(side * 55.6, 0.35, 0), _mat(Color("#4e9e63")))

	_build_fountain()
	_build_decorations()
	_build_plots()

func _build_fountain() -> void:
	_add_cylinder(_world_root, 2.9, 0.42, Vector3(0, 0.18, 0), _mat(Color("#d6d1bc")))
	_add_cylinder(_world_root, 2.25, 0.18, Vector3(0, 0.46, 0), _mat(Color("#76cbe0"), 0.3, 0.0, Color("#6ed9ee")))
	_add_cylinder(_world_root, 0.48, 1.35, Vector3(0, 1.1, 0), _mat(Color("#e6d4ad")))
	_add_cylinder(_world_root, 0.78, 0.16, Vector3(0, 1.76, 0), _mat(Color("#69b6cf")))
	_add_sphere(_world_root, 0.42, Vector3(0, 2.2, 0), _mat(Color("#f4d36d"), 0.3, 0.0, Color("#ffe28b")))
	for i in range(8):
		var angle := TAU * float(i) / 8.0
		var point := Vector3(cos(angle) * 3.8, 0.0, sin(angle) * 3.8)
		_add_sphere(_world_root, 0.38, point + Vector3(0, 0.32, 0), _mat(Color("#f2a76e") if i % 2 == 0 else Color("#81b9de")))

func _build_decorations() -> void:
	for i in range(72):
		var point := Vector3(_rng.randf_range(-50.0, 50.0), 0.0, _rng.randf_range(-50.0, 50.0))
		if absf(point.x) < 17.5 and absf(point.z) < 17.5:
			continue
		var blocked := false
		for plot in PLOT_POSITIONS:
			if point.distance_to(plot) < 8.4:
				blocked = true
				break
		if not blocked:
			_create_tree(point, _rng.randf_range(0.78, 1.18))

	for i in range(30):
		var point := Vector3(_rng.randf_range(-47.0, 47.0), 0.0, _rng.randf_range(-47.0, 47.0))
		if absf(point.x) < 7.0 and absf(point.z) < 7.0:
			continue
		if _is_near_plot(point, 6.5):
			continue
		_add_sphere(_world_root, _rng.randf_range(0.34, 0.68), point + Vector3(0, 0.25, 0), _mat(Color("#7eae67") if i % 2 == 0 else Color("#d6b77b")))

	for i in range(18):
		var x := -45.0 + float(i) * 5.3
		_create_lamp(Vector3(x, 0.0, -2.6))
		_create_lamp(Vector3(x, 0.0, 2.6))
	for i in range(9):
		var z := -40.0 + float(i) * 10.0
		_create_bench(Vector3(-5.0, 0.0, z), 0.0)
		_create_bench(Vector3(5.0, 0.0, z), 0.0)

func _is_near_plot(point: Vector3, radius: float) -> bool:
	for plot in PLOT_POSITIONS:
		if point.distance_to(plot) < radius:
			return true
	return false

func _create_tree(point: Vector3, scale_value: float) -> void:
	var tree := Node3D.new()
	tree.position = point
	_world_root.add_child(tree)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22 * scale_value
	trunk.bottom_radius = 0.34 * scale_value
	trunk.height = 2.2 * scale_value
	var trunk_mesh := MeshInstance3D.new()
	trunk_mesh.mesh = trunk
	trunk_mesh.material_override = _mat(Color("#93613c"))
	trunk_mesh.position.y = trunk.height * 0.5
	tree.add_child(trunk_mesh)
	_add_sphere(tree, 1.18 * scale_value, Vector3(0, 2.25 * scale_value, 0), _mat(Color("#3d9959")))
	_add_sphere(tree, 0.88 * scale_value, Vector3(-0.62 * scale_value, 2.05 * scale_value, 0.12 * scale_value), _mat(Color("#55b86b")))
	_add_sphere(tree, 0.86 * scale_value, Vector3(0.62 * scale_value, 2.1 * scale_value, -0.10 * scale_value), _mat(Color("#6fc56e")))
	_add_sphere(tree, 0.30 * scale_value, Vector3(-0.42 * scale_value, 2.65 * scale_value, -0.5 * scale_value), _mat(Color("#f0c85d")))

func _create_lamp(point: Vector3) -> void:
	_add_cylinder(_world_root, 0.10, 2.65, point + Vector3(0, 1.32, 0), _mat(Color("#5a6570"), 0.6, 0.5))
	_add_sphere(_world_root, 0.31, point + Vector3(0, 2.72, 0), _mat(Color("#ffe7a0"), 0.25, 0.0, Color("#ffe6a1")))

func _create_bench(point: Vector3, rotation_y: float) -> void:
	var bench := Node3D.new()
	bench.position = point
	bench.rotation.y = rotation_y
	_world_root.add_child(bench)
	_add_box(bench, Vector3(1.8, 0.18, 0.55), Vector3(0, 0.65, 0), _mat(Color("#a56d43")))
	_add_box(bench, Vector3(1.8, 0.16, 0.18), Vector3(0, 1.0, -0.2), _mat(Color("#895b3e")))
	for x in [-0.65, 0.65]:
		_add_box(bench, Vector3(0.15, 0.7, 0.16), Vector3(x, 0.35, 0), _mat(Color("#606d65")))

func _build_plots() -> void:
	var names := ["TVŮJ POZEMEK", "MIA", "MAX", "LEO", "NOVA", "TOBI", "KIKI", "REX"]
	for i in range(PLOT_POSITIONS.size()):
		var plot: Vector3 = PLOT_POSITIONS[i]
		var color: Color = HOUSE_COLORS[i]
		var root := Node3D.new()
		root.position = plot
		_world_root.add_child(root)
		_add_box(root, Vector3(8.6, 0.34, 8.6), Vector3(0, 0.13, 0), _mat(Color("#b8d69b") if i == 0 else Color("#b4c5ba")))
		_add_box(root, Vector3(8.9, 0.18, 0.22), Vector3(0, 0.25, -4.25), _mat(color.darkened(0.2)))
		_add_box(root, Vector3(8.9, 0.18, 0.22), Vector3(0, 0.25, 4.25), _mat(color.darkened(0.2)))
		_add_box(root, Vector3(0.22, 0.18, 8.9), Vector3(-4.25, 0.25, 0), _mat(color.darkened(0.2)))
		_add_box(root, Vector3(0.22, 0.18, 8.9), Vector3(4.25, 0.25, 0), _mat(color.darkened(0.2)))
		var house_root := Node3D.new()
		house_root.position = Vector3(0, 0.34, 0)
		root.add_child(house_root)
		var house := {
			"root": house_root,
			"parts": [],
			"count": 0,
			"color": color,
			"roof_color": color.darkened(0.22)
		}
		_add_box(house_root, Vector3(0.9, 1.65, 0.16), Vector3(0, 0.85, 2.05), _mat(Color("#80543d")))
		_add_box(house_root, Vector3(0.42, 0.42, 0.12), Vector3(-1.35, 1.12, 1.98), _mat(Color("#91d8e9"), 0.22, 0.0, Color("#6ccce5")))
		_add_box(house_root, Vector3(0.42, 0.42, 0.12), Vector3(1.35, 1.12, 1.98), _mat(Color("#91d8e9"), 0.22, 0.0, Color("#6ccce5")))
		var sign := Label3D.new()
		sign.text = names[i]
		sign.font_size = 34
		sign.outline_size = 8
		sign.modulate = Color("#fff5d8")
		sign.position = Vector3(0, 2.2, -4.65)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		root.add_child(sign)
		if i == 0:
			_player_house = house
		else:
			# Bot data is connected after their characters have been created.
			_bots.append({"plot": plot, "house": house})

func _build_competitors() -> void:
	var bot_names := ["MIA", "MAX", "LEO", "NOVA", "TOBI", "KIKI", "REX"]
	_player = _create_character("YOU", OUTFIT_COLORS[0], true)
	_player.position = _spawn_near_plot(PLAYER_PLOT)
	for i in range(PLOT_POSITIONS.size() - 1):
		var bot: Dictionary = _bots[i]
		var node := _create_character(bot_names[i], OUTFIT_COLORS[i + 1], false)
		node.position = _spawn_near_plot(PLOT_POSITIONS[i + 1])
		bot["node"] = node
		bot["score"] = 0
		bot["carried"] = 0
		bot["target"] = Vector3.ZERO
		bot["build_clock"] = 0.0
		bot["speed"] = 6.6 + float(i) * 0.22
		bot["has_target"] = false
		bot["steal_clock"] = _rng.randf_range(1.0, 3.0)
		_bots[i] = bot

func _spawn_near_plot(plot: Vector3) -> Vector3:
	var inward := Vector3(plot.x, 0.0, plot.z).normalized()
	return plot - inward * 6.2

func _create_character(display_name: String, outfit: Color, is_player: bool) -> CharacterBody3D:
	var character := CharacterBody3D.new()
	character.name = display_name
	character.position.y = 0.85
	var collider := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.38
	capsule_shape.height = 1.7
	collider.shape = capsule_shape
	collider.position.y = 0.84
	character.add_child(collider)
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.40
	body_mesh.height = 1.15
	var body := MeshInstance3D.new()
	body.mesh = body_mesh
	body.material_override = _mat(outfit)
	body.position.y = 0.92
	character.add_child(body)
	_add_sphere(character, 0.35, Vector3(0, 1.68, 0), _mat(Color("#f4cba0")))
	_add_sphere(character, 0.36, Vector3(0, 1.87, 0.03), _mat(Color("#684633")))
	_add_sphere(character, 0.075, Vector3(-0.13, 1.70, -0.29), _mat(Color("#26343b")))
	_add_sphere(character, 0.075, Vector3(0.13, 1.70, -0.29), _mat(Color("#26343b")))
	_add_box(character, Vector3(0.28, 0.66, 0.30), Vector3(0, 0.98, 0.46), _mat(Color("#95633f")))
	for side in [-1.0, 1.0]:
		_add_box(character, Vector3(0.24, 0.72, 0.28), Vector3(side * 0.52, 0.96, 0), _mat(outfit.lightened(0.05)))
		_add_box(character, Vector3(0.24, 0.52, 0.28), Vector3(side * 0.21, 0.27, 0.02), _mat(Color("#4a5360")))
		_add_box(character, Vector3(0.33, 0.18, 0.42), Vector3(side * 0.21, 0.07, -0.04), _mat(Color("#665044")))
	var name_tag := Label3D.new()
	name_tag.text = display_name
	name_tag.font_size = 28
	name_tag.outline_size = 7
	name_tag.modulate = Color("#fff6d8") if is_player else Color("#ffffff")
	name_tag.position = Vector3(0, 2.35, 0)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	character.add_child(name_tag)
	_world_root.add_child(character)
	return character

func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "GameCamera"
	_camera.fov = 52.0
	_camera.current = true
	_camera.position = _player.global_position + Vector3(0, 24.0, 22.0)
	_world_root.add_child(_camera)
	_camera.look_at(_player.global_position + Vector3(0, 0.4, -4.0), Vector3.UP)

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 10
	add_child(_ui_layer)
	_ui_root = Control.new()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_ui_layer.add_child(_ui_root)

	var top := PanelContainer.new()
	top.anchor_left = 0.02
	top.anchor_top = 0.02
	top.anchor_right = 0.98
	top.anchor_bottom = 0.02
	top.offset_bottom = 78
	top.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.18, 0.20, 0.86), Color("#e7e2c6")))
	_ui_root.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(row)
	_timer_label = _label("02:00", 26, Color("#fff4d6"))
	_blocks_label = _label("KOSTKY 0", 18, Color("#91e4d5"))
	_house_label = _label("DŮM 0", 18, Color("#f7d58a"))
	_credits_label = _label("KREDITY 0", 16, Color("#f6e8aa"))
	for label in [_timer_label, _blocks_label, _house_label, _credits_label]:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(label)

	var leaderboard_panel := PanelContainer.new()
	leaderboard_panel.anchor_left = 1.0
	leaderboard_panel.anchor_top = 0.0
	leaderboard_panel.anchor_right = 1.0
	leaderboard_panel.anchor_bottom = 0.0
	leaderboard_panel.offset_left = -196
	leaderboard_panel.offset_top = 96
	leaderboard_panel.offset_right = -16
	leaderboard_panel.offset_bottom = 304
	leaderboard_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.18, 0.20, 0.78), Color("#d5d9bb")))
	_ui_root.add_child(leaderboard_panel)
	_leaderboard_label = _label("POŘADÍ\n1  TY  ·  0\n2  MIA · 0\n3  MAX · 0\n4  LEO · 0", 14, Color("#fff5dd"))
	_leaderboard_label.position = Vector2(10, 8)
	_leaderboard_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	leaderboard_panel.add_child(_leaderboard_label)

	_joystick = JoystickScript.new()
	_joystick.anchor_left = 0.0
	_joystick.anchor_top = 1.0
	_joystick.anchor_right = 0.0
	_joystick.anchor_bottom = 1.0
	_joystick.offset_left = 18
	_joystick.offset_top = -170
	_joystick.offset_right = 166
	_joystick.offset_bottom = -18
	_joystick.direction_changed.connect(_on_joystick_changed)
	_ui_root.add_child(_joystick)

	_hint_label = _label("SBÍREJ KOSTKY  •  VRAŤ SE NA POZEMEK  •  OKRÁDEJ SOUPEŘE", 13, Color("#fff8df"))
	_hint_label.anchor_left = 0.20
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_right = 0.80
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_top = -55
	_hint_label.offset_bottom = -20
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ui_root.add_child(_hint_label)

	_toast_label = _label("", 16, Color("#fff2c8"))
	_toast_label.anchor_left = 0.27
	_toast_label.anchor_top = 0.16
	_toast_label.anchor_right = 0.73
	_toast_label.anchor_bottom = 0.16
	_toast_label.offset_bottom = 40
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ui_root.add_child(_toast_label)

	_steal_button = Button.new()
	_steal_button.text = "KRÁST\nPŘIBLIŽ SE"
	_steal_button.anchor_left = 1.0
	_steal_button.anchor_top = 1.0
	_steal_button.anchor_right = 1.0
	_steal_button.anchor_bottom = 1.0
	_steal_button.offset_left = -174
	_steal_button.offset_top = -112
	_steal_button.offset_right = -18
	_steal_button.offset_bottom = -22
	_steal_button.custom_minimum_size = Vector2(156, 90)
	_steal_button.add_theme_font_size_override("font_size", 18)
	_steal_button.add_theme_color_override("font_color", Color("#fff9e8"))
	_steal_button.add_theme_stylebox_override("normal", _panel_style(Color("#d86a45"), Color("#f5d6aa")))
	_steal_button.add_theme_stylebox_override("hover", _panel_style(Color("#e47c51"), Color("#ffffff")))
	_steal_button.add_theme_stylebox_override("pressed", _panel_style(Color("#ae4e37"), Color("#ffffff")))
	_steal_button.pressed.connect(_on_steal_pressed)
	_ui_root.add_child(_steal_button)
	_steal_button.visible = false
	_joystick.visible = false
	_hint_label.visible = false

func _on_joystick_changed(value: Vector2) -> void:
	_joystick_direction = value

func _show_start_overlay() -> void:
	_show_overlay(
		"BUILD.IO",
		"SBÍREJ STAVEBNÍ KOSTKY A POSTAV NEJVĚTŠÍ DŮM!\n\nMáš 2 minuty na větší mapě. Zlatá kostka má hodnotu tří. Vrať se na svůj pozemek a dům se začne stavět automaticky.\n\nHRAJEŠ PROTI 7 STAVITELŮM. Přibliž se k soupeři a tlačítkem KRÁST mu seber až 2 kostky z toho, co právě nese. Pozor — soupeři mohou okrást i tebe!\n\nOVLÁDÁNÍ JOYSTICKEM",
		"ZAČÍT ZÁVOD",
		_begin_match
	)

func _show_overlay(title_text: String, detail_text: String, button_text: String, action: Callable) -> void:
	if is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.z_index = 100
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui_root.add_child(_overlay)

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.10, 0.14, 0.76)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(450, 0)
	card.add_theme_stylebox_override("panel", _panel_style(Color("#f8f2dd"), Color("#f1c96e")))
	center.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	card.add_child(content)

	var title := _label(title_text, 38, Color("#24474c"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var detail := _label(detail_text, 17, Color("#3d5a5a"))
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(390, 0)
	content.add_child(detail)
	var button := Button.new()
	button.text = button_text
	button.custom_minimum_size = Vector2(0, 64)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", Color("#fff9e8"))
	button.add_theme_stylebox_override("normal", _panel_style(Color("#35a78b"), Color("#d8f0d9")))
	button.add_theme_stylebox_override("hover", _panel_style(Color("#289c84"), Color("#ffffff")))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("#1e806f"), Color("#ffffff")))
	button.pressed.connect(action)
	content.add_child(button)

func _begin_match() -> void:
	if is_instance_valid(_overlay):
		_overlay.queue_free()
		_overlay = null
	_match_active = true
	_game_over = false
	_remaining_time = MATCH_LENGTH
	_carried_blocks = 0
	_player_build_clock = 0.0
	_spawn_clock = 0.0
	_player.global_position = _spawn_near_plot(PLAYER_PLOT)
	_player.velocity = Vector3.ZERO
	_player_house = _reset_house(_player_house)
	_steal_cooldown = 0.0
	_steal_target_index = -1
	for i in range(_bots.size()):
		var bot: Dictionary = _bots[i]
		bot["score"] = 0
		bot["carried"] = 0
		bot["target"] = Vector3.ZERO
		bot["has_target"] = false
		bot["build_clock"] = 0.0
		bot["returning"] = false
		bot["steal_clock"] = _rng.randf_range(1.0, 3.0)
		var node: Node3D = bot["node"]
		node.global_position = _spawn_near_plot(bot["plot"])
		bot["house"] = _reset_house(bot["house"])
		_bots[i] = bot
	_clear_pickups()
	for i in range(PICKUP_TARGET):
		_spawn_pickup()
	_joystick.visible = true
	_hint_label.visible = true
	_steal_button.visible = true
	_toast("Sbírej kostky — a když budeš blízko, okraď soupeře!")
	_update_steal_ui()
	_update_hud()

func _reset_house(house: Dictionary) -> Dictionary:
	var parts: Array = house.get("parts", [])
	for part in parts:
		if is_instance_valid(part):
			part.queue_free()
	house["parts"] = []
	house["count"] = 0
	return house

func _finish_match() -> void:
	if _game_over:
		return
	_game_over = true
	_match_active = false
	_joystick_direction = Vector2.ZERO
	_joystick.visible = false
	_hint_label.visible = false
	_steal_button.visible = false
	_steal_target_index = -1
	var entries: Array = [{"name":"TY", "score":int(_player_house.get("count", 0)), "is_player":true}]
	for bot in _bots:
		var house: Dictionary = bot["house"]
		entries.append({"name":str(bot["node"].name), "score":int(house.get("count", 0)), "is_player":false})
	var ranked := Rules.sort_scores(entries)
	var player_rank := 4
	for i in range(ranked.size()):
		if bool(ranked[i].get("is_player", false)):
			player_rank = i + 1
			break
	var reward := Rules.reward_for_rank(player_rank)
	_credits += reward
	_save_profile()
	var result_lines := "TVÉ UMÍSTĚNÍ: %d. MÍSTO\nPOSTAVENÉ BLOKY: %d\nODMĚNA: +%d KREDITŮ\n\n" % [player_rank, int(_player_house.get("count", 0)), reward]
	result_lines += "VÝSLEDKY\n"
	for i in range(ranked.size()):
		result_lines += "%d. %s  ·  %d bloků\n" % [i + 1, str(ranked[i]["name"]), int(ranked[i]["score"])]
	_show_overlay("ZÁVOD DOKONČEN!", result_lines, "DALŠÍ KOLO", _begin_match)
	_update_hud()

func _build_pickups() -> void:
	for i in range(PICKUP_TARGET):
		_spawn_pickup()

func _spawn_pickup() -> void:
	var point := Vector3.ZERO
	var attempts := 0
	while attempts < 50:
		attempts += 1
		point = Vector3(_rng.randf_range(-49.0, 49.0), 0.0, _rng.randf_range(-49.0, 49.0))
		if _is_near_plot(point, 6.0):
			continue
		if point.length() < 5.0:
			continue
		break
	var golden := _rng.randf() < 0.11
	var value := Rules.block_points(golden)
	var root := Node3D.new()
	root.position = point + Vector3(0, 0.70, 0)
	root.name = "GoldenBlock" if golden else "BuildBlock"
	_world_root.add_child(root)
	var color: Color = Color("#ffd451") if golden else BLOCK_COLORS[_rng.randi_range(0, BLOCK_COLORS.size() - 1)]
	_add_box(root, Vector3(0.88, 0.88, 0.88), Vector3.ZERO, _mat(color, 0.28, 0.05, color.darkened(0.2)), Vector3(14, 14, 14))
	_add_box(root, Vector3(0.91, 0.12, 0.91), Vector3(0, 0.0, 0), _mat(color.lightened(0.18)), Vector3.ZERO)
	_add_cylinder(root, 0.62, 0.06, Vector3(0, -0.50, 0), _mat(Color(1.0, 1.0, 1.0, 0.18), 0.3, 0.0, color))
	_pickups.append({
		"node":root,
		"value":value,
		"golden":golden,
		"phase":_rng.randf_range(0.0, TAU),
		"base_y":0.70
	})

func _clear_pickups() -> void:
	for item in _pickups:
		var node: Node3D = item["node"]
		if is_instance_valid(node):
			node.queue_free()
	_pickups.clear()

func _update_pickup_animation(delta: float) -> void:
	for item in _pickups:
		var node: Node3D = item["node"]
		if not is_instance_valid(node):
			continue
		node.rotation.y += delta * (1.45 if bool(item["golden"]) else 0.85)
		node.position.y = float(item["base_y"]) + sin(_clock * 2.3 + float(item["phase"])) * 0.13

func _collect_for_player() -> void:
	if not is_instance_valid(_player):
		return
	var player_position := _player.global_position
	for i in range(_pickups.size() - 1, -1, -1):
		var item: Dictionary = _pickups[i]
		var node: Node3D = item["node"]
		if not is_instance_valid(node):
			_pickups.remove_at(i)
			continue
		if player_position.distance_to(node.global_position) <= 1.72:
			_carried_blocks += int(item["value"])
			_last_pickup_value = int(item["value"])
			node.queue_free()
			_pickups.remove_at(i)
			_toast("+%d KOSTKY%s" % [int(item["value"]), " · ZLATÁ!" if bool(item["golden"]) else ""])
			_update_hud()
			break

func _take_pickup(index: int) -> int:
	if index < 0 or index >= _pickups.size():
		return 0
	var item: Dictionary = _pickups[index]
	var node: Node3D = item["node"]
	var value := int(item["value"])
	if is_instance_valid(node):
		node.queue_free()
	_pickups.remove_at(index)
	return value

func _nearest_pickup_index(from_position: Vector3) -> int:
	var best_index := -1
	var best_distance := INF
	for i in range(_pickups.size()):
		var node: Node3D = _pickups[i]["node"]
		if not is_instance_valid(node):
			continue
		var distance := from_position.distance_to(node.global_position)
		if distance < best_distance:
			best_distance = distance
			best_index = i
	return best_index

func _update_player_building(delta: float) -> void:
	if _player.global_position.distance_to(PLAYER_PLOT) <= 5.25 and _carried_blocks > 0:
		_player_build_clock += delta
		while _player_build_clock >= 0.48 and _carried_blocks > 0:
			_player_build_clock -= 0.48
			_add_house_block(_player_house)
			_carried_blocks -= 1
	else:
		_player_build_clock = 0.0

func _update_bots(delta: float) -> void:
	for i in range(_bots.size()):
		var bot: Dictionary = _bots[i]
		var node: Node3D = bot["node"]
		var plot: Vector3 = bot["plot"]
		var carried := int(bot["carried"])
		var returning := bool(bot.get("returning", false))
		bot["steal_clock"] = maxf(0.0, float(bot.get("steal_clock", 0.0)) - delta)
		if carried >= 6:
			returning = true
		if returning:
			var home_direction := plot - node.global_position
			home_direction.y = 0.0
			if home_direction.length() <= 4.8:
				bot["build_clock"] = float(bot["build_clock"]) + delta
				while float(bot["build_clock"]) >= 0.58 and int(bot["carried"]) > 0:
					bot["build_clock"] = float(bot["build_clock"]) - 0.58
					_add_house_block(bot["house"])
					bot["carried"] = int(bot["carried"]) - 1
				if int(bot["carried"]) <= 0:
					returning = false
					bot["has_target"] = false
			else:
				_move_bot(node, home_direction, float(bot["speed"]), delta)
		else:
			var pickup_index := _nearest_pickup_index(node.global_position)
			if pickup_index >= 0:
				var target_node: Node3D = _pickups[pickup_index]["node"]
				var target := target_node.global_position
				var direction := target - node.global_position
				direction.y = 0.0
				if direction.length() <= 1.65:
					var collected := _take_pickup(pickup_index)
					bot["carried"] = int(bot["carried"]) + collected
					if int(bot["carried"]) >= 6:
						returning = true
				else:
					_move_bot(node, direction, float(bot["speed"]), delta)
			elif int(bot["carried"]) > 0:
				returning = true
		if float(bot["steal_clock"]) <= 0.0 and _carried_blocks > 0 and node.global_position.distance_to(_player.global_position) <= 2.6:
			_carried_blocks -= 1
			bot["carried"] = int(bot["carried"]) + 1
			bot["steal_clock"] = 4.5
			_toast("%s TI UKRADL KOSTKU!" % str(node.name))
			if int(bot["carried"]) >= 6:
				returning = true
		bot["returning"] = returning
		_bots[i] = bot

func _find_nearest_bot_to_rob(from_position: Vector3) -> int:
	var best_index := -1
	var best_distance := 4.2
	for i in range(_bots.size()):
		var bot: Dictionary = _bots[i]
		if int(bot.get("carried", 0)) <= 0:
			continue
		var node: Node3D = bot["node"]
		var distance := from_position.distance_to(node.global_position)
		if distance <= best_distance:
			best_distance = distance
			best_index = i
	return best_index

func _update_steal_ui() -> void:
	if not is_instance_valid(_steal_button):
		return
	if not _match_active:
		_steal_button.visible = false
		_steal_target_index = -1
		return
	_steal_button.visible = true
	_steal_target_index = _find_nearest_bot_to_rob(_player.global_position)
	if _steal_target_index >= 0:
		var target: Dictionary = _bots[_steal_target_index]
		var available := mini(2, int(target.get("carried", 0)))
		_steal_button.text = "UKRÁST\n%d KOSTKY" % available
		_steal_button.disabled = _steal_cooldown > 0.0
	else:
		_steal_button.text = "KRÁST\nPŘIBLIŽ SE"
		_steal_button.disabled = true

func _on_steal_pressed() -> void:
	if not _match_active or _steal_cooldown > 0.0:
		return
	var target_index := _find_nearest_bot_to_rob(_player.global_position)
	if target_index < 0:
		_update_steal_ui()
		return
	var bot: Dictionary = _bots[target_index]
	var amount := mini(2, int(bot.get("carried", 0)))
	if amount <= 0:
		return
	bot["carried"] = int(bot["carried"]) - amount
	_bots[target_index] = bot
	_carried_blocks += amount
	_steal_cooldown = 1.6
	_toast("UKRADL JSI %d KOSTKY OD %s!" % [amount, str(bot["node"].name)])
	_update_hud()

func _move_bot(node: Node3D, direction: Vector3, speed: float, delta: float) -> void:
	if direction.length() < 0.05:
		return
	var normalized := direction.normalized()
	node.global_position += normalized * speed * delta
	node.global_position.x = clampf(node.global_position.x, -ARENA_HALF + 1.0, ARENA_HALF - 1.0)
	node.global_position.z = clampf(node.global_position.z, -ARENA_HALF + 1.0, ARENA_HALF - 1.0)
	node.rotation.y = atan2(-normalized.x, -normalized.z)

func _add_house_block(house: Dictionary) -> void:
	var root: Node3D = house["root"]
	var parts: Array = house["parts"]
	var count := int(house["count"])
	if count > 0 and count % HOUSE_SLOTS.size() == 0:
		_add_roof(house, int(count / HOUSE_SLOTS.size()) - 1)
	var slot: Vector2 = HOUSE_SLOTS[count % HOUSE_SLOTS.size()]
	var floor_index := int(count / HOUSE_SLOTS.size())
	var color: Color = house["color"]
	var shade := color.lightened(0.10) if count % 3 == 0 else (color.darkened(0.08) if count % 3 == 1 else color)
	var block := _add_box(root, Vector3(0.99, 0.94, 0.99), Vector3(slot.x, 0.48 + float(floor_index) * 1.02, slot.y), _mat(shade))
	parts.append(block)
	house["parts"] = parts
	house["count"] = count + 1
	if int(house["count"]) == 12 or int(house["count"]) == 24 or int(house["count"]) == 36:
		_add_roof(house, floor_index)
	if int(house["count"]) % 6 == 0:
		_add_house_flag(house)

func _add_roof(house: Dictionary, level: int) -> void:
	var root: Node3D = house["root"]
	var parts: Array = house["parts"]
	var color: Color = house["roof_color"]
	var y := 1.15 + float(level) * 1.02
	var left := _add_box(root, Vector3(2.42, 0.24, 4.5), Vector3(-0.95, y, 0), _mat(color), Vector3(0, 0, -27))
	var right := _add_box(root, Vector3(2.42, 0.24, 4.5), Vector3(0.95, y, 0), _mat(color), Vector3(0, 0, 27))
	parts.append(left)
	parts.append(right)
	house["parts"] = parts

func _add_house_flag(house: Dictionary) -> void:
	var root: Node3D = house["root"]
	var parts: Array = house["parts"]
	var flag := _add_box(root, Vector3(0.10, 1.1, 0.10), Vector3(2.1, 2.0 + float(int(house["count"]) / 12) * 1.02, -1.7), _mat(Color("#6c725e")))
	var fabric := _add_box(root, Vector3(0.75, 0.44, 0.09), Vector3(2.47, 2.18 + float(int(house["count"]) / 12) * 1.02, -1.7), _mat(Color("#f4d16e")))
	parts.append(flag)
	parts.append(fabric)
	house["parts"] = parts

func _update_camera(delta: float) -> void:
	if not is_instance_valid(_camera) or not is_instance_valid(_player):
		return
	var target_position := _player.global_position + Vector3(0.0, 23.0, 23.5)
	_camera.global_position = _camera.global_position.lerp(target_position, clampf(delta * 3.8, 0.0, 1.0))
	_camera.look_at(_player.global_position + Vector3(0.0, 0.9, -4.5), Vector3.UP)

func _update_hud() -> void:
	if not is_instance_valid(_timer_label):
		return
	_timer_label.text = Rules.seconds_to_clock(_remaining_time)
	_blocks_label.text = "KOSTKY  %d" % _carried_blocks
	_house_label.text = "DŮM  %d" % int(_player_house.get("count", 0))
	_credits_label.text = "KREDITY  %d" % _credits
	var entries: Array = [{"name":"TY", "score":int(_player_house.get("count", 0)), "is_player":true}]
	for bot in _bots:
		entries.append({"name":str(bot["node"].name), "score":int(bot["house"].get("count", 0)), "is_player":false})
	var ranked := Rules.sort_scores(entries)
	var lines := "POŘADÍ\n"
	for i in range(ranked.size()):
		var marker := "▶ " if bool(ranked[i].get("is_player", false)) else ""
		lines += "%d. %s%s  %d\n" % [i + 1, marker, str(ranked[i]["name"]), int(ranked[i]["score"])]
	_leaderboard_label.text = lines
	_update_steal_ui()

func _toast(message: String) -> void:
	if is_instance_valid(_toast_label):
		_toast_label.text = message
		_toast_time = 1.8

func _save_profile() -> void:
	var file := ConfigFile.new()
	file.set_value("profile", "credits", _credits)
	file.save("user://buildio.save")

func _load_profile() -> void:
	var file := ConfigFile.new()
	var result := file.load("user://buildio.save")
	if result == OK:
		_credits = maxi(0, int(file.get_value("profile", "credits", 0)))
	else:
		_credits = 0

func _label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.08, 0.1, 0.40))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _panel_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style

func _mat(color: Color, roughness: float = 0.86, metallic: float = 0.0, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if emission != Color.BLACK:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 0.55
	return material

func _add_box(parent: Node3D, box_size: Vector3, point: Vector3, material: Material, rotation_degrees: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = point
	instance.rotation_degrees = rotation_degrees
	parent.add_child(instance)
	return instance

func _add_cylinder(parent: Node3D, radius: float, height: float, point: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = point
	parent.add_child(instance)
	return instance

func _add_sphere(parent: Node3D, radius: float, point: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 8
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = point
	parent.add_child(instance)
	return instance
