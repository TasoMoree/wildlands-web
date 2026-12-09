extends SceneTree

const Rules = preload("res://scripts/game_rules.gd")
const MainScene = preload("res://scenes/main.tscn")

var passed := 0
var failed := 0
var watchdog: Timer

func _initialize() -> void:
	watchdog = Timer.new()
	watchdog.one_shot = true
	watchdog.wait_time = 25.0
	watchdog.autostart = true
	root.add_child(watchdog)
	watchdog.timeout.connect(_on_watchdog_timeout)
	call_deferred("_run")

func _on_watchdog_timeout() -> void:
	push_error("BUILD.IO QA timed out before reaching its final checks.")
	quit(1)

func _run() -> void:
	_check("basic blocks add one building unit", Rules.block_points(false) == 1)
	_check("golden blocks add three building units", Rules.block_points(true) == 3)
	_check("first place gets 60 credits", Rules.reward_for_rank(1) == 60)
	_check("second place gets 35 credits", Rules.reward_for_rank(2) == 35)
	_check("fourth place gets 10 credits", Rules.reward_for_rank(4) == 10)
	_check("invalid rank gets no credits", Rules.reward_for_rank(8) == 0)
	_check("two minute timer formats as 02:00", Rules.seconds_to_clock(120.0) == "02:00")
	_check("one second timer formats as 00:01", Rules.seconds_to_clock(1.0) == "00:01")

	var ranked := Rules.sort_scores([
		{"name":"MIA", "score":8},
		{"name":"TY", "score":12},
		{"name":"LEO", "score":4}
	])
	_check("leaderboard sorts highest house first", str(ranked[0]["name"]) == "TY")
	_check("leaderboard keeps all placements", ranked.size() == 3)

	var game = MainScene.instantiate()
	root.add_child(game)
	_check("main 3D scene instantiates", game is Node3D)

	var player: Variant = game.get("_player")
	_check("player character is created", is_instance_valid(player))
	var bots_value: Variant = game.get("_bots")
	var bot_count: int = bots_value.size() if typeof(bots_value) == TYPE_ARRAY else 0
	_check("seven bot builders are created", bot_count == 7)
	var pickups_value: Variant = game.get("_pickups")
	var pickup_count: int = pickups_value.size() if typeof(pickups_value) == TYPE_ARRAY else 0
	_check("larger arena starts with plenty of collectible blocks", pickup_count >= 55)
	_check("mobile steal button exists", is_instance_valid(game.get("_steal_button")))

	var house_value: Variant = game.get("_player_house")
	var has_house := typeof(house_value) == TYPE_DICTIONARY and int(house_value.get("count", -1)) == 0
	_check("player receives a home plot", has_house)

	game.call("_begin_match")
	_check("new match starts", bool(game.get("_match_active")))
	_check("match starts with two minutes", is_equal_approx(float(game.get("_remaining_time")), 120.0))
	var joystick: Variant = game.get("_joystick")
	_check("mobile joystick is shown in match", is_instance_valid(joystick) and bool(joystick.visible))
	_check("steal button is visible during a match", bool(game.get("_steal_button").visible))

	house_value = game.get("_player_house")
	if typeof(house_value) == TYPE_DICTIONARY:
		game.call("_add_house_block", house_value)
		game.call("_add_house_block", house_value)
	_check("building adds visible wall pieces", int(game.get("_player_house").get("count", 0)) == 2)
	_check("house has generated block meshes", game.get("_player_house").get("parts", []).size() >= 2)

	player = game.get("_player")
	if is_instance_valid(player):
		player.global_position = Vector3(-32.0, 0.0, 32.0)
	game.set("_carried_blocks", 2)
	game.call("_update_player_building", 0.6)
	_check("returning to plot automatically builds", int(game.get("_player_house").get("count", 0)) >= 3)
	_check("automatic building consumes carried blocks", int(game.get("_carried_blocks")) <= 2)

	var bots_for_steal: Array = game.get("_bots")
	var thief: Dictionary = bots_for_steal[0]
	var thief_node: Node3D = thief["node"]
	thief_node.global_position = player.global_position + Vector3(1.0, 0.0, 0.0)
	thief["carried"] = 4
	bots_for_steal[0] = thief
	game.set("_bots", bots_for_steal)
	game.set("_carried_blocks", 0)
	game.call("_update_steal_ui")
	game.call("_on_steal_pressed")
	var stolen_bots: Array = game.get("_bots")
	_check("player can steal up to two blocks from a nearby rival", int(game.get("_carried_blocks")) == 2 and int(stolen_bots[0]["carried"]) == 2)

	var counter_thief: Dictionary = stolen_bots[0]
	counter_thief["plot"] = player.global_position + Vector3(1.0, 0.0, 0.0)
	counter_thief["returning"] = true
	counter_thief["steal_clock"] = 0.0
	counter_thief["build_clock"] = 0.0
	stolen_bots[0] = counter_thief
	game.set("_bots", stolen_bots)
	game.set("_carried_blocks", 1)
	game.call("_update_bots", 0.1)
	var after_countersteal: Array = game.get("_bots")
	_check("opponents can steal carried blocks from the player", int(game.get("_carried_blocks")) == 0 and int(after_countersteal[0]["carried"]) >= 3)

	game.call("_finish_match")
	_check("match ends cleanly", not bool(game.get("_match_active")))
	_check("results overlay is shown", is_instance_valid(game.get("_overlay")))
	_check("credits are awarded after a result", int(game.get("_credits")) >= 10)

	print("BUILD.IO QA: %d passed, %d failed" % [passed, failed])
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
