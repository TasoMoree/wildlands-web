# MUPZO STUDIOS — WILDLANDS

Mobile-first 2D exploration and survival adventure built with **Godot 4.7.2**.

## Web build

The GitHub Actions workflow downloads the Godot source bundle, validates the project, exports a single-threaded Web build and deploys it to GitHub Pages.

### One-time GitHub Pages setup

In this repository, open **Settings → Pages** and set **Build and deployment → Source** to **GitHub Actions**:

https://github.com/TasoMoree/wildlands-web/settings/pages

After that, the workflow can deploy automatically. To start it manually, open **Actions → Build and publish Wildlands Web → Run workflow**.

When the deployment succeeds, the game will be available at:

https://tasomoree.github.io/wildlands-web/

## Project details

- Godot 4.7.2
- Mobile-friendly, single-threaded Web export for Safari and other modern browsers
- Offline single-player prototype with local save data
- No online multiplayer or public chat

© MUPZO STUDIOS
