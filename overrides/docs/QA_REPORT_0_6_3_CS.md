# Wildlands 0.6.3 — QA report

## Build pipeline

- Godot target: 4.7.2 stable.
- Native project import: run headlessly with the editor before testing.
- Gameplay and asset smoke tests: run from `tests/qa_smoke.gd`.
- Web export: single-threaded HTML5 preset for iOS Safari compatibility.
- Deployment verification: live index plus versioned WASM and PCK HTTP checks.

## Coverage

- Retains five biomes, five bosses and six weapons.
- Resource nodes and the 55-animal wildlife population are generated.
- Wolves spawn outside the camp buffer.
- Spawn protection begins at 20 seconds and prevents damage.
- Camp safe zone repels wolves and blocks boss attacks.
- Combat still causes damage outside protected areas.
- All 17 sprite files are present, including the dedicated player sprite.
- Default player skin points to `player_adventurer`, not the ranger NPC.

## Manual iPhone checks still recommended

The automated suite does not prove subjective visual quality or physical-device behavior. Test joystick movement in all directions, scroll/zoom lock, switching tabs and returning to the world, reloading the page, save restoration and several minutes of continuous play on a real iPhone.
