# MUPZO STUDIOS — WILDLANDS

Mobile-first 2D exploration and survival adventure built with **Godot 4.7.2**.

## Play in Safari

**https://tasomoree.github.io/wildlands-web/**

Open the link in Safari on iPhone, tap **Pokračovat**, and play in portrait mode. The game is a real Godot Web export, not a canvas mock-up.

## Current release — 0.6.3

The build starts from the native Godot 0.6.1 project, applies the tested 0.6.2 gameplay/mobile fixes, then installs the coordinated 0.6.3 illustrated sprite set before importing, testing and exporting with Godot 4.7.2.

### 0.6.3 art pass

- Replaced the previous animal, NPC, boss and camp artwork with one cohesive hand-drawn storybook fantasy set.
- Added a dedicated player adventurer sprite so the playable character no longer reuses the ranger NPC art.
- Tuned sprite proportions for the compact mobile world view.
- Kept the existing map, biomes, world progression, combat, camp, inventory, quests and touch controls.

### Gameplay and Safari fixes retained from 0.6.2

- 20-second spawn protection after entering the world.
- Permanent camp safe zone with wolf repulsion and boss attack prevention.
- Safari page-scroll and gesture lock while using the joystick.
- Larger prewarm/culling margins for nearby world objects.
- Boss HUD only appears at close range.
- Frame-rate-independent camera smoothing.

## Build and QA

GitHub Actions downloads the native Godot source and the pinned art pack, applies the gameplay and art mappings, imports the project with Godot 4.7.2, runs the headless QA smoke tests, exports a single-threaded Web build, deploys GitHub Pages and checks the published HTML/WASM/PCK endpoints.

The automated tests cover the core world data, wildlife, protected zones, boss combat and required sprite files. A physical iPhone test is still useful for touch feel, orientation changes, long-session performance and save/restore.

© MUPZO STUDIOS
