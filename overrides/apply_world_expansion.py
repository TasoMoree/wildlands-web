#!/usr/bin/env python3
"""Apply Wildlands 0.6.4 child-friendly exploration and world-content update."""
from pathlib import Path
import sys

project = Path(sys.argv[1] if len(sys.argv) > 1 else "Wildlands_Godot_Native")

def replace_once(path: Path, old: str, new: str, label: str) -> None:
    text = path.read_text(encoding="utf-8")
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"{label}: expected exactly one matching source block, found {count}")
    path.write_text(text.replace(old, new, 1), encoding="utf-8")

def replace_function(path: Path, function_name: str, replacement: str) -> None:
    lines = path.read_text(encoding="utf-8").splitlines()
    start = next((i for i, line in enumerate(lines) if line.startswith(f"func {function_name}(")), None)
    if start is None:
        raise SystemExit(f"Could not find function {function_name} in {path}")
    end = next((i for i in range(start + 1, len(lines)) if lines[i].startswith("func ")), len(lines))
    new_lines = replacement.strip("\n").splitlines()
    path.write_text("\n".join(lines[:start] + new_lines + lines[end:]) + "\n", encoding="utf-8")

def insert_before(path: Path, anchor: str, addition: str, label: str) -> None:
    text = path.read_text(encoding="utf-8")
    if addition.strip() in text:
        return
    if text.count(anchor) != 1:
        raise SystemExit(f"{label}: expected exactly one insertion anchor, found {text.count(anchor)}")
    path.write_text(text.replace(anchor, addition.rstrip() + "\n\n" + anchor, 1), encoding="utf-8")

game_state = project / "scripts" / "game_state.gd"
discoveries = """const DISCOVERY_SITES := [
\t{"id":"forest_oak", "name":"Starý dub", "x":205.0, "y":300.0, "biome":0, "sprite":"landmark_forest_oak", "gift":"herb"},
\t{"id":"crystal_cave", "name":"Zářivá jeskyně", "x":1250.0, "y":525.0, "biome":1, "sprite":"landmark_crystal_cave", "gift":"crystal"},
\t{"id":"mountain_tower", "name":"Strážní věž", "x":2160.0, "y":690.0, "biome":2, "sprite":"landmark_mountain_tower", "gift":"stone"},
\t{"id":"ice_shrine", "name":"Ledová svatyně", "x":1310.0, "y":1480.0, "biome":3, "sprite":"landmark_ice_shrine", "gift":"ice"},
\t{"id":"volcano_altar", "name":"Ohnivý oltář", "x":2390.0, "y":1085.0, "biome":4, "sprite":"landmark_volcano_altar", "gift":"ore"}
]"""
insert_before(game_state, "const QUESTS := [", discoveries, "Discovery site data")

replace_once(game_state,
    '{"id":"q-hunter", "title":"První lov", "text":"Ulovi 3 kusy lesní zvěře.", "animal":"total", "amount":3, "coins":240, "gems":100, "xp":60}',
    '{"id":"q-hunter", "title":"Přátelská setkání", "text":"Pozdrav 5 zvířat v divočině.", "animal":"friendly", "amount":5, "coins":240, "gems":100, "xp":60}',
    "Replace animal hunting quest with friendly encounters")
replace_once(game_state,
    '{"id":"q-hide", "title":"Zimní výprava", "text":"Získej 5 kusů kůže a 3 kusy vlny.", "resource_pair":{"hide":5,"wool":3}, "amount":1, "coins":350, "gems":180, "xp":85}',
    '{"id":"q-hide", "title":"Příprava na výpravu", "text":"Nasbírej 5 bylin a 5 kamenů.", "resource_pair":{"herb":5,"stone":5}, "amount":1, "coins":350, "gems":180, "xp":85},\n\t{"id":"q-discoveries", "title":"Malý objevitel", "text":"Najdi všech pět tajemných míst ve Wildlands.", "discoveries":true, "amount":5, "coins":600, "gems":260, "xp":180}',
    "Replace impossible hunting loot quest and add discovery quest")
replace_once(game_state, '\t"bosses_defeated":[],\n', '\t"bosses_defeated":[],\n\t"discovered_sites":[],\n', "Persist discoveries")
replace_once(game_state, '\t"wildlife_hunted":{"deer":0,"sheep":0,"boar":0,"wolf":0},\n',
    '\t"wildlife_hunted":{"deer":0,"sheep":0,"boar":0,"wolf":0},\n\t"wildlife_befriended":0,\n', "Persist friendly encounters")
replace_once(game_state, '\tif not incoming["crafted_weapons"].has("fists"):\n',
    '\tvar known_sites: Array = []\n\tfor site_id in incoming.get("discovered_sites", []):\n\t\tfor site in DISCOVERY_SITES:\n\t\t\tif str(site["id"]) == str(site_id) and not known_sites.has(str(site_id)):\n\t\t\t\tknown_sites.append(str(site_id))\n\tincoming["discovered_sites"] = known_sites\n\tincoming["wildlife_befriended"] = maxi(0, int(incoming.get("wildlife_befriended", 0)))\n\tif not incoming["crafted_weapons"].has("fists"):\n',
    "Migrate and validate 0.6.4 save fields")

replace_function(game_state, "_update_wildlife", """func _update_wildlife(delta: float) -> void:
\tvar changed := false
\t_wolf_attack_cooldown = 0.0
\tfor i in range(wildlife.size()):
\t\tvar animal: Dictionary = wildlife[i]
\t\tif not bool(animal.get("alive", true)):
\t\t\tvar respawn := float(animal.get("respawn_left", 0.0)) - delta
\t\t\tanimal["respawn_left"] = respawn
\t\t\tif respawn <= 0.0:
\t\t\t\tanimal["alive"] = true
\t\t\t\tanimal["hp"] = int(ANIMAL_TYPES[str(animal["kind"])]["hp"])
\t\t\t\tanimal["direction"] = Vector2.RIGHT.rotated(_wildlife_rng.randf_range(0.0, TAU))
\t\t\t\tanimal["befriended"] = false
\t\t\t\tanimal["friend_glow_left"] = 0.0
\t\t\t\tchanged = true
\t\t\twildlife[i] = animal
\t\t\tcontinue

\t\tvar position: Vector2 = animal["position"]
\t\tvar direction: Vector2 = animal["direction"]
\t\tvar kind := str(animal["kind"])
\t\tvar distance := position.distance_to(player_position)
\t\tvar speed := float(ANIMAL_TYPES[kind]["speed"])
\t\tanimal["friend_glow_left"] = maxf(0.0, float(animal.get("friend_glow_left", 0.0)) - delta)

\t\t# Wildlife is never an enemy in the kid-friendly build. Predators keep their
\t\t# distance and calm animals pause when a player gets close enough to greet them.
\t\tif world_enabled and distance > 96.0 and distance < (235.0 if kind == "wolf" else 172.0):
\t\t\tdirection = (position - player_position).normalized()
\t\t\tvar flee_factor := 1.05 if kind == "wolf" else 0.42
\t\t\tposition += direction * speed * flee_factor * delta
\t\telif world_enabled and distance <= 96.0:
\t\t\tdirection = (player_position - position).normalized()
\t\t\tposition += direction * speed * 0.05 * delta
\t\telse:
\t\t\tanimal["wander_left"] = float(animal.get("wander_left", 0.0)) - delta
\t\t\tif float(animal["wander_left"]) <= 0.0:
\t\t\t\tdirection = Vector2.RIGHT.rotated(_wildlife_rng.randf_range(0.0, TAU))
\t\t\t\tanimal["wander_left"] = _wildlife_rng.randf_range(1.4, 4.5)
\t\t\tposition += direction * speed * 0.18 * delta

\t\tposition.x = clampf(position.x, 25.0, WORLD_SIZE.x - 25.0)
\t\tposition.y = clampf(position.y, 25.0, WORLD_SIZE.y - 25.0)
\t\tanimal["position"] = position
\t\tanimal["direction"] = direction
\t\twildlife[i] = animal
\tif changed:
\t\tstate_changed.emit()""")

replace_function(game_state, "_attack_nearest_animal", """func _attack_nearest_animal() -> void:
\t# Kept for compatibility with the attack action; animals are never harmed.
\tbefriend_nearest_animal()""")

insert_before(game_state, "func _add_resource_to_inventory(resource_id: String, amount: int) -> int:", """func befriend_nearest_animal() -> void:
\tvar best_index := -1
\tvar best_distance := 112.0
\tfor i in range(wildlife.size()):
\t\tvar animal: Dictionary = wildlife[i]
\t\tif not bool(animal.get("alive", true)) or bool(animal.get("befriended", false)):
\t\t\tcontinue
\t\tvar animal_position: Vector2 = animal.get("position", player_position + Vector2(999, 0))
		var distance := player_position.distance_to(animal_position)
\t\tif distance < best_distance:
\t\t\tbest_distance = distance
\t\t\tbest_index = i
\tif best_index < 0:
\t\tnotify("Přibliž se ke zvířátku a pozdrav ho. Zvířata potřebují svůj klid.")
\t\treturn

\tvar animal: Dictionary = wildlife[best_index]
\tvar kind := str(animal["kind"])
\tanimal["befriended"] = true
\tanimal["friend_glow_left"] = 4.0
\twildlife[best_index] = animal
\tvar gifts := {"deer":"herb", "sheep":"wool", "boar":"wood", "wolf":"crystal"}
\tvar gift_id := str(gifts.get(kind, "herb"))
\tvar added := _add_resource_to_inventory(gift_id, 1)
\tsave_data["wildlife_befriended"] = int(save_data.get("wildlife_befriended", 0)) + 1
\tsave_data["coins"] = int(save_data.get("coins", 0)) + 25
\tadd_xp(18)
\tstate_changed.emit()
\tvar gift_text := " a darovalo ti %s" % str(RESOURCES[gift_id]["name"]) if added > 0 else ""
\tnotify("%s ti důvěřuje! +25 mincí%s. Zvířátka necháváme v bezpečí." % [str(ANIMAL_TYPES[kind]["name"]), gift_text])

func nearby_discovery_site(max_distance: float = 124.0) -> Dictionary:
\tvar discovered: Array = save_data.get("discovered_sites", [])
\tvar best: Dictionary = {}
\tvar best_distance := max_distance
\tfor site in DISCOVERY_SITES:
\t\tif discovered.has(str(site["id"])) or not is_biome_unlocked(int(site["biome"])):
\t\t\tcontinue
\t\tvar site_position := Vector2(float(site["x"]), float(site["y"]))
\t\tvar distance := player_position.distance_to(site_position)
\t\tif distance <= best_distance:
\t\t\tbest_distance = distance
\t\t\tbest = site
\treturn best

func is_discovery_found(site_id: String) -> bool:
\treturn save_data.get("discovered_sites", []).has(site_id)

func discovery_count() -> int:
\treturn save_data.get("discovered_sites", []).size()

func discover_nearby_site() -> void:
\tvar site := nearby_discovery_site(132.0)
\tif site.is_empty():
\t\tnotify("Přibliž se k tajemnému místu a prozkoumej ho.")
\t\treturn
\tvar discovered: Array = save_data.get("discovered_sites", [])
\tvar site_id := str(site["id"])
\tif discovered.has(site_id):
\t\treturn
\tdiscovered.append(site_id)
\tsave_data["discovered_sites"] = discovered
\tsave_data["coins"] = int(save_data.get("coins", 0)) + 280
\tsave_data["gems"] = int(save_data.get("gems", 0)) + 110
\tvar gift_id := str(site.get("gift", "herb"))
\tvar added := _add_resource_to_inventory(gift_id, 2)
\tadd_xp(45)
\tvar pet_message := ""
\tif not bool(save_data.get("dog_unlocked", false)):
\t\tsave_data["dog_unlocked"] = true
\t\tdog_position = player_position + Vector2(-42.0, 25.0)
\t\tpet_message = " Věrný pejsek se k tobě přidal jako dárek!"
\tstate_changed.emit()
\tvar gift_text := " a získal jsi 2× %s" % str(RESOURCES[gift_id]["name"]) if added > 0 else ""
\tnotify("Objeveno: %s! +280 mincí, +110 drahokamů%s.%s" % [str(site["name"]), gift_text, pet_message])
\tif discovery_count() == DISCOVERY_SITES.size():
\t\tnotify("Úžasné! Našel jsi všech pět tajemných míst Wildlands. Jsi opravdový objevitel!")

""", "Friendly animal and discovery interaction functions")
insert_before(game_state, "func attack_boss() -> void:", """func get_discovery_progress_text() -> String:
\treturn "%d/%d" % [discovery_count(), DISCOVERY_SITES.size()]

""", "Discovery progress helper")

replace_once(game_state,
    '\tif quest.has("animal"):\n\t\treturn total_animals_hunted() >= int(quest["amount"])\n',
    '\tif quest.has("animal"):\n\t\tif str(quest.get("animal", "")) == "friendly":\n\t\t\treturn int(save_data.get("wildlife_befriended", 0)) >= int(quest["amount"])\n\t\treturn total_animals_hunted() >= int(quest["amount"])\n\tif quest.has("discoveries"):\n\t\treturn discovery_count() >= int(quest["amount"])\n',
    "Update quest completion for friendly animals and discoveries")
replace_once(game_state,
    '\tif quest.has("animal"):\n\t\treturn "%d/%d" % [mini(total_animals_hunted(), int(quest["amount"])), int(quest["amount"])]\n',
    '\tif quest.has("animal"):\n\t\tvar count := int(save_data.get("wildlife_befriended", 0)) if str(quest.get("animal", "")) == "friendly" else total_animals_hunted()\n\t\treturn "%d/%d" % [mini(count, int(quest["amount"])), int(quest["amount"])]\n\tif quest.has("discoveries"):\n\t\treturn "%d/%d" % [mini(discovery_count(), int(quest["amount"])), int(quest["amount"])]\n',
    "Update quest progress labels")

world_view = project / "scripts" / "world_view.gd"
replace_once(world_view,
    '\t"player_adventurer":"res://assets/sprites/player_adventurer.png"\n}',
    '\t"player_adventurer":"res://assets/sprites/player_adventurer.png",\n'
    '\t"landmark_forest_oak":"res://assets/sprites/wildlands_064_forest_ancient_tree.png",\n'
    '\t"landmark_crystal_cave":"res://assets/sprites/wildlands_064_crystal_cave_entrance.png",\n'
    '\t"landmark_mountain_tower":"res://assets/sprites/wildlands_064_mountain_watchtower.png",\n'
    '\t"landmark_ice_shrine":"res://assets/sprites/wildlands_064_ice_shrine.png",\n'
    '\t"landmark_volcano_altar":"res://assets/sprites/wildlands_064_volcano_altar.png"\n}',
    "Register 0.6.4 landmark sprites")
replace_once(world_view, "for i in range(58):", "for i in range(84):", "Increase biome prop density")
replace_once(world_view, "for i in range(70):", "for i in range(104):", "Increase transition dressing")
replace_function(world_view, "_landscape_kind_for_biome", """func _landscape_kind_for_biome(index: int, radial: float, rng: RandomNumberGenerator) -> String:
\tif radial > 0.98:
\t\tvar transition_kinds: Array = ["shrub", "rock", "pine", "transition_rock", "flowers", "fern"]
\t\treturn str(transition_kinds[rng.randi_range(0, transition_kinds.size() - 1)])
\tvar roll := rng.randf()
\tmatch index:
\t\t0:
\t\t\tif roll < 0.29: return "tree"
\t\t\tif roll < 0.43: return "shrub"
\t\t\tif roll < 0.60: return "flowers"
\t\t\tif roll < 0.75: return "fern"
\t\t\tif roll < 0.89: return "mushrooms"
\t\t\treturn "fallen_log"
\t\t1:
\t\t\tif roll < 0.43: return "crystal_rock"
\t\t\tif roll < 0.59: return "flowers"
\t\t\tif roll < 0.73: return "fern"
\t\t\tif roll < 0.87: return "tree"
\t\t\treturn "rock"
\t\t2:
\t\t\tif roll < 0.34: return "rock"
\t\t\tif roll < 0.62: return "pine"
\t\t\tif roll < 0.78: return "fallen_log"
\t\t\tif roll < 0.91: return "fern"
\t\t\treturn "flowers"
\t\t3:
\t\t\tif roll < 0.39: return "ice_rock"
\t\t\tif roll < 0.58: return "pine"
\t\t\tif roll < 0.78: return "snow_patch"
\t\t\tif roll < 0.90: return "crystal_rock"
\t\t\treturn "flowers"
\t\t4:
\t\t\tif roll < 0.48: return "volcano_rock"
\t\t\tif roll < 0.69: return "ash_shrub"
\t\t\tif roll < 0.88: return "ember_cluster"
\t\t\treturn "rock"
\treturn "rock" """.replace('return "rock" ', 'return "rock"'))
replace_once(world_view,
    '\t_draw_landscape()\n\t_draw_safe_camp_zone()',
    '\t_draw_landscape()\n\t_draw_discovery_sites()\n\t_draw_safe_camp_zone()',
    "Draw new discovery landmarks")
replace_once(world_view,
    '\t\t\t"ash_shrub":\n\t\t\t\t_draw_shrub(point, scale, true)\n',
    '\t\t\t"ash_shrub":\n\t\t\t\t_draw_shrub(point, scale, true)\n'
    '\t\t\t"flowers":\n\t\t\t\t_draw_flowers(point, scale)\n'
    '\t\t\t"mushrooms":\n\t\t\t\t_draw_mushrooms(point, scale)\n'
    '\t\t\t"fern":\n\t\t\t\t_draw_fern(point, scale)\n'
    '\t\t\t"fallen_log":\n\t\t\t\t_draw_fallen_log(point, scale)\n'
    '\t\t\t"snow_patch":\n\t\t\t\t_draw_snow_patch(point, scale)\n'
    '\t\t\t"ember_cluster":\n\t\t\t\t_draw_ember_cluster(point, scale)\n',
    "Render new natural props")
insert_before(world_view, "func _draw_ice_rock(point: Vector2, scale: float) -> void:", """func _draw_flowers(point: Vector2, scale: float) -> void:
\tvar palette: Array = [Color("#f3df9b"), Color("#f0a6a0"), Color("#d8c6f0"), Color("#f7f0dc")]
\tfor i in range(5):
\t\tvar offset := Vector2(float((i * 13) % 19) - 9.0, float((i * 7) % 13) - 7.0) * scale
\t\tdraw_line(point + offset + Vector2(0, 4) * scale, point + offset + Vector2(0, -2) * scale, Color("#4c7b4e"), 1.5 * scale)
\t\tdraw_circle(point + offset + Vector2(0, -4) * scale, 3.1 * scale, palette[i % palette.size()])
\t\tdraw_circle(point + offset + Vector2(0, -4) * scale, 1.0 * scale, Color("#f7e5a0"))

func _draw_mushrooms(point: Vector2, scale: float) -> void:
\tdraw_ellipse_shadow(point + Vector2(3, 5) * scale, 16.0 * scale, 5.0 * scale)
\tfor i in range(3):
\t\tvar offset := Vector2(float(i - 1) * 11.0, float((i % 2) * 5)) * scale
\t\tdraw_line(point + offset + Vector2(0, 7) * scale, point + offset + Vector2(0, -3) * scale, Color("#eadbbd"), 4.0 * scale)
\t\tdraw_circle(point + offset + Vector2(0, -5) * scale, 6.0 * scale, Color("#b96c57") if i % 2 == 0 else Color("#d9b36a"))
\t\tdraw_circle(point + offset + Vector2(-2, -7) * scale, 1.5 * scale, Color("#fff0d4"))

func _draw_fern(point: Vector2, scale: float) -> void:
\tdraw_ellipse_shadow(point + Vector2(2, 5) * scale, 13.0 * scale, 5.0 * scale)
\tdraw_line(point + Vector2(0, 8) * scale, point + Vector2(0, -17) * scale, Color("#426b48"), 2.0 * scale)
\tfor i in range(4):
\t\tvar y := -13.0 + float(i) * 5.0
\t\tdraw_line(point + Vector2(0, y) * scale, point + Vector2(-10, y - 6) * scale, Color("#6a9659"), 3.0 * scale)
\t\tdraw_line(point + Vector2(0, y) * scale, point + Vector2(10, y - 6) * scale, Color("#84a75e"), 3.0 * scale)

func _draw_fallen_log(point: Vector2, scale: float) -> void:
\tdraw_ellipse_shadow(point + Vector2(3, 7) * scale, 22.0 * scale, 7.0 * scale)
\tdraw_line(point + Vector2(-19, -1) * scale, point + Vector2(18, 5) * scale, Color("#755039"), 12.0 * scale)
\tdraw_line(point + Vector2(-16, -3) * scale, point + Vector2(15, 3) * scale, Color("#a8794b"), 5.0 * scale)
\tdraw_circle(point + Vector2(-19, -1) * scale, 5.8 * scale, Color("#c29a68"))
\tdraw_circle(point + Vector2(-19, -1) * scale, 3.3 * scale, Color("#755039"))

func _draw_snow_patch(point: Vector2, scale: float) -> void:
\t_draw_ellipse(point + Vector2(0, 4) * scale, 20.0 * scale, 8.0 * scale, Color(0.89, 0.97, 0.98, 0.70))
\t_draw_ellipse(point + Vector2(-5, 1) * scale, 11.0 * scale, 5.0 * scale, Color(1.0, 1.0, 1.0, 0.72))

func _draw_ember_cluster(point: Vector2, scale: float) -> void:
\t_draw_ellipse(point + Vector2(0, 5) * scale, 15.0 * scale, 6.0 * scale, Color(0.18, 0.16, 0.14, 0.55))
\tfor i in range(3):
\t\tvar offset := Vector2(float(i - 1) * 8.0, float((i % 2) * -3)) * scale
\t\tdraw_circle(point + offset, 3.0 * scale, Color("#e77b46"))
\t\tdraw_circle(point + offset + Vector2(-1, -1) * scale, 1.2 * scale, Color("#ffe39a"))

func _draw_discovery_sites() -> void:
\tfor site in GameState.DISCOVERY_SITES:
\t\tvar biome_index := int(site["biome"])
\t\tif not GameState.is_biome_unlocked(biome_index):
\t\t\tcontinue
\t\tvar point := Vector2(float(site["x"]), float(site["y"]))
\t\tvar found := GameState.is_discovery_found(str(site["id"]))
\t\tvar pulse := 0.5 + 0.5 * sin(_world_clock * 2.1 + float(biome_index))
\t\tvar glow := Color(0.92, 0.76, 0.39, 0.10 + pulse * 0.08) if not found else Color(0.60, 0.83, 0.58, 0.08)
\t\t_draw_ellipse(point + Vector2(0, 13), 72, 26, glow)
\t\tdraw_arc(point, 66.0 + pulse * 3.0, 0.0, TAU, 56, Color(0.96, 0.82, 0.50, 0.30) if not found else Color(0.62, 0.86, 0.62, 0.26), 2.0, true)
\t\tvar sprite := str(site["sprite"])
\t\tvar dimensions := Vector2(178, 202) if biome_index == 0 else (Vector2(142, 142) if biome_index == 1 else (Vector2(105, 150) if biome_index == 2 else Vector2(140, 142)))
\t\tdraw_ellipse_shadow(point + Vector2(0, 28), dimensions.x * 0.34, dimensions.y * 0.10)
\t\t_draw_sprite(sprite, point + Vector2(0, -18), dimensions)
\t\tvar label := "✓ " + str(site["name"]) if found else "TAJEMNÉ MÍSTO"
\t\t_draw_text(point + Vector2(-92, dimensions.y * 0.58 + 6), label, 10, Color("#dff0cf") if found else Color("#fff0c8"), HORIZONTAL_ALIGNMENT_CENTER, 184)

""", "Draw hand-painted landmarks and additional nature detail")

replace_once(world_view,
    '\tif kind != "ice" and kind != "volcano" and kind != "crystal":\n\t\treturn\n\tfor i in range(30):',
    '\tif kind != "forest" and kind != "mountain" and kind != "ice" and kind != "volcano" and kind != "crystal":\n\t\treturn\n\tfor i in range(34):',
    "Enable gentle forest and mountain ambience")
replace_once(world_view,
    '\t\tvar color := Color(0.91,0.98,1.0,0.55) if kind == "ice" else (Color(1.0,0.55,0.26,0.62) if kind == "volcano" else Color(0.78,0.72,1.0,0.60))',
    '\t\tvar color := Color(0.91,0.98,1.0,0.55) if kind == "ice" else (Color(1.0,0.55,0.26,0.62) if kind == "volcano" else (Color(1.0,0.88,0.53,0.58) if kind == "forest" else (Color(0.86,0.90,0.80,0.52) if kind == "mountain" else Color(0.78,0.72,1.0,0.60))))',
    "Biome-specific ambient particle colours")
replace_once(world_view,
    '\t\t_draw_sprite(str(definition["sprite"]),p+Vector2(0,-5),dimensions)\n\t\tif int(animal["hp"]) < int(definition["hp"]):',
    '\t\t_draw_sprite(str(definition["sprite"]),p+Vector2(0,-5),dimensions)\n\t\tif float(animal.get("friend_glow_left", 0.0)) > 0.0:\n\t\t\t_draw_text(p + Vector2(-18, -dimensions.y * 0.55 - 8), "♥", 16, Color("#f4cf77"), HORIZONTAL_ALIGNMENT_CENTER, 36)\n\t\tif int(animal["hp"]) < int(definition["hp"]):',
    "Show friendly animal feedback")

main = project / "scripts" / "main.gd"
replace_once(main,
    '\tvar npc := GameState.nearby_npc()\n\tif not npc.is_empty():',
    '\tvar discovery := GameState.nearby_discovery_site(132.0)\n\tif not discovery.is_empty():\n\t\treturn {"kind":"discover", "label":"OBJEVIT"}\n\tvar npc := GameState.nearby_npc()\n\tif not npc.is_empty():',
    "Prioritise nearby discovery sites")
replace_once(main,
    'return {"kind":"animal", "label":"LOVIT" if str(nearby_animal.get("kind", "")) != "wolf" else "BOJOVAT"}',
    'return {"kind":"animal", "label":"POZDRAVIT"}',
    "Make wildlife interactions friendly")
replace_once(main,
    '\t\t"animal": GameState._attack_nearest_animal()\n\t\t"npc": _interact_with_nearest_npc()',
    '\t\t"animal": GameState.befriend_nearest_animal()\n\t\t"discover": GameState.discover_nearby_site()\n\t\t"npc": _interact_with_nearest_npc()',
    "Wire friendly wildlife and discovery action")

project_file = project / "project.godot"
text = project_file.read_text(encoding="utf-8")
if 'config/version="0.6.3"' not in text:
    raise SystemExit("Expected project version 0.6.3 before applying 0.6.4")
text = text.replace('config/version="0.6.3"', 'config/version="0.6.4"', 1)
text = text.replace('Mobile-first single-player fantasy survival adventure by MUPZO STUDIOS.', 'A child-friendly fantasy exploration adventure by MUPZO STUDIOS.')
project_file.write_text(text, encoding="utf-8")

print("Wildlands 0.6.4 child-friendly world expansion applied.")
