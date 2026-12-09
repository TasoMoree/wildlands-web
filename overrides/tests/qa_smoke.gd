extends SceneTree

const StateScript = preload("res://scripts/game_state.gd")

var checks_passed := 0
var checks_failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var state = StateScript.new()
	state.save_data = StateScript.DEFAULT_SAVE.duplicate(true)
	state.player_position = StateScript.START_POSITION
	state.world_enabled = true
	state._build_resource_nodes()
	state._build_wildlife()

	_check("five biomes remain", StateScript.BIOMES.size() == 5)
	_check("five bosses remain", StateScript.BOSSES.size() == 5)
	_check("six weapons remain", StateScript.WEAPONS.size() == 6)
	_check("resource nodes are generated", state.resource_nodes.size() >= 150)
	_check("wildlife population is generated", state.wildlife.size() == 55)
	_check("five discovery landmarks are defined", StateScript.DISCOVERY_SITES.size() == 5)

	var wolves_outside_camp := true
	for animal in state.wildlife:
		if str(animal.get("kind", "")) == "wolf":
			var wolf_position: Vector2 = animal["position"]
			if wolf_position.distance_to(StateScript.CAMP_POSITION) <= StateScript.SAFE_CAMP_RADIUS + 80.0:
				wolves_outside_camp = false
	_check("wolves do not spawn inside the camp buffer", wolves_outside_camp)

	# Discovery: one visit gives a persistent reward and the first companion dog.
	var first_site: Dictionary = StateScript.DISCOVERY_SITES[0]
	state.player_position = Vector2(float(first_site["x"]), float(first_site["y"]))
	_check("first landmark can be discovered", str(state.nearby_discovery_site(150.0).get("id", "")) == str(first_site["id"]))
	state.discover_nearby_site()
	_check("discovery is saved", state.discovery_count() == 1 and state.is_discovery_found(str(first_site["id"])))
	_check("first discovery unlocks the companion dog", bool(state.save_data.get("dog_unlocked", false)))
	state.discover_nearby_site()
	_check("a discovered landmark cannot be claimed twice", state.discovery_count() == 1)

	# Friendly wildlife: the animal gives a small gift, no damage is dealt, and it cannot be farmed repeatedly.
	state.save_data = StateScript.DEFAULT_SAVE.duplicate(true)
	state.player_position = Vector2(700.0, 900.0)
	state.wildlife.clear()
	state.wildlife.append({
		"id": 9001,
		"kind": "sheep",
		"position": state.player_position + Vector2(18.0, 0.0),
		"direction": Vector2.LEFT,
		"wander_left": 3.0,
		"alive": true,
		"hp": 18,
		"respawn_left": 0.0,
		"attack_left": 0.0
	})
	var wool_before := state.inventory_count("wool")
	state.befriend_nearest_animal()
	_check("greeting an animal increments friendly encounters", int(state.save_data.get("wildlife_befriended", 0)) == 1)
	_check("friendly sheep gives wool", state.inventory_count("wool") == wool_before + 1)
	_check("friendly animal is marked and shown with a heart", bool(state.wildlife[0].get("befriended", false)) and float(state.wildlife[0].get("friend_glow_left", 0.0)) > 0.0)
	state.befriend_nearest_animal()
	_check("same animal cannot be rewarded repeatedly", int(state.save_data.get("wildlife_befriended", 0)) == 1)

	var friendly_quest: Dictionary = {}
	for quest in StateScript.QUESTS:
		if str(quest.get("id", "")) == "q-hunter":
			friendly_quest = quest
	state.save_data["wildlife_befriended"] = 5
	_check("friendly wildlife quest completes after five greetings", not friendly_quest.is_empty() and state.is_quest_done(friendly_quest))

	# Wolves now retreat instead of chasing or damaging the player.
	state.save_data["hp"] = 100
	state.player_position = Vector2(900.0, 900.0)
	state._spawn_protection_left = 0.0
	state.wildlife.clear()
	state.wildlife.append({
		"id": 9999,
		"kind": "wolf",
		"position": state.player_position + Vector2(150.0, 0.0),
		"direction": Vector2.LEFT,
		"wander_left": 3.0,
		"alive": true,
		"hp": 38,
		"respawn_left": 0.0,
		"attack_left": 0.0
	})
	state._update_wildlife(0.5)
	var wolf_after: Vector2 = state.wildlife[0]["position"]
	_check("wolf retreats from the player", wolf_after.distance_to(state.player_position) > 150.0)
	_check("wolf never damages the player", int(state.save_data["hp"]) == 100)

	# Existing safety, boss combat, and weapon progression remain intact.
	state.save_data = StateScript.DEFAULT_SAVE.duplicate(true)
	state.player_position = StateScript.START_POSITION
	state.world_enabled = true
	state._build_resource_nodes()
	state._build_wildlife()
	state.begin_exploration()
	_check("entering the world enables play", state.world_enabled)
	_check("spawn protection starts at 20 seconds", state.spawn_protection_seconds() == 20)
	_check("spawn protection is active", state.is_player_protected())

	state.save_data["hp"] = 100
	state.player_position = StateScript.CAMP_POSITION
	state._spawn_protection_left = 0.0
	state.boss_windup = 0.3
	state._boss_attack_cooldown = 0.0
	state._update_boss_ai(0.5)
	_check("boss windup is cancelled in camp safe zone", is_equal_approx(state.boss_windup, 0.0))
	_check("bosses cannot damage the player inside camp safe zone", int(state.save_data["hp"]) == 100)

	state.player_position = StateScript.CAMP_POSITION + Vector2(310.0, 0.0)
	state._spawn_protection_left = 5.0
	_check("spawn protection remains active outside camp", state.is_player_protected())

	# Every gameplay sprite and every new landmark is present in the Godot project.
	var required_sprites := [
		"player_adventurer.png",
		"npc_ranger.png",
		"npc_merchant.png",
		"npc_blacksmith.png",
		"animal_deer.png",
		"animal_sheep.png",
		"animal_boar.png",
		"animal_wolf.png",
		"companion_dog.png",
		"boss_root_giant.png",
		"boss_crystal_guardian.png",
		"boss_stone_titan.png",
		"boss_ice_queen.png",
		"boss_fire_dragon.png",
		"camp_tent.png",
		"camp_pavilion.png",
		"camp_lodge.png",
		"wildlands_064_forest_ancient_tree.png",
		"wildlands_064_crystal_cave_entrance.png",
		"wildlands_064_mountain_watchtower.png",
		"wildlands_064_ice_shrine.png",
		"wildlands_064_volcano_altar.png"
	]
	for sprite_name in required_sprites:
		_check("sprite file exists: " + sprite_name, FileAccess.file_exists("res://assets/sprites/" + sprite_name))
	_check("default player uses dedicated sprite", str(StateScript.PLAYER_SKINS["ranger"]["sprite"]) == "player_adventurer")
	_check("project version is 0.6.4", ProjectSettings.get_setting("application/config/version") == "0.6.4")

	print("WILDLANDS 0.6.4 QA: %d passed, %d failed" % [checks_passed, checks_failed])
	state.free()
	quit(0 if checks_failed == 0 else 1)

func _check(label: String, condition: bool) -> void:
	if condition:
		checks_passed += 1
		print("PASS · " + label)
	else:
		checks_failed += 1
		push_error("FAIL · " + label)
