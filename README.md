# BUILD.IO — MUPZO STUDIOS

A colorful, low-poly **3D building race** made with Godot 4.7.2.

## How to play

1. Move with the left-side mobile joystick (WASD / arrow keys also work).
2. Pick up glowing blocks by walking close to them.
3. Golden blocks are worth three building blocks.
4. Return to your colored plot. Your house automatically grows as you deliver blocks.
5. Build the biggest house before the two-minute timer runs out.

The first prototype is a solo race against three AI builders. It is not online multiplayer.

## Prototype features

- Perspective 3D camera and a low-poly toy-like world.
- Touch joystick and keyboard input.
- Four building plots and three AI opponents.
- Normal and rare golden collectible blocks.
- Automatic house construction with visible walls, floors, roofs and flags.
- Two-minute timed match, live leaderboard, placements and credits.
- Credits persist locally in the browser.
- No violence, weapons, loot boxes or purchases.

## Build and tests

The GitHub Actions workflow installs Godot 4.7.2 and the matching Web export templates, imports the project, runs headless gameplay checks, exports HTML5/WebAssembly and deploys the playable game to GitHub Pages.

The current QA covers score rules, rewards, timer formatting, scene creation, collectibles, AI setup, house growth, automatic building and end-of-match rewards. A real iPhone Safari touch/performance check is still required.
