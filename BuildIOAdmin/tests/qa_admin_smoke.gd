extends SceneTree

const MainScene = preload("res://scenes/main.tscn")
const ADMIN_PIN := "MUPZO-TEST-7182"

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
	game.call("_show_admin_login")
	var pin_input := game.get("_overlay").find_child("AdminPinInput", true, false) as LineEdit
	_check("admin login masks the access code", pin_input != null and pin_input.secret)
	_check("admin PIN field explicitly allows touch keyboard", pin_input != null and pin_input.virtual_keyboard_enabled and pin_input.virtual_keyboard_show_on_focus and pin_input.editable)
	game.call("_verify_admin_pin", "WRONG-CODE")
	_check("wrong code does not unlock admin tools", not bool(game.get("_admin_authenticated")))
	game.call("_verify_admin_pin", ADMIN_PIN)
	_check("correct code unlocks admin tools", bool(game.get("_admin_authenticated")))
	game.call("_admin_unlock_all_maps")
	_check("admin unlocks all seven maps", int(game.get("_unlocked_level")) == 7)
	game.call("_admin_set_rebirths", 25)
	_check("admin can set Rebirth balance", int(game.get("_rebirths")) == 25)
	game.call("_admin_add_credits")
	_check("admin can grant test credits", int(game.get("_credits")) >= 1000)
	game.call("_admin_launch_level", 7)
	_check("admin can start map seven directly", int(game.get("_current_level")) == 7 and bool(game.get("_match_active")))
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
