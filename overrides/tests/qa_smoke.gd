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

	var wolves_outside_camp := true
	for animal in state.wildlife:
		if str(animal.get("kind", "")) == "wolf":
			var wolf_position: Vector2 = animal["position"]
			if wolf_position.distance_to(StateScript.CAMP_POSITION) <= StateScript.SAFE_CAMP_RADIUS + 80.0:
				wolves_outside_camp = false
	_check("wolves do not spawn inside the camp buffer", wolves_outside_camp)

	state.begin_exploration()
	_check("entering the world enables play", state.world_enabled)
	_check("spawn protection starts at 20 seconds", state.spawn_protection_seconds() == 20)
	_check("spawn protection is active", state.is_player_protected())

	state.save_data["hp"] = 100
	state.player_position = StateScript.CAMP_POSITION
	state._spawn_protection_left = 0.0
	state.wildlife.clear()
	state.wildlife.append(_make_wolf(state.player_position + Vector2(28.0, 0.0)))
	state._update_wildlife(0.1)
	_check("wolves cannot damage the player inside camp safe zone", int(state.save_data["hp"]) == 100)
	var camp_wolf_position: Vector2 = state.wildlife[0]["position"]
	_check("wolf moves away from protected camp", camp_wolf_position.distance_to(StateScript.CAMP_POSITION) > 28.0)

	state.player_position = StateScript.CAMP_POSITION + Vector2(310.0, 0.0)
	state._spawn_protection_left = 5.0
	state._wolf_attack_cooldown = 0.0
	state.save_data["hp"] = 100
	state.wildlife.clear()
	state.wildlife.append(_make_wolf(state.player_position + Vector2(12.0, 0.0)))
	state._update_wildlife(0.01)
	_check("spawn shield blocks damage outside camp", int(state.save_data["hp"]) == 100)

	state._spawn_protection_left = 0.0
	state._wolf_attack_cooldown = 0.0
	state.save_data["hp"] = 100
	state.wildlife.clear()
	state.wildlife.append(_make_wolf(state.player_position + Vector2(12.0, 0.0)))
	state._update_wildlife(0.01)
	_check("combat still damages the player outside safe areas", int(state.save_data["hp"]) < 100)

	state.player_position = StateScript.CAMP_POSITION
	state._spawn_protection_left = 0.0
	state.save_data["hp"] = 100
	state.boss_windup = 0.3
	state._boss_attack_cooldown = 0.0
	state._update_boss_ai(0.5)
	_check("boss windup is cancelled in camp safe zone", is_equal_approx(state.boss_windup, 0.0))
	_check("bosses cannot damage the player inside camp safe zone", int(state.save_data["hp"]) == 100)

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
		"camp_lodge.png"
	]
	for sprite_name in required_sprites:
		_check("sprite file exists: " + sprite_name, FileAccess.file_exists("res://assets/sprites/" + sprite_name))
	_check("default player uses dedicated sprite", str(StateScript.PLAYER_SKINS["ranger"]["sprite"]) == "player_adventurer")

	print("WILDLANDS QA: %d passed, %d failed" % [checks_passed, checks_failed])
	state.free()
	quit(0 if checks_failed == 0 else 1)

func _make_wolf(position: Vector2) -> Dictionary:
	return {
		"id": 9999,
		"kind": "wolf",
		"position": position,
		"direction": Vector2.LEFT,
		"wander_left": 3.0,
		"alive": true,
		"hp": 38,
		"respawn_left": 0.0,
		"attack_left": 0.0
	}

func _check(label: String, condition: bool) -> void:
	if condition:
		checks_passed += 1
		print("PASS · " + label)
	else:
		checks_failed += 1
		push_error("FAIL · " + label)
