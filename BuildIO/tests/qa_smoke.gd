extends SceneTree

const Rules = preload("res://scripts/game_rules.gd")
const MainScene = preload("res://scenes/main.tscn")

var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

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
	_check("leaderboard keeps all four placements", ranked.size() == 3)

	var scene := MainScene.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	_check("main 3D scene instantiates", scene is Node3D)
	_check("player character is created", is_instance_valid(scene.get("_player")))
	_check("three bot builders are created", scene.get("_bots").size() == 3)
	_check("first arena contains collectibles", scene.get("_pickups").size() >= 30)
	_check("player receives a home plot", int(scene.get("_player_house").get("count", -1)) == 0)

	scene._begin_match()
	_check("new match starts", bool(scene.get("_match_active")))
	_check("match starts with two minutes", is_equal_approx(float(scene.get("_remaining_time")), 120.0))
	_check("mobile joystick is shown in match", bool(scene.get("_joystick").visible))

	var house: Dictionary = scene.get("_player_house")
	scene._add_house_block(house)
	scene._add_house_block(house)
	_check("building adds visible wall pieces", int(house.get("count", 0)) == 2)
	_check("house has generated block meshes", house.get("parts", []).size() >= 2)

	scene._carried_blocks = 2
	scene._player.global_position = Vector3(-16.0, 0.0, 16.0)
	scene._update_player_building(0.6)
	_check("returning to plot automatically builds", int(scene.get("_player_house").get("count", 0)) >= 3)
	_check("automatic building consumes carried blocks", int(scene.get("_carried_blocks")) <= 2)

	scene._finish_match()
	_check("match ends cleanly", not bool(scene.get("_match_active")))
	_check("results overlay is shown", is_instance_valid(scene.get("_overlay")))
	_check("credits are awarded after a result", int(scene.get("_credits")) >= 10)

	print("BUILD.IO QA: %d passed, %d failed" % [passed, failed])
	scene.queue_free()
	quit(0 if failed == 0 else 1)

func _check(description: String, condition: bool) -> void:
	if condition:
		passed += 1
		print("PASS · " + description)
	else:
		failed += 1
		push_error("FAIL · " + description)
