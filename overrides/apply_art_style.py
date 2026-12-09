#!/usr/bin/env python3
"""Apply Wildlands 0.6.3 art mappings and mobile-friendly sprite proportions."""
from pathlib import Path
import sys

project = Path(sys.argv[1] if len(sys.argv) > 1 else "Wildlands_Godot_Native")

def replace_once(path: Path, old: str, new: str, label: str) -> None:
    text = path.read_text(encoding="utf-8")
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"{label}: expected exactly one matching source block, found {count}")
    path.write_text(text.replace(old, new, 1), encoding="utf-8")

world_view = project / "scripts" / "world_view.gd"
replace_once(
    world_view,
    '\t"npc_blacksmith":"res://assets/sprites/npc_blacksmith.png"\n}',
    '\t"npc_blacksmith":"res://assets/sprites/npc_blacksmith.png",\n\t"player_adventurer":"res://assets/sprites/player_adventurer.png"\n}',
    "Register dedicated explorer sprite",
)
replace_once(
    world_view,
    '\t\t_draw_sprite(sprite,p+Vector2(0,-20),Vector2(55,83))',
    '\t\tvar dimensions := Vector2(57,83) if sprite == "npc_ranger" else (Vector2(70,83) if sprite == "npc_merchant" else Vector2(64,83))\n\t\t_draw_sprite(sprite,p+Vector2(0,-20),dimensions)',
    "NPC proportions",
)
replace_once(
    world_view,
    '\t_draw_sprite("companion_dog",p+Vector2(0,-8),Vector2(64,78),tint)',
    '\t_draw_sprite("companion_dog",p+Vector2(0,-8),Vector2(70,76),tint)',
    "Companion dog proportions",
)
replace_once(
    world_view,
    '\t_draw_sprite(sprite,p+Vector2(0,-19),Vector2(57,88))',
    '\tvar dimensions := Vector2(64,88) if sprite == "player_adventurer" else (Vector2(70,88) if sprite == "npc_merchant" else Vector2(64,88))\n\t_draw_sprite(sprite,p+Vector2(0,-19),dimensions)',
    "Player proportions",
)
replace_once(
    world_view,
    'var dimensions := Vector2(56,74) if kind == "deer" else (Vector2(68,62) if kind == "boar" else Vector2(63,65))',
    'var dimensions := Vector2(60,68) if kind == "deer" else (Vector2(68,58) if kind == "boar" else (Vector2(67,58) if kind == "wolf" else Vector2(62,56)))',
    "Animal proportions",
)

game_state = project / "scripts" / "game_state.gd"
replace_once(
    game_state,
    '"ranger":{"name":"Hraniční stopař", "sprite":"npc_ranger", "cost":0}',
    '"ranger":{"name":"Hraniční stopař", "sprite":"player_adventurer", "cost":0}',
    "Default player sprite mapping",
)

project_file = project / "project.godot"
text = project_file.read_text(encoding="utf-8")
if 'config/version="0.6.2"' in text:
    project_file.write_text(text.replace('config/version="0.6.2"', 'config/version="0.6.3"', 1), encoding="utf-8")
elif 'config/version="0.6.1"' in text:
    project_file.write_text(text.replace('config/version="0.6.1"', 'config/version="0.6.3"', 1), encoding="utf-8")
else:
    raise SystemExit("Expected project version 0.6.1 or 0.6.2")

print("Wildlands 0.6.3 art style mappings applied.")
