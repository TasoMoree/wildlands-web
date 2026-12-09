extends SceneTree

const Rules = preload("res://scripts/game_rules.gd")
const MainScene = preload("res://scenes/main.tscn")

var passed := 0
var failed := 0
var watchdog: Timer

func _initialize() -> void:
	watchdog = Timer.new()
	watchdog.one_shot = true
	watchdog.wait_time = 35.0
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

	var legacy_profile := ConfigFile.new()
	legacy_profile.set_value("profile", "save_version", 2)
	legacy_profile.set_value("profile", "unlocked_level", 2)
	legacy_profile.set_value("profile", "current_level", 2)
	legacy_profile.set_value("profile", "credits", 60)
	legacy_profile.set_value("profile", "player_name", "LEGACY TESTER")
	legacy_profile.set_value("profile", "skin", 3)
	legacy_profile.set_value("profile", "rebirths", 4)
	legacy_profile.set_value("profile", "ad_blocks_boost_time", 15.0)
	legacy_profile.set_value("profile", "ad_speed_boost_time", 15.0)
	legacy_profile.set_value("profile", "sound_enabled", true)
	legacy_profile.set_value("profile", "music_volume", 0.25)
	legacy_profile.set_value("profile", "sfx_volume", 0.35)
	legacy_profile.set_value("profile", "upgrade_speed", 2)
	_check("legacy pre-release test save can be prepared", legacy_profile.save("user://buildio.save") == OK)

	var game = MainScene.instantiate()
	root.add_child(game)
	_check("main 3D scene instantiates", game is Node3D)
	_check("main menu is shown on launch", is_instance_valid(game.get("_overlay")))
	_check("main menu has a bounded scroll area for mobile screens", game.get("_overlay").find_child("MenuScroll", true, false) != null)
	_check("version 1.0 hides the demo shop", not _contains_button_text(game.get("_overlay"), "SHOP"))
	_check("version 1.0 hides simulated rewarded ads", not _contains_button_text(game.get("_overlay"), "BONUSY ZA REKLAMU"))
	_check("legacy profile migration preserves the player name", str(game.get("_player_name")) == "LEGACY TESTER")
	_check("legacy profile migration preserves the selected skin", int(game.get("_selected_skin")) == 3)
	_check("legacy profile migration preserves sound preferences", bool(game.get("_sound_enabled")) and is_equal_approx(float(game.get("_music_volume")), 0.25) and is_equal_approx(float(game.get("_sfx_volume")), 0.35))
	_check("legacy profile migration locks maps after the first", int(game.get("_unlocked_level")) == 1 and int(game.get("_current_level")) == 1)
	_check("legacy profile migration clears old credits and Rebirths", int(game.get("_credits")) == 0 and int(game.get("_rebirths")) == 0)
	_check("legacy profile migration clears both 2x demo boosts", float(game.get("_ad_blocks_boost_time")) == 0.0 and float(game.get("_ad_speed_boost_time")) == 0.0)
	_check("legacy profile migration clears old permanent upgrades", int(game.get("_upgrade_levels").get("speed", 0)) == 0 and int(game.get("_upgrade_levels").get("build", 0)) == 0 and int(game.get("_upgrade_levels").get("magnet", 0)) == 0)
	var migrated_profile := ConfigFile.new()
	_check("new public profile file is created after migration", migrated_profile.load("user://buildio_public_v1.save") == OK and int(migrated_profile.get_value("profile", "save_version", 0)) == 3)
	_check("background music player is initialized", is_instance_valid(game.get("_music_player")))
	_check("four sound-effect voices are ready", game.get("_sfx_players").size() == 4)
	game.call("_ensure_audio_started")
	var music_stream := game.get("_music_player").stream as AudioStreamWAV
	_check("soft original background track is a looping WAV stream", music_stream != null and music_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and music_stream.data.size() > 0)
	game.call("_play_sfx", "pickup")
	_check("pickup sound effect is generated and cached", game.get("_sfx_stream_cache").has("pickup"))
	game.call("_show_settings_menu")
	_check("separate settings screen opens", is_instance_valid(game.get("_overlay")))
	game.call("_set_music_volume", 0.0)
	_check("music slider at zero fully stops background music", is_equal_approx(float(game.get("_music_volume")), 0.0) and not bool(game.get("_music_player").playing))
	game.call("_set_music_volume", 45.0)
	_check("music slider restores music playback", is_equal_approx(float(game.get("_music_volume")), 0.45) and bool(game.get("_music_player").playing))
	game.call("_set_sfx_volume", 0.0)
	_check("effects slider can mute sound effects independently", is_equal_approx(float(game.get("_sfx_volume")), 0.0))
	game.call("_set_sfx_volume", 55.0)
	game.call("_toggle_sound")
	_check("master sound toggle disables and stops background music", not bool(game.get("_sound_enabled")) and not bool(game.get("_music_player").playing))
	game.call("_toggle_sound")
	_check("master sound toggle turns audio back on", bool(game.get("_sound_enabled")) and bool(game.get("_music_player").playing))
	game.call("_back_from_settings")
	game.call("_show_profile_menu")
	_check("profile menu has a name input", is_instance_valid(game.get("_profile_name_input")))
	game.get("_profile_name_input").text = "DRAFT BUILDER"
	game.call("_change_skin", 1)
	_check("changing skin keeps the unsaved player name", str(game.get("_profile_name_input").text) == "DRAFT BUILDER")
	game.call("_commit_profile_changes", "QA BUILDER")
	_check("player can save a custom name", str(game.get("_player_name")) == "QA BUILDER")
	_check("player can change character skin", int(game.get("_selected_skin")) == 4)
	game.call("_show_main_menu")
	game.call("_show_shop_menu")
	_check("shop screen opens from the main menu", is_instance_valid(game.get("_overlay")))
	game.call("_show_purchase_notice", 5)
	_check("shop purchase demo notice opens without billing", is_instance_valid(game.get("_overlay")))
	game.call("_show_reward_menu")
	_check("rewarded boost screen opens", is_instance_valid(game.get("_overlay")))
	game.call("_request_rewarded_ad", "blocks")
	_check("choosing block boost opens ad flow without granting reward", float(game.get("_ad_blocks_boost_time")) == 0.0 and str(game.get("_pending_rewarded_boost")) == "blocks")
	game.call("_on_rewarded_ad_completed", "speed")
	_check("wrong reward callback cannot grant another selected boost", float(game.get("_ad_speed_boost_time")) == 0.0 and float(game.get("_ad_blocks_boost_time")) == 0.0)
	game.call("_on_rewarded_ad_completed", "blocks")
	_check("block boost is granted only after rewarded-ad completion callback", is_equal_approx(float(game.get("_ad_blocks_boost_time")), 15.0))
	game.call("_request_rewarded_ad", "speed")
	_check("speed boost selection does not grant reward before ad completion", float(game.get("_ad_speed_boost_time")) == 0.0)
	game.call("_on_rewarded_ad_completed", "speed")
	_check("speed boost is granted after rewarded-ad completion for 15 seconds", is_equal_approx(float(game.get("_ad_speed_boost_time")), 15.0))
	_check("rewarded speed boost doubles movement speed", float(game.call("_player_current_speed")) >= 18.8)
	game.set("_ad_blocks_boost_time", 0.0)
	game.set("_ad_speed_boost_time", 0.0)

	var player: Variant = game.get("_player")
	_check("player character is created", is_instance_valid(player))
	var bots_value: Variant = game.get("_bots")
	var bot_count: int = bots_value.size() if typeof(bots_value) == TYPE_ARRAY else 0
	_check("seven bot builders are created", bot_count == 7)
	var pickups_value: Variant = game.get("_pickups")
	var pickup_count: int = pickups_value.size() if typeof(pickups_value) == TYPE_ARRAY else 0
	_check("optimized arena starts with a healthy supply of collectible blocks", pickup_count >= 55 and pickup_count <= 56)
	var key_light: DirectionalLight3D = game.get("_world_root").get_node_or_null("KeyLight") as DirectionalLight3D
	_check("Web lighting avoids expensive real-time shadows", key_light != null and not key_light.shadow_enabled)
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
	var timer_before_map_menu := float(game.get("_remaining_time"))
	game.call("_show_level_menu")
	_check("opening map selector during a match automatically pauses it", bool(game.get("_match_paused")))
	_check("map selector hides gameplay touch controls", not bool(game.get("_joystick").visible) and not bool(game.get("_steal_button").visible))
	game.call("_process", 1.0)
	_check("match timer stays frozen while map selector is open", is_equal_approx(float(game.get("_remaining_time")), timer_before_map_menu))
	game.call("_resume_match")
	_check("resuming from map selector returns to the active match", bool(game.get("_match_active")) and not bool(game.get("_match_paused")) and bool(game.get("_joystick").visible))
	_check("pause button is visible during a match", bool(game.get("_pause_button").visible))
	var timer_before_pause := float(game.get("_remaining_time"))
	game.call("_show_pause_menu")
	_check("pause menu opens and freezes match state", bool(game.get("_match_paused")) and not bool(game.get("_pause_button").visible))
	game.call("_process", 1.0)
	_check("match timer does not tick while paused", is_equal_approx(float(game.get("_remaining_time")), timer_before_pause))
	game.call("_show_settings_menu", true)
	_check("settings can be opened from pause without resuming the match", bool(game.get("_match_paused")))
	game.call("_back_from_settings")
	_check("back from settings returns to the paused match", bool(game.get("_match_paused")) and is_instance_valid(game.get("_overlay")))
	game.call("_resume_match")
	_check("resume button restores the running match and pause button", not bool(game.get("_match_paused")) and bool(game.get("_pause_button").visible))
	game.call("_clear_pickups")
	game.call("_spawn_chest")
	game.call("_spawn_boost")
	var special_pickups: Array = game.get("_pickups")
	var found_chest := false
	var found_boost := false
	var chest_value := 0
	for item in special_pickups:
		if str(item.get("type", "")) == "chest":
			found_chest = true
			chest_value = int(item.get("value", 0))
		if str(item.get("type", "")) == "boost":
			found_boost = true
	_check("treasure chest spawns with one to five blocks", found_chest and chest_value >= 1 and chest_value <= 5)
	_check("temporary speed boost can spawn", found_boost)
	game.call("_clear_pickups")
	game.call("_spawn_boost")
	var boost_pickup: Dictionary = game.get("_pickups")[0]
	player = game.get("_player")
	player.global_position = boost_pickup["node"].global_position
	game.call("_collect_for_player")
	_check("speed boost activates when collected", float(game.get("_player_boost_time")) > 0.0)
	game.call("_clear_pickups")
	game.call("_spawn_chest")
	var chest_pickup: Dictionary = game.get("_pickups")[0]
	var chest_reward := int(chest_pickup["value"])
	player.global_position = chest_pickup["node"].global_position
	game.set("_carried_blocks", 0)
	game.call("_collect_for_player")
	_check("opening a chest awards its block contents", int(game.get("_carried_blocks")) == chest_reward)
	game.call("_clear_pickups")
	game.call("_spawn_pickup")
	var rewarded_pickup: Dictionary = game.get("_pickups")[0]
	var rewarded_pickup_value := int(rewarded_pickup["value"])
	player = game.get("_player")
	player.global_position = rewarded_pickup["node"].global_position
	game.set("_carried_blocks", 0)
	game.set("_ad_blocks_boost_time", 120.0)
	game.call("_collect_for_player")
	_check("2x block reward doubles normal and golden pickup values", int(game.get("_carried_blocks")) == rewarded_pickup_value * 2)
	game.set("_ad_blocks_boost_time", 0.0)
	game.call("_clear_pickups")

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

	var level_one_bot_speed := float(game.get("_bots")[0]["speed"])
	game.call("_finish_match")
	_check("match ends cleanly", not bool(game.get("_match_active")))
	_check("results overlay is shown", is_instance_valid(game.get("_overlay")))
	_check("credits are awarded after a result", int(game.get("_credits")) >= 10)
	_check("winning level one unlocks level two", int(game.get("_unlocked_level")) == 2)
	game.call("_select_level", 2)
	_check("level two launches its own match", int(game.get("_current_level")) == 2 and bool(game.get("_match_active")))
	_check("level two keeps seven rivals", game.get("_bots").size() == 7)
	_check("level two opponents are tougher than level one", float(game.get("_bots")[0]["speed"]) > level_one_bot_speed)
	var level_two_house: Dictionary = game.get("_player_house")
	level_two_house["count"] = 100
	game.set("_player_house", level_two_house)
	var level_two_bots: Array = game.get("_bots")
	for bot_index in range(level_two_bots.size()):
		var bot_data: Dictionary = level_two_bots[bot_index]
		var bot_house: Dictionary = bot_data["house"]
		bot_house["count"] = 0
		bot_data["house"] = bot_house
		level_two_bots[bot_index] = bot_data
	game.set("_bots", level_two_bots)
	game.set("_game_over", false)
	game.set("_match_active", true)
	game.call("_finish_match")
	_check("level three unlocks after winning level two", int(game.get("_unlocked_level")) >= 3)
	var level_two_bot_speed := float(game.get("_bots")[0]["speed"])
	game.call("_select_level", 3)
	_check("level three loads a different map and tougher bots", int(game.get("_current_level")) == 3 and float(game.get("_bots")[0]["speed"]) > level_two_bot_speed)
	game.call("_select_level", 7)
	_check("locked level seven cannot be selected early", int(game.get("_current_level")) == 3)
	game.set("_unlocked_level", 7)
	game.call("_select_level", 7)
	_check("all seven maps can be selected once unlocked", int(game.get("_current_level")) == 7)
	_check("expert map opponents are faster than level three", float(game.get("_bots")[0]["speed"]) > level_two_bot_speed)
	game.set("_current_level", 5)
	game.set("_unlocked_level", 7)
	game.set("_wins_toward_rebirth", [1, 2, 3, 4])
	game.set("_rebirths", 0)
	var player_house_for_rebirth: Dictionary = game.get("_player_house")
	player_house_for_rebirth["count"] = 100
	game.set("_player_house", player_house_for_rebirth)
	var bot_entries_for_rebirth: Array = game.get("_bots")
	for bot_index in range(bot_entries_for_rebirth.size()):
		var bot_data: Dictionary = bot_entries_for_rebirth[bot_index]
		var bot_house: Dictionary = bot_data["house"]
		bot_house["count"] = 0
		bot_data["house"] = bot_house
		bot_entries_for_rebirth[bot_index] = bot_data
	game.set("_bots", bot_entries_for_rebirth)
	game.set("_game_over", false)
	game.set("_match_active", true)
	game.call("_finish_match")
	_check("five different map victories award a rebirth", int(game.get("_rebirths")) == 1)
	_check("rebirth cycle progress resets after reward", game.get("_wins_toward_rebirth").size() == 0)
	_check("rebirth relocks every map except the first", int(game.get("_unlocked_level")) == 1)
	_check("rebirth sends the next map selection back to map one", int(game.get("_current_level")) == 1)
	game.call("_select_level", 2)
	_check("map two stays locked after rebirth until map one is won again", int(game.get("_current_level")) == 1 and int(game.get("_unlocked_level")) == 1)
	_check("rebirth keeps permanent upgrades untouched", int(game.get("_upgrade_levels").get("speed", 0)) == 0)
	game.set("_rebirths", 10)
	game.call("_buy_upgrade", "speed")
	_check("rebirth can purchase a permanent speed upgrade", int(game.get("_upgrade_levels").get("speed", 0)) == 1 and int(game.get("_rebirths")) == 9)
	_check("speed upgrade increases player movement", float(game.call("_player_speed_multiplier")) > 1.0)
	game.call("_buy_upgrade", "build")
	_check("rebirth can purchase faster building", float(game.call("_player_build_interval")) < 0.48)
	game.call("_buy_upgrade", "magnet")
	_check("rebirth can purchase longer pickup range", float(game.call("_player_pickup_radius")) > 1.95)
	game.set("_matches_since_interstitial", 2)
	_check("version 1.0 never schedules a simulated interstitial", not bool(game.call("_should_show_interstitial")))
	game.set("_matches_since_interstitial", 3)
	_check("version 1.0 remains ad-free regardless of match count", not bool(game.call("_should_show_interstitial")))
	game.call("_on_results_continue")
	_check("continuing after results returns straight to the clean main menu", is_instance_valid(game.get("_overlay")) and _contains_button_text(game.get("_overlay"), "HRÁT HRU"))
	game.call("_show_main_menu")
	game.call("_save_profile")

	print("BUILD.IO QA: %d passed, %d failed" % [passed, failed])
	game.queue_free()
	watchdog.stop()
	quit(0 if failed == 0 else 1)

func _contains_button_text(node: Node, expected_text: String) -> bool:
	if node is Button and (node as Button).text.contains(expected_text):
		return true
	for child in node.get_children():
		if _contains_button_text(child, expected_text):
			return true
	return false

func _check(description: String, condition: bool) -> void:
	if condition:
		passed += 1
		print("PASS · " + description)
	else:
		failed += 1
		push_error("FAIL · " + description)
