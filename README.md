# BUILD.IO — MUPZO STUDIOS

**BUILD.IO 1.0** is a colorful, low-poly 3D building race made with Godot 4.7.2.

## The game

- Race for two minutes against seven AI builders (eight builders including you).
- Collect colorful blocks, bring them back to your plot and watch your house grow.
- Golden blocks are worth three building units.
- Find treasure chests for a quick block bonus and speed pickups for a short burst.
- Steal up to two carried blocks from a nearby rival.
- Win a map to unlock the next one. Seven distinct biomes are available.
- Earn credits from results and use Rebirths for permanent character upgrades.
- Customize your name, outfit color, music volume and sound effects.

## Controls

- **Mobile:** left virtual joystick to move; right-side button to steal; pause button in the top bar.
- **Desktop:** WASD or arrow keys to move.
- The pause menu freezes the match timer, rivals and pickups.

## Version 1.0 decisions

- The first public web release is a free, offline game against AI rivals.
- Online multiplayer is not represented by the AI players; it needs a real networking and matchmaking service and is a separate release milestone.
- Demo shop, fake ad views, and simulated purchases are intentionally hidden from the player-facing menu. No payments or advertising are active in this version.
- Player progress is saved locally in the browser on that device. It is not synced between devices.
- The first launch of the public v1 save namespace migrates player name, outfit and sound preferences, but resets all pre-release test progress, unlocked maps, credits, upgrades and temporary demo boosts.
- Opening map selection during an active match freezes the timer and gameplay controls until the player resumes or starts another map.
- The first launch after the public 1.0 save migration resets pre-release test progression and temporary demo-ad boosts to a clean start; player name, outfit and sound settings are preserved.

## Performance and testing

The Web build uses a lighter scene budget: fewer decorative objects, a lower collectible cap, and no real-time directional shadows. Mobile menus use a bounded, scrollable layout to avoid clipping on smaller screens.

GitHub Actions imports the Godot project, runs headless gameplay QA, exports the Web build and verifies that the game assets are served from GitHub Pages. Automated checks do not replace testing on physical iPhone and Android devices; frame rate and touch feel must still be checked on real hardware.

## Play

https://tasomoree.github.io/wildlands-web/
