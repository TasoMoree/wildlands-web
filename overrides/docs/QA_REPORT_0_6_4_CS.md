# Wildlands 0.6.4 — QA report

## Automated checks

The Godot 4.7.2 headless pipeline imports the complete native project, runs `tests/qa_smoke.gd`, exports a mobile-friendly single-threaded Web build and checks the published HTML, WASM and PCK endpoints.

Coverage includes:

- Five biomes, five bosses, six weapons, resource generation and wildlife generation.
- Five persistent discovery landmarks; first-time reward and companion unlock; no duplicate discovery reward.
- Friendly wildlife gifts, one-time greeting reward, friendly encounter quest progress and wolf retreat behavior.
- Spawn protection and boss-safe camp behavior.
- All 22 required sprite files, dedicated player sprite mapping and project version 0.6.4.

## Manual device verification still required

Automated tests cannot prove subjective presentation or physical iPhone behavior. Before a final release, check joystick reach and response, action-button clarity, map exploration, Safari orientation changes, browser reload/save restoration, performance on an older device and several minutes of continuous play.
