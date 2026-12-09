extends SceneTree

const MainScene = preload("res://scenes/main.tscn")
var passed := 0
var failed := 0
var watchdog: Timer

func _initialize() -> void:
	watchdog = Timer.new()
	watchdog.one_shot = true
	watchdog.wait_time = 20.0
	watchdog.autostart = true
	root.add_child(watchdog)
	watchdog.timeout.connect(func(): quit(1))
	call_deferred("_run")

func _run() -> void:
	var game = MainScene.instantiate()
	root.add_child(game)
	var script_source: String = game.get_script().get_source_code()
	_check("admin copy has a separate app identity", str(ProjectSettings.get_setting("application/config/name")) == "BUILD.IO ADMIN TEST")
	_check("admin copy has an isolated save namespace", script_source.contains("user://buildio_admin_test.save"))
	_check("admin access begins locked", not bool(game.get("_admin_authenticated")))
	game.call("_open_admin_panel")
	var admin_input: Node = game.get("_overlay").find_child("AdminPinInput", true, false)
	_check("admin tools open without any text input", admin_input == null and bool(game.get("_admin_authenticated")))
	var panel_buttons: Array[Node] = game.get("_overlay").find_children("*", "Button", true, false)
	_check("admin panel provides direct test controls", panel_buttons.size() >= 10)
	game.call("_admin_unlock_all_maps")
	_check("admin unlocks all seven maps", int(game.get("_unlocked_level")) == 7)
	game.call("_admin_set_rebirths", 25)
	_check("admin can set Rebirth balance", int(game.get("_rebirths")) == 25)
	game.call("_admin_add_credits")
	_check("admin can grant test credits", int(game.get("_credits")) >= 1000)
	game.call("_admin_launch_level", 7)
	_check("admin can start map seven directly", int(game.get("_current_level")) == 7 and bool(game.get("_match_active")))
	game.call("_show_pause_menu")
	_check("admin pause menu freezes active match", bool(game.get("_match_paused")) and not bool(game.get("_joystick").visible))
	var pause_buttons: Array[Node] = game.get("_overlay").find_children("*", "Button", true, false)
	var has_admin_map_select := false
	for node in pause_buttons:
		var button := node as Button
		if button != null and button.text == "ADMIN MAP SELECT · 7 MAP":
			has_admin_map_select = true
	_check("admin pause menu exposes direct map selector", has_admin_map_select)
	game.call("_open_admin_panel")
	_check("admin map selector keeps match paused while choosing", bool(game.get("_match_paused")) and bool(game.get("_admin_authenticated")))
	game.call("_admin_launch_level", 3)
	_check("admin can jump from pause directly into map three", int(game.get("_current_level")) == 3 and bool(game.get("_match_active")) and not bool(game.get("_match_paused")))
	game.call("_leave_match_to_menu")
	game.call("_admin_reset_progress")
	_check("admin reset clears only test progression", int(game.get("_current_level")) == 1 and int(game.get("_unlocked_level")) == 1 and int(game.get("_rebirths")) == 0 and int(game.get("_credits")) == 0)
	game.call("_admin_lock")
	_check("admin panel can be locked again", not bool(game.get("_admin_authenticated")))
	print("BUILD.IO ADMIN QA: %d passed, %d failed" % [passed, failed])
	game.queue_free()
	watchdog.stop()
	quit(0 if failed == 0 else 1)

func _check(description: String, condition: bool) -> void:
	if condition:
		passed += 1
		print("PASS · " + description)
	else:
		failed += 1
		push_error("FAIL · " + description)
